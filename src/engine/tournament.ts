import type {
  MapName, MatchResult, PrizeSlot, Team, TournamentMatchRecord,
  TournamentOutcome, TournamentPlayerAgg, TournamentResultRow,
} from '../types';
import type { RNG } from './rng';
import { defaultRng, shuffle } from './rng';
import { simulateMatch, applyMatchToMapStats } from './match';

// ---------- FMP points ----------

/** FMP очки не могут уйти в минус; верхнего предела нет (1000 — не максимум). */
export function applyFmp(team: Team, delta: number): void {
  team.fmpPoints = Math.max(0, team.fmpPoints + delta);
}

/** Инвайты: за 30 дней до турнира, но в первом игровом году (2026) — за 10 дней. */
export function inviteLeadDays(year: number): number {
  return year === 2026 ? 10 : 30;
}

/** Первый понедельник после даты (выдача FMP и призовых). */
export function firstMondayAfter(date: Date): Date {
  const d = new Date(date);
  do { d.setDate(d.getDate() + 1); } while (d.getDay() !== 1);
  return d;
}

// ---------- Tournament definitions ----------

export const BEAST_BOUNTY_2026: { name: string; prizePool: number; slots: PrizeSlot[] } = {
  name: 'BEAST Bounty S1',
  prizePool: 1_150_000,
  slots: [
    { place: '1', fmp: 150, prize: 280_000 },
    { place: '2', fmp: 100, prize: 180_000 },
    { place: '3-4', fmp: 65, prize: 110_000 },
    { place: '5-8', fmp: 35, prize: 55_000 },
    { place: '9-16', fmp: 20, prize: 22_500 },
    { place: '17-32', fmp: 10, prize: 6_250 },
  ],
};

/** С 2027 года формат меняется: 16 команд, всё на LAN в Копенгагене, призовой 1.25M. */
export const BEAST_BOUNTY_2027: { name: string; prizePool: number; slots: PrizeSlot[] } = {
  name: 'BEAST Bounty',
  prizePool: 1_250_000,
  slots: [
    { place: '1', fmp: 195, prize: 360_000 },
    { place: '2', fmp: 130, prize: 220_000 },
    { place: '3-4', fmp: 90, prize: 130_000 },
    { place: '5-8', fmp: 60, prize: 65_000 },
    { place: '9-16', fmp: 35, prize: 25_000 },
  ],
};

export const ROMA_EMPIRE_CUP: { name: string; prizePool: number; fee: number; slots: PrizeSlot[] } = {
  name: 'Roma Empire Cup I',
  prizePool: 12_000,
  fee: 1_000,
  slots: [
    { place: '1', fmp: 20, prize: 6_000 },
    { place: '2', fmp: 12, prize: 3_000 },
    { place: '3-4', fmp: 7, prize: 1_500 },
    { place: '5-8', fmp: 5, prize: 0 },
    { place: '9-12', fmp: 3, prize: 0 },
    { place: '13-16', fmp: 1, prize: 0 },
  ],
};

/** Индивидуальные награды (MVP/EVP) — только на турнирах с призовым от $500k. */
export const INDIVIDUAL_AWARDS_MIN_PRIZE = 500_000;

// ---------- Aggregation, MVP / EVP ----------

function aggregate(matches: TournamentMatchRecord[], teamsById: Map<string, Team>): Map<string, TournamentPlayerAgg> {
  const agg = new Map<string, TournamentPlayerAgg>();
  for (const rec of matches) {
    if (!rec.result) continue;
    for (const side of [0, 1] as const) {
      const teamId = rec.result.teams[side];
      for (const mapRes of rec.result.maps) {
        for (const ps of mapRes.playerStats[side]) {
          let row = agg.get(ps.playerId);
          if (!row) {
            row = { playerId: ps.playerId, nick: ps.nick, teamId, maps: 0, kills: 0, deaths: 0, ratingSum: 0 };
            agg.set(ps.playerId, row);
          }
          row.maps++;
          row.kills += ps.kills;
          row.deaths += ps.deaths;
          row.ratingSum += ps.fltvRating;
        }
      }
    }
  }
  return agg;
}

export const avgRating = (a: TournamentPlayerAgg) => (a.maps > 0 ? a.ratingSum / a.maps : 0);

/** MVP — только из финалистов. Лучший игрок победителя, но если лучший игрок
 *  проигравшего финалиста выше на 0.10+ рейтинга — MVP уходит ему.
 *  EVP — до 6 игроков из команд топ-8. */
export function pickAwards(
  players: TournamentPlayerAgg[],
  winnerTeamId: string,
  runnerUpTeamId: string,
  top8TeamIds: Set<string>,
  prizePool: number,
): { mvp?: TournamentPlayerAgg; evps: TournamentPlayerAgg[] } {
  if (prizePool < INDIVIDUAL_AWARDS_MIN_PRIZE) return { evps: [] };
  const byTeamBest = (teamId: string) =>
    players.filter((p) => p.teamId === teamId).sort((x, y) => avgRating(y) - avgRating(x))[0];
  const winBest = byTeamBest(winnerTeamId);
  const runBest = byTeamBest(runnerUpTeamId);
  let mvp = winBest;
  if (winBest && runBest && avgRating(runBest) >= avgRating(winBest) + 0.10) mvp = runBest;
  const evps = players
    .filter((p) => top8TeamIds.has(p.teamId) && p !== mvp && p.maps >= 3)
    .sort((x, y) => avgRating(y) - avgRating(x))
    .slice(0, 6);
  return { mvp, evps };
}

// ---------- BEAST Bounty S1 (32 teams, single elim, pick-your-opponent) ----------

export type OpponentChooser = (picker: Team, candidates: Team[]) => Promise<Team>;

export interface BeastBountyEvents {
  onMatch?: (rec: TournamentMatchRecord) => void;
  onPick?: (picker: Team, picked: Team, round: string) => void;
}

/** Приём инвайтов: топ-10 — 99%, остальные — 100%. */
export function acceptsInvite(seedIndex: number, rnd: RNG): boolean {
  return seedIndex < 10 ? rnd() < 0.99 : true;
}

/** Одна стадия "выбор соперника": нижние посевы по очереди выбирают из верхних. */
async function pickStage(
  field: Team[], roundName: string, chooser: OpponentChooser | undefined,
  userTeamId: string | null, rnd: RNG, events?: BeastBountyEvents,
): Promise<[Team, Team][]> {
  const half = field.length / 2;
  const top = field.slice(0, half);
  const bottom = field.slice(half);
  const available = [...top];
  const pairs: [Team, Team][] = [];
  for (const picker of bottom) {
    let picked: Team;
    if (chooser && userTeamId && picker.id === userTeamId && available.length > 1) {
      picked = await chooser(picker, available);
    } else {
      picked = available[Math.floor(rnd() * available.length)];
    }
    available.splice(available.indexOf(picked), 1);
    events?.onPick?.(picker, picked, roundName);
    pairs.push([picked, picker]);
  }
  return pairs;
}

export async function runBeastBounty(
  invited: Team[],                 // отсортированы по посеву (FMP), 32 команды
  pool: MapName[],
  userTeamId: string | null,
  chooser?: OpponentChooser,
  rnd: RNG = defaultRng,
  events?: BeastBountyEvents,
): Promise<TournamentOutcome> {
  const def = BEAST_BOUNTY_2026;
  const teamsById = new Map(invited.map((t) => [t.id, t]));
  const matches: TournamentMatchRecord[] = [];
  const eliminatedAt = new Map<string, string>(); // teamId -> place bucket
  const fmpFromMatches: Record<string, number> = {};

  const playRound = async (field: Team[], roundName: string, placeIfLost: string): Promise<Team[]> => {
    const pairs = await pickStage(field, roundName, chooser, userTeamId, rnd, events);
    const winners: Team[] = [];
    for (const [a, b] of pairs) {
      const result = simulateMatch(a, b, 'BO3', pool, rnd, roundName.includes('LAN') ? 'BLAST' : 'FLTV');
      applyMatchToMapStats(a, b, result);
      const rec: TournamentMatchRecord = { round: roundName, a: a.id, b: b.id, result };
      matches.push(rec);
      events?.onMatch?.(rec);
      const winner = result.winner === 0 ? a : b;
      const loser = result.winner === 0 ? b : a;
      fmpFromMatches[winner.id] = (fmpFromMatches[winner.id] ?? 0) + 2;
      eliminatedAt.set(loser.id, placeIfLost);
      winners.push(winner);
    }
    // Пересев по исходному посеву для следующей стадии
    return winners.sort((x, y) => invited.indexOf(x) - invited.indexOf(y));
  };

  let field = [...invited];
  field = await playRound(field, 'Online — 1/16 финала', '17-32');
  field = await playRound(field, 'Online — 1/8 финала', '9-16');
  field = await playRound(field, 'LAN Копенгаген — Четвертьфинал', '5-8');
  field = await playRound(field, 'LAN Копенгаген — Полуфинал', '3-4');
  const finalists = [...field];
  field = await playRound(field, 'LAN Копенгаген — Гранд-финал', '2');
  const champion = field[0];
  eliminatedAt.set(champion.id, '1');
  const runnerUp = finalists.find((t) => t.id !== champion.id)!;

  // Standings + FMP + призовые (команда получает 70%, остальное игрокам и тренеру)
  const standings: TournamentResultRow[] = [];
  for (const t of invited) {
    const place = eliminatedAt.get(t.id) ?? '17-32';
    const slot = def.slots.find((s) => s.place === place)!;
    standings.push({ teamId: t.id, place, fmp: slot.fmp, prize: slot.prize });
    applyFmp(t, slot.fmp + (fmpFromMatches[t.id] ?? 0));
    const teamShare = Math.round(slot.prize * 0.7);
    t.budget += teamShare;
    const staff = [...t.players, ...(t.coach ? [t.coach] : [])];
    const perHead = Math.floor((slot.prize - teamShare) / Math.max(1, staff.length));
    void perHead; // деньги игроков вне бюджета команды
  }
  standings.sort((x, y) => parseInt(x.place) - parseInt(y.place) || y.fmp - x.fmp);

  const agg = [...aggregate(matches, teamsById).values()];
  const topPlayers = [...agg].sort((x, y) => avgRating(y) - avgRating(x)).slice(0, 10);
  const top8 = new Set(standings.filter((s) => ['1', '2', '3-4', '5-8'].includes(s.place)).map((s) => s.teamId));
  const { mvp, evps } = pickAwards(agg, champion.id, runnerUp.id, top8, def.prizePool);

  return {
    name: def.name, matches, standings, topPlayers, mvp, evps,
    fmpFromMatches, prizePool: def.prizePool,
  };
}

// ---------- Roma Empire Cup I (16 teams, GSL groups → 8-team playoff) ----------

export async function runRomaEmpireCup(
  entrants: Team[],                // 16 команд (топ-25 мира и ниже), посев по FMP
  pool: MapName[],
  rnd: RNG = defaultRng,
  events?: BeastBountyEvents,
): Promise<TournamentOutcome> {
  const def = ROMA_EMPIRE_CUP;
  const teams = [...entrants].sort((a, b) => b.fmpPoints - a.fmpPoints).slice(0, 16);
  const teamsById = new Map(teams.map((t) => [t.id, t]));
  const matches: TournamentMatchRecord[] = [];
  const fmpFromMatches: Record<string, number> = {};
  const placeOf = new Map<string, string>();

  // Регистрационный взнос
  for (const t of teams) t.budget = Math.max(0, t.budget - def.fee);

  const play = (a: Team, b: Team, format: 'BO1' | 'BO3', round: string): Team => {
    const result = simulateMatch(a, b, format, pool, rnd, 'ESL');
    applyMatchToMapStats(a, b, result);
    const rec: TournamentMatchRecord = { round, a: a.id, b: b.id, result };
    matches.push(rec);
    events?.onMatch?.(rec);
    const winner = result.winner === 0 ? a : b;
    fmpFromMatches[winner.id] = (fmpFromMatches[winner.id] ?? 0) + (format === 'BO1' ? 1 : 2);
    return winner;
  };

  // Группы 4×4: посев змейкой (1,8,9,16 / 2,7,10,15 / ...)
  const groups: Team[][] = [[], [], [], []];
  teams.forEach((t, i) => {
    const gi = [0, 1, 2, 3, 3, 2, 1, 0, 0, 1, 2, 3, 3, 2, 1, 0][i];
    groups[gi].push(t);
  });

  const playoffTeams: Team[] = [];
  groups.forEach((g, gi) => {
    const gname = `Группа ${String.fromCharCode(65 + gi)}`;
    // Открывающие: 1 посев с 4-м, 2 с 3-м — BO1
    const w1 = play(g[0], g[3], 'BO1', `${gname} — открывающий`);
    const w2 = play(g[1], g[2], 'BO1', `${gname} — открывающий`);
    const l1 = w1 === g[0] ? g[3] : g[0];
    const l2 = w2 === g[1] ? g[2] : g[1];
    // Победители — за выход в плей-офф (BO3)
    const winnersW = play(w1, w2, 'BO3', `${gname} — winners`);
    const winnersL = winnersW === w1 ? w2 : w1;
    // Проигравшие — на вылет (BO3)
    const losersW = play(l1, l2, 'BO3', `${gname} — losers`);
    const losersL = losersW === l1 ? l2 : l1;
    placeOf.set(losersL.id, '13-16');
    // Решающий: проигравший верхней vs победитель нижней (BO3)
    const decider = play(winnersL, losersW, 'BO3', `${gname} — решающий`);
    const deciderL = decider === winnersL ? losersW : winnersL;
    placeOf.set(deciderL.id, '9-12');
    playoffTeams.push(winnersW, decider);
  });

  // Плей-офф: 8 команд, single elim BO3
  let field = playoffTeams.sort((x, y) => teams.indexOf(x) - teams.indexOf(y));
  const stages: [string, string][] = [['Четвертьфинал', '5-8'], ['Полуфинал', '3-4']];
  for (const [roundName, placeIfLost] of stages) {
    const next: Team[] = [];
    for (let i = 0; i < field.length; i += 2) {
      const w = play(field[i], field[i + 1], 'BO3', roundName);
      const l = w === field[i] ? field[i + 1] : field[i];
      placeOf.set(l.id, placeIfLost);
      next.push(w);
    }
    field = next;
  }
  const champion = play(field[0], field[1], 'BO3', 'Гранд-финал');
  const runnerUp = champion === field[0] ? field[1] : field[0];
  placeOf.set(runnerUp.id, '2');
  placeOf.set(champion.id, '1');

  const standings: TournamentResultRow[] = teams.map((t) => {
    const place = placeOf.get(t.id) ?? '13-16';
    const slot = def.slots.find((s) => s.place === place)!;
    applyFmp(t, slot.fmp + (fmpFromMatches[t.id] ?? 0));
    const teamShare = Math.round(slot.prize * 0.7);
    t.budget += teamShare;
    return { teamId: t.id, place, fmp: slot.fmp, prize: slot.prize };
  }).sort((x, y) => parseInt(x.place) - parseInt(y.place));

  const agg = [...aggregate(matches, teamsById).values()];
  const topPlayers = [...agg].sort((x, y) => avgRating(y) - avgRating(x)).slice(0, 10);
  // Призовой < 500k — индивидуальные награды не выдаются
  const { mvp, evps } = pickAwards(agg, champion.id, runnerUp.id, new Set(), def.prizePool);

  return {
    name: def.name, matches, standings, topPlayers, mvp, evps,
    fmpFromMatches, prizePool: def.prizePool,
  };
}

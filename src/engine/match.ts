import type {
  BuyType, LineupType, MapName, MapResult, MatchResult, Player,
  PlayerMatchStats, Role, RoundLogEntry, Team, VetoStep,
} from '../types';
import type { RNG } from './rng';
import { defaultRng, pickWeighted, shuffle } from './rng';
import { MAP_BALANCE } from './maps';
import { rollBuy, buyMultiplier, transition, type EconTeam } from './economy';
import { vetoBO1, vetoBO3, vetoBO5, rollStartingCT } from './veto';
import { computeFltvRating } from './rating';

// ---------- Roles per lineup ----------

/** Effective role of a player under the team's lineup type. */
export function effectiveRole(p: Player, lineup: LineupType): Role {
  if (lineup === 'IGL Awper') {
    if (p.role === 'IGL') return 'IGL-Sniper';
    if (p.role === 'Sniper') return '2nd Star';
  } else if (lineup === 'No Awper') {
    if (p.role === 'Sniper') return '2nd Star';
  }
  return p.role;
}

const FIRST_CONTACT_WEIGHTS: Record<LineupType, Partial<Record<Role, number>>> = {
  'Classic':   { Entry: 50, IGL: 10, Sniper: 15, Support: 15, Lurker: 10 },
  'IGL Awper': { Entry: 50, 'IGL-Sniper': 15, '2nd Star': 10, Support: 15, Lurker: 10 },
  'No Awper':  { Entry: 50, IGL: 10, '2nd Star': 15, Support: 15, Lurker: 10 },
};

const NEXT_CONTACT_WEIGHTS: Record<LineupType, Partial<Record<Role, number>>> = {
  'Classic':   { Entry: 30, Sniper: 20, IGL: 20, Lurker: 16, Support: 14 },
  'IGL Awper': { Entry: 30, 'IGL-Sniper': 25, '2nd Star': 15, Lurker: 16, Support: 14 },
  'No Awper':  { Entry: 30, '2nd Star': 20, IGL: 20, Lurker: 16, Support: 14 },
};

const isSniperRole = (r: Role) => r === 'Sniper' || r === 'IGL-Sniper';

// ---------- Live match structures ----------

interface LivePlayer {
  p: Player;
  role: Role;
  hp: number;
  alive: boolean;
  stats: PlayerMatchStats;
}

interface LiveTeam {
  team: Team;
  players: LivePlayer[];
  econ: EconTeam;
  buy: BuyType;
  sniperNoAwp: boolean;
  pickBonus: Map<string, number>;   // map-pick rating bonuses per player id
  coachRatingEff: number;
  lastContactTaker: LivePlayer | null;
  formFactor: number;               // дневная форма команды на этой карте (0.96..1.04)
}

function mkStats(p: Player): PlayerMatchStats {
  return {
    playerId: p.id, nick: p.nick,
    kills: 0, deaths: 0, entryKills: 0, clutchLastKills: 0,
    weightedKills: 0, weightedDeaths: 0, roundsPlayed: 0, damage: 0, fltvRating: 0,
  };
}

/** Map-pick bonuses: +1 to everyone; best player +3; if several best — two random get +2
 *  (if exactly two best — both get +2). */
export function computePickBonuses(team: Team, rnd: RNG): Map<string, number> {
  const bonuses = new Map<string, number>();
  for (const p of team.players) bonuses.set(p.id, 1);
  const top = Math.max(...team.players.map((p) => p.rating));
  const best = team.players.filter((p) => p.rating === top);
  if (best.length === 1) {
    bonuses.set(best[0].id, 3);
  } else {
    const chosen = shuffle(best, rnd).slice(0, 2);
    for (const p of chosen) bonuses.set(p.id, 2);
  }
  return bonuses;
}

/** Effective rating of a player for a duel in the current round context. */
function effRating(lt: LiveTeam, lp: LivePlayer, isCT: boolean, map: MapName): number {
  let r = lp.p.rating;
  // Coach gives +5% of his (possibly penalized) rating to every player
  r += 0.05 * lt.coachRatingEff;
  // Map pick bonus
  r += lt.pickBonus.get(lp.p.id) ?? 0;
  // Side imbalance
  const bal = MAP_BALANCE[map];
  if (isCT) {
    r += isSniperRole(lp.role) && bal.ctSniperBonus !== undefined ? bal.ctSniperBonus : bal.ct;
  } else {
    if (bal.tBestOnly !== undefined) {
      const top = Math.max(...lt.players.map((x) => x.p.rating));
      r += lp.p.rating === top ? bal.tBestOnly : bal.t;
    } else {
      r += bal.t;
    }
  }
  // No Awper lineup: whole team -2
  if (lt.team.lineupType === 'No Awper') r -= 2;
  // Good economy without AWP for the sniper: -3
  if (lt.sniperNoAwp && isSniperRole(lp.role)) r -= 3;
  // Buy multiplier (ECO -80%, FORCE -25%)
  r *= buyMultiplier(lt.buy);
  return Math.max(1, r);
}

// ---------- Duel simulation ----------

/** One duel: repeated 2-hp micro-exchanges until someone drops to 0.
 *  Favorite damage table: 70% → 2, 18% → 10, 12% → 80. Underdog: 90% → 2, 10% → 10. */
function duel(
  aRating: number, bRating: number, aHp: number, bHp: number,
  exponent: number, rnd: RNG,
): { winner: 0 | 1; winnerHp: number; dmgToA: number; dmgToB: number } {
  const wa = Math.pow(aRating, exponent);
  const wb = Math.pow(bRating, exponent);
  const pA = wa / (wa + wb);
  let hpA = aHp, hpB = bHp;
  let dmgToA = 0, dmgToB = 0;
  let guard = 0;
  while (hpA > 0 && hpB > 0 && guard++ < 500) {
    const aWinsTick = rnd() < pA;
    const favorite = (aWinsTick && pA >= 0.5) || (!aWinsTick && pA < 0.5);
    const roll = rnd();
    const dmg = favorite
      ? (roll < 0.7 ? 2 : roll < 0.88 ? 10 : 80)
      : (roll < 0.9 ? 2 : 10);
    if (aWinsTick) { hpB -= dmg; dmgToB += dmg; }
    else { hpA -= dmg; dmgToA += dmg; }
  }
  if (hpA <= 0) return { winner: 1, winnerHp: Math.max(1, hpB), dmgToA: Math.min(dmgToA, aHp), dmgToB };
  return { winner: 0, winnerHp: Math.max(1, hpA), dmgToA, dmgToB: Math.min(dmgToB, bHp) };
}

function pickContactTaker(lt: LiveTeam, first: boolean, rnd: RNG): LivePlayer {
  const alive = lt.players.filter((x) => x.alive);
  if (alive.length === 1) return alive[0];
  const table = (first ? FIRST_CONTACT_WEIGHTS : NEXT_CONTACT_WEIGHTS)[lt.team.lineupType];
  const weights = alive.map((x) => {
    let w = table[x.role] ?? 12;
    if (!first && lt.lastContactTaker === x) w += 20; // survivor of last contact: +20% chance
    return w;
  });
  return pickWeighted(alive, weights, rnd);
}

// ---------- Kill value (FLTV weighting) ----------

function killContextMultiplier(killerBuy: BuyType, victimBuy: BuyType): number {
  if (killerBuy === 'PISTOL') return 0.9;                       // pistol kill: 90%
  if (killerBuy === 'ECO') {
    if (victimBuy === 'FULL') return 2.0;                       // eco vs full buy: 200%
    if (victimBuy === 'FORCE') return 1.4;                      // eco vs force: 140%
    return 1.0;
  }
  if (victimBuy === 'FULL') return 1.0;
  if (victimBuy === 'FORCE') return 0.5;
  if (victimBuy === 'ECO') return 0.2;
  return 1.0;
}

// ---------- Round simulation ----------

interface RoundOutcome {
  winner: 0 | 1;
  events: string[];
  kills: { killer: LivePlayer; victim: LivePlayer; killerTeam: 0 | 1; isEntry: boolean }[];
}

/** Разброс "формы" на конкретную дуэль: даже фаворит может проиграть размен,
 *  иначе микродуэли по 2 HP схлопывают дисперсию и каждая карта кончается 13-0. */
const duelForm = (rnd: RNG) => 0.75 + 0.5 * rnd();

function simulateRound(
  teams: [LiveTeam, LiveTeam], ctTeam: 0 | 1, map: MapName, isPistol: boolean, rnd: RNG,
): RoundOutcome {
  for (const lt of teams) {
    for (const lp of lt.players) { lp.hp = 100; lp.alive = true; lp.stats.roundsPlayed++; }
    lt.lastContactTaker = null;
  }
  const exponent = isPistol ? 1.3 : 2;
  const events: string[] = [];
  const kills: RoundOutcome['kills'] = [];
  let first = true;
  let guard = 0;
  while (teams[0].players.some((x) => x.alive) && teams[1].players.some((x) => x.alive) && guard++ < 30) {
    const a = pickContactTaker(teams[0], first, rnd);
    const b = pickContactTaker(teams[1], first, rnd);
    const ra = effRating(teams[0], a, ctTeam === 0, map) * duelForm(rnd) * teams[0].formFactor;
    const rb = effRating(teams[1], b, ctTeam === 1, map) * duelForm(rnd) * teams[1].formFactor;
    const res = duel(ra, rb, a.hp, b.hp, exponent, rnd);
    a.stats.damage += res.dmgToB;
    b.stats.damage += res.dmgToA;
    const [winner, loser, winnerTeam] = res.winner === 0
      ? [a, b, 0 as const] : [b, a, 1 as const];
    winner.hp = res.winnerHp;
    loser.alive = false;
    loser.hp = 0;
    // Stats
    winner.stats.kills++;
    loser.stats.deaths++;
    loser.stats.weightedDeaths += 1;    // death weight 100% (incl. pistol)
    const isEntry = first;
    if (isEntry) winner.stats.entryKills++;
    kills.push({ killer: winner, victim: loser, killerTeam: winnerTeam, isEntry });
    const killerBuy = teams[winnerTeam].buy;
    const victimBuy = teams[winnerTeam === 0 ? 1 : 0].buy;
    const baseVal = isEntry ? 1.3 : 1.0;
    winner.stats.weightedKills += baseVal * killContextMultiplier(killerBuy, victimBuy);
    events.push(`${winner.p.nick} убивает ${loser.p.nick}${isEntry ? ' (энтрифраг)' : ''} — HP ${winner.hp}`);
    teams[winnerTeam].lastContactTaker = winner;
    first = false;
  }
  const winnerIdx: 0 | 1 = teams[0].players.some((x) => x.alive) ? 0 : 1;
  // Last kill of the won round is worth 0.8 instead of 1.0 base
  const last = kills[kills.length - 1];
  if (last && last.killerTeam === winnerIdx && !last.isEntry) {
    const killerBuy = teams[winnerIdx].buy;
    const victimBuy = teams[winnerIdx === 0 ? 1 : 0].buy;
    const mult = killContextMultiplier(killerBuy, victimBuy);
    last.killer.stats.weightedKills += (0.8 - 1.0) * mult;
    last.killer.stats.clutchLastKills++;
  }
  return { winner: winnerIdx, events, kills };
}

// ---------- Map simulation ----------

export function simulateMap(
  a: Team, b: Team, map: MapName, pickedBy: 0 | 1 | -1, startingCT: 0 | 1, rnd: RNG = defaultRng,
): MapResult {
  const mk = (team: Team, idx: 0 | 1): LiveTeam => {
    let coachEff = team.coach ? team.coach.rating : 0;
    // Playing on the opponent's pick: coach effectively -10 rating
    if (pickedBy !== -1 && pickedBy !== idx) coachEff = Math.max(0, coachEff - 10);
    return {
      team,
      players: team.players.slice(0, 5).map((p) => ({
        p, role: effectiveRole(p, team.lineupType), hp: 100, alive: true, stats: mkStats(p),
      })),
      econ: { state: 2, consecutiveFullBuyLosses: 0 },
      buy: 'PISTOL',
      sniperNoAwp: false,
      pickBonus: pickedBy === idx ? computePickBonuses(team, rnd) : new Map(),
      coachRatingEff: coachEff,
      lastContactTaker: null,
      formFactor: 0.97 + 0.06 * rnd(),
    };
  };
  const teams: [LiveTeam, LiveTeam] = [mk(a, 0), mk(b, 1)];

  const rounds: RoundLogEntry[] = [];
  const score: [number, number] = [0, 0];
  let round = 0;
  let overtime = false;
  let target = 13;
  let otCycleStart = 0;   // round index where current OT cycle started
  let ctTeam: 0 | 1 = startingCT;

  const sideFor = (roundNo: number): 0 | 1 => {
    if (roundNo <= 12) return startingCT;
    if (roundNo <= 24) return startingCT === 0 ? 1 : 0;
    // OT: cycles of 6, swap after 3
    const otRound = roundNo - 25;                      // 0-based within all OT rounds
    const cycle = Math.floor(otRound / 6);
    const inCycle = otRound % 6;
    // Continue from second-half sides, then alternate every 3 rounds
    const base = startingCT === 0 ? 1 : 0;
    const flips = cycle * 2 + (inCycle >= 3 ? 1 : 0);
    return (flips % 2 === 0 ? base : (base === 0 ? 1 : 0)) as 0 | 1;
  };

  let guard = 0;
  while (guard++ < 200) {
    round++;
    ctTeam = sideFor(round);
    const isPistol = !overtime && (round === 1 || round === 13);
    const isOtStart = overtime && ((round - 25) % 6 === 0);
    for (const lt of teams) {
      if (isPistol) {
        lt.buy = 'PISTOL';
        lt.sniperNoAwp = false;
      } else {
        if (isOtStart) { lt.econ.state = 4; lt.econ.consecutiveFullBuyLosses = 0; } // OT starts on PERFECT
        const roll = rollBuy(lt.econ.state, rnd);
        lt.buy = roll.buy;
        lt.sniperNoAwp = roll.sniperNoAwp;
      }
    }
    const out = simulateRound(teams, ctTeam, map, isPistol, rnd);
    score[out.winner]++;
    rounds.push({
      round, winner: out.winner, score: [score[0], score[1]],
      buys: [teams[0].buy, teams[1].buy], events: out.events,
    });
    for (const idx of [0, 1] as const) {
      transition(teams[idx].econ, teams[idx].buy, out.winner === idx, rnd);
    }
    // Win conditions
    if (!overtime) {
      if (score[0] === target || score[1] === target) break;
      if (score[0] === 12 && score[1] === 12 && round >= 24) {
        overtime = true;
        otCycleStart = round;
        target += 4;                                    // first to 16 in first OT
      }
    } else {
      if (score[0] === target || score[1] === target) break;
      const played = round - otCycleStart;
      if (played === 6 && score[0] === score[1]) {
        otCycleStart = round;
        target += 3;                                    // 15-15 → next OT cycle (first to 19...)
      }
    }
  }

  const winner: 0 | 1 = score[0] > score[1] ? 0 : 1;
  // Finalize FLTV ratings
  for (const lt of teams) {
    for (const lp of lt.players) {
      lp.stats.fltvRating = computeFltvRating(lp.stats);
    }
  }
  return {
    map, pickedBy,
    score: [score[0], score[1]],
    winner, overtime,
    rounds,
    playerStats: [teams[0].players.map((x) => x.stats), teams[1].players.map((x) => x.stats)],
    startingCT,
  };
}

// ---------- Full match ----------

export const HUD_THEMES = ['BLAST', 'ESL', 'PGL', 'FLTV'];

export function simulateMatch(
  a: Team, b: Team, format: 'BO1' | 'BO3' | 'BO5', pool: MapName[],
  rnd: RNG = defaultRng, hudTheme?: string,
): MatchResult {
  const veto = format === 'BO1' ? vetoBO1(pool, a, b, rnd)
    : format === 'BO3' ? vetoBO3(pool, a, b, rnd)
    : vetoBO5(pool, a, b, rnd);
  const need = format === 'BO1' ? 1 : format === 'BO3' ? 2 : 3;
  const maps: MapResult[] = [];
  const mapScore: [number, number] = [0, 0];
  for (let i = 0; i < veto.maps.length; i++) {
    const { map, pickedBy } = veto.maps[i];
    const startCT = rollStartingCT(format, i, rnd);
    const res = simulateMap(a, b, map, pickedBy, startCT, rnd);
    maps.push(res);
    mapScore[res.winner]++;
    if (mapScore[0] === need || mapScore[1] === need) break;
  }
  return {
    format,
    teams: [a.id, b.id],
    teamNames: [a.name, b.name],
    veto: veto.steps,
    maps,
    mapScore,
    winner: mapScore[0] > mapScore[1] ? 0 : 1,
    hudTheme: hudTheme ?? HUD_THEMES[Math.floor(rnd() * HUD_THEMES.length)],
  };
}

/** Update persistent team map winrates after a match. */
export function applyMatchToMapStats(a: Team, b: Team, result: MatchResult): void {
  for (const m of result.maps) {
    const winnerTeam = m.winner === 0 ? a : b;
    const loserTeam = m.winner === 0 ? b : a;
    const w = (winnerTeam.mapStats[m.map] ??= { wins: 0, losses: 0 });
    const l = (loserTeam.mapStats[m.map] ??= { wins: 0, losses: 0 });
    w.wins++;
    l.losses++;
  }
}

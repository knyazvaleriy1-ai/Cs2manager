import { describe, expect, it } from 'vitest';
import { buildDatabase, generateTeam, sortByFmp } from '../data/db';
import { mulberry32 } from './rng';
import { simulateMatch, simulateMap, computePickBonuses, effectiveRole } from './match';
import { vetoBO1, vetoBO3, vetoBO5, rollStartingCT } from './veto';
import { rollBuy, transition, buyMultiplier, type EconTeam } from './economy';
import { monthlyTick, newYearTick, yearlyCapForAge } from './progression';
import { rotateAfterMajor, START_POOL_WEIGHTS, START_RESERVE_WEIGHTS, teamWinrate } from './maps';
import {
  applyFmp, firstMondayAfter, inviteLeadDays, pickAwards,
  runBeastBounty, runRomaEmpireCup, BEAST_BOUNTY_2026, BEAST_BOUNTY_2027,
} from './tournament';
import type { MapName, Team } from '../types';

const POOL = Object.keys(START_POOL_WEIGHTS) as MapName[];

function testTeams(): [Team, Team] {
  const db = buildDatabase('realistic', 8);
  return [db.teams[0], db.teams[1]];
}

describe('database', () => {
  it('contains authored Vitality with spec values', () => {
    const db = buildDatabase('realistic');
    const vita = db.teams.find((t) => t.id === 'vitality')!;
    expect(vita.name).toBe('Vitality');
    expect(vita.tag).toBe('VITA');
    expect(vita.budget).toBe(2_000_000);
    expect(vita.reputation).toBe(200);
    expect(vita.bestMap).toBe('de_nuke');
    expect(vita.permban).toBe('de_ancient');
    const zywoo = vita.players.find((p) => p.nick === 'ZywOo')!;
    expect(zywoo.rating).toBe(95);
    expect(zywoo.potential).toBe(96);
    expect(zywoo.age).toBe(25);
    expect(zywoo.salaryMonthly).toBe(100_000);
    const apex = vita.players.find((p) => p.nick === 'apEX')!;
    expect(apex.leadership).toBe(10);
    expect(apex.contractUntil).toEqual({ year: 2026, month: 12 });
    expect(vita.coach?.nick).toBe('XTQZZZ');
  });

  it('classic DB renames team and players', () => {
    const db = buildDatabase('classic');
    const bees = db.teams.find((t) => t.id === 'vitality')!;
    expect(bees.name).toBe('Yellow Bees');
    expect(bees.tag).toBe('YLWB');
    expect(bees.players.map((p) => p.nick)).toContain('Zewo');
    expect(bees.players.find((p) => p.nick === 'Zewo')!.realName).toBe('Matt Hero');
    expect(bees.coach?.nick).toBe('stazzz');
  });

  it('generated placeholder teams have 5 players + coach and valid ratings', () => {
    const t = generateTeam(0, 2, 1);
    expect(t.players).toHaveLength(5);
    expect(t.coach).toBeTruthy();
    for (const p of t.players) {
      expect(p.rating).toBeGreaterThanOrEqual(1);
      expect(p.rating).toBeLessThanOrEqual(99);
      expect(p.potential).toBeGreaterThanOrEqual(p.rating);
    }
  });
});

describe('economy', () => {
  it('buy rolls match bar spec', () => {
    const rnd = mulberry32(7);
    for (let i = 0; i < 200; i++) {
      expect(['ECO', 'FORCE']).toContain(rollBuy(0, rnd).buy);
      expect(['ECO', 'FORCE']).toContain(rollBuy(1, rnd).buy);
      expect(['FULL', 'FORCE']).toContain(rollBuy(2, rnd).buy);
      expect(rollBuy(4, rnd).buy).toBe('FULL');
      expect(rollBuy(4, rnd).sniperNoAwp).toBe(false);
    }
    // GOOD: всегда FULL, но иногда снайпер без AWP (~20%)
    let noAwp = 0;
    for (let i = 0; i < 1000; i++) {
      const r = rollBuy(3, rnd);
      expect(r.buy).toBe('FULL');
      if (r.sniperNoAwp) noAwp++;
    }
    expect(noAwp).toBeGreaterThan(120);
    expect(noAwp).toBeLessThan(280);
  });

  it('ECO cuts ratings by 80%, FORCE by 25%', () => {
    expect(buyMultiplier('ECO')).toBeCloseTo(0.2);
    expect(buyMultiplier('FORCE')).toBeCloseTo(0.75);
    expect(buyMultiplier('FULL')).toBe(1);
  });

  it('perfect economy drains only after 2 straight full-buy losses', () => {
    const rnd = mulberry32(3);
    const t: EconTeam = { state: 4, consecutiveFullBuyLosses: 0 };
    transition(t, 'FULL', false, rnd);
    expect(t.state).toBe(3); // после 1-го проигранного фулла ещё GOOD
    t.state = 4;
    transition(t, 'FULL', false, rnd);
    expect([1, 2, 3]).toContain(t.state);
  });

  it('losing pistol drops to ECO NEED', () => {
    const rnd = mulberry32(5);
    const t: EconTeam = { state: 2, consecutiveFullBuyLosses: 0 };
    transition(t, 'PISTOL', false, rnd);
    expect(t.state).toBe(0);
  });
});

describe('veto', () => {
  it('BO1 leaves exactly one map and never bans own best map', () => {
    const [a, b] = testTeams();
    const rnd = mulberry32(11);
    for (let i = 0; i < 50; i++) {
      const v = vetoBO1(POOL, a, b, rnd);
      expect(v.maps).toHaveLength(1);
      const aBans = v.steps.filter((s) => s.team === 0 && s.action === 'ban').map((s) => s.map);
      const bBans = v.steps.filter((s) => s.team === 1 && s.action === 'ban').map((s) => s.map);
      expect(aBans).not.toContain(a.bestMap);
      expect(bBans).not.toContain(b.bestMap);
    }
  });

  it('BO3 produces 3 maps: 2 picks + decider, permbans first', () => {
    const [a, b] = testTeams();
    const rnd = mulberry32(13);
    const v = vetoBO3(POOL, a, b, rnd);
    expect(v.maps).toHaveLength(3);
    expect(v.maps[0].pickedBy).toBe(0);
    expect(v.maps[1].pickedBy).toBe(1);
    expect(v.maps[2].pickedBy).toBe(-1);
    expect(v.steps[0].action).toBe('ban');
    const banned = v.steps.filter((s) => s.action === 'ban').map((s) => s.map);
    for (const m of v.maps) expect(banned).not.toContain(m.map);
  });

  it('BO3: same permban → second team bans opponent best map', () => {
    const [a, b] = testTeams();
    a.permban = 'de_ancient'; b.permban = 'de_ancient';
    a.bestMap = 'de_nuke'; b.bestMap = 'de_inferno';
    const v = vetoBO3(POOL, a, b, mulberry32(17));
    expect(v.steps[1].team).toBe(1);
    expect(v.steps[1].map).toBe('de_nuke'); // лучшая карта соперника
  });

  it('BO5 produces 5 maps', () => {
    const [a, b] = testTeams();
    const v = vetoBO5(POOL, a, b, mulberry32(19));
    expect(v.maps).toHaveLength(5);
  });

  it('BO3 side rolls: team1 ~70% CT on map 1', () => {
    const rnd = mulberry32(23);
    let ct0 = 0;
    for (let i = 0; i < 2000; i++) if (rollStartingCT('BO3', 0, rnd) === 0) ct0++;
    expect(ct0 / 2000).toBeGreaterThan(0.65);
    expect(ct0 / 2000).toBeLessThan(0.75);
    // BO5: карты 1-2 детерминированы
    expect(rollStartingCT('BO5', 0, rnd)).toBe(0);
    expect(rollStartingCT('BO5', 1, rnd)).toBe(1);
  });
});

describe('match engine', () => {
  it('map ends at 13 or overtime win, scores valid', () => {
    const [a, b] = testTeams();
    const rnd = mulberry32(29);
    for (let i = 0; i < 30; i++) {
      const res = simulateMap(a, b, 'de_mirage', -1, 0, rnd);
      const [s0, s1] = res.score;
      const max = Math.max(s0, s1), min = Math.min(s0, s1);
      if (!res.overtime) {
        expect(max).toBe(13);
        expect(min).toBeLessThanOrEqual(11);
      } else {
        expect(max).toBeGreaterThanOrEqual(16);
        expect(max - min).toBeGreaterThanOrEqual(1);
      }
      // Статистика согласована: суммы киллов и смертей равны
      const kills = [...res.playerStats[0], ...res.playerStats[1]].reduce((s, p) => s + p.kills, 0);
      const deaths = [...res.playerStats[0], ...res.playerStats[1]].reduce((s, p) => s + p.deaths, 0);
      expect(kills).toBe(deaths);
      expect(kills).toBeGreaterThan(0);
    }
  });

  it('stronger team wins clearly more often', () => {
    const db = buildDatabase('realistic', 24);
    const vita = db.teams[0];                       // ~88 avg
    const weak = db.teams[db.teams.length - 1];     // низкий тир
    const rnd = mulberry32(31);
    let vitaWins = 0;
    for (let i = 0; i < 60; i++) {
      const res = simulateMatch(vita, weak, 'BO3', POOL, rnd);
      if (res.winner === 0) vitaWins++;
    }
    expect(vitaWins).toBeGreaterThan(40);
  });

  it('BO3 finishes 2-0 or 2-1, veto shown, HUD theme set', () => {
    const [a, b] = testTeams();
    const res = simulateMatch(a, b, 'BO3', POOL, mulberry32(37));
    expect(res.mapScore[0] + res.mapScore[1]).toBeLessThanOrEqual(3);
    expect(Math.max(...res.mapScore)).toBe(2);
    expect(res.veto.length).toBeGreaterThan(3);
    expect(['BLAST', 'ESL', 'PGL', 'FLTV']).toContain(res.hudTheme);
  });

  it('pick bonuses: +1 all, best +3; two equal best → both +2', () => {
    const [a] = testTeams();
    const rnd = mulberry32(41);
    const bon = computePickBonuses(a, rnd);
    const top = Math.max(...a.players.map((p) => p.rating));
    const best = a.players.filter((p) => p.rating === top);
    if (best.length === 1) {
      expect(bon.get(best[0].id)).toBe(3);
    }
    for (const p of a.players.filter((x) => x.rating !== top)) {
      expect(bon.get(p.id)).toBe(1);
    }
    // Искусственно 2 равных лучших
    const t2 = JSON.parse(JSON.stringify(a)) as Team;
    t2.players[0].rating = 95; t2.players[1].rating = 95;
    t2.players[2].rating = 80; t2.players[3].rating = 80; t2.players[4].rating = 80;
    const bon2 = computePickBonuses(t2, rnd);
    expect(bon2.get(t2.players[0].id)).toBe(2);
    expect(bon2.get(t2.players[1].id)).toBe(2);
  });

  it('lineup role mapping works', () => {
    const [a] = testTeams();
    const igl = a.players.find((p) => p.role === 'IGL')!;
    const sniper = a.players.find((p) => p.role === 'Sniper')!;
    expect(effectiveRole(igl, 'IGL Awper')).toBe('IGL-Sniper');
    expect(effectiveRole(sniper, 'IGL Awper')).toBe('2nd Star');
    expect(effectiveRole(sniper, 'No Awper')).toBe('2nd Star');
    expect(effectiveRole(sniper, 'Classic')).toBe('Sniper');
  });

  it('FLTV ratings are produced and averaged near 1.0', () => {
    const [a, b] = testTeams();
    const rnd = mulberry32(43);
    let sum = 0, n = 0;
    for (let i = 0; i < 20; i++) {
      const res = simulateMap(a, b, 'de_inferno', -1, 0, rnd);
      for (const side of [0, 1] as const) {
        for (const p of res.playerStats[side]) { sum += p.fltvRating; n++; }
      }
    }
    const avg = sum / n;
    expect(avg).toBeGreaterThan(0.7);
    expect(avg).toBeLessThan(1.35);
  });
});

describe('progression', () => {
  it('yearly caps follow age table', () => {
    expect(yearlyCapForAge(16)).toBe(5);
    expect(yearlyCapForAge(19)).toBe(3);
    expect(yearlyCapForAge(23)).toBe(1);
    expect(yearlyCapForAge(27)).toBe(-1);
    expect(yearlyCapForAge(31)).toBe(-2);
    expect(yearlyCapForAge(35)).toBe(-3);
    expect(yearlyCapForAge(38)).toBe(-5);
  });

  it('young player never exceeds yearly cap or potential', () => {
    const rnd = mulberry32(47);
    const p = { ...buildDatabase('realistic', 2).teams[0].players[2] };
    p.age = 17; p.rating = 80; p.potential = 82; p.yearlyDelta = 0;
    for (let m = 0; m < 12; m++) monthlyTick(p, rnd);
    expect(p.rating).toBeLessThanOrEqual(82);           // потенциал
    expect(p.yearlyDelta!).toBeLessThanOrEqual(4);       // кап для 17 лет
  });

  it('veteran declines within cap; new year resets and ages +1', () => {
    const rnd = mulberry32(53);
    const p = { ...buildDatabase('realistic', 2).teams[0].players[1] };
    p.age = 37; p.rating = 80; p.yearlyDelta = 0;
    for (let m = 0; m < 12; m++) monthlyTick(p, rnd);
    expect(p.rating).toBeGreaterThanOrEqual(75);        // не больше -5 за год
    const before = p.age;
    newYearTick(p);
    expect(p.age).toBe(before + 1);
    expect(p.yearlyDelta).toBe(0);
  });
});

describe('map rotation', () => {
  it('rotates ~80% of the time and respects 1-year lock', () => {
    const rnd = mulberry32(59);
    let rotated = 0;
    for (let i = 0; i < 300; i++) {
      const st = {
        pool: Object.keys(START_POOL_WEIGHTS) as MapName[],
        poolWeights: { ...START_POOL_WEIGHTS },
        reserveWeights: { ...START_RESERVE_WEIGHTS },
        enteredYear: Object.fromEntries(Object.keys(START_POOL_WEIGHTS).map((m) => [m, 2024])),
      };
      const r = rotateAfterMajor(st, 2026, rnd);
      if (r.removed) {
        rotated++;
        expect(st.pool).toHaveLength(7);
        expect(st.pool).toContain(r.added!);
        expect(st.pool).not.toContain(r.removed);
      }
    }
    expect(rotated / 300).toBeGreaterThan(0.72);
    expect(rotated / 300).toBeLessThan(0.88);

    // Карта, вошедшая в этом году, не может быть удалена
    const st = {
      pool: ['de_cache'] as MapName[],
      poolWeights: { de_cache: 100 },
      reserveWeights: { de_train: 100 },
      enteredYear: { de_cache: 2026 },
    };
    const r = rotateAfterMajor(st, 2026, rnd);
    expect(r.removed).toBeUndefined();
  });
});

describe('tournaments', () => {
  it('FMP never goes below 0 and has no 1000 cap', () => {
    const t = buildDatabase('realistic', 2).teams[0];
    t.fmpPoints = 5;
    applyFmp(t, -100);
    expect(t.fmpPoints).toBe(0);
    applyFmp(t, 2000);
    expect(t.fmpPoints).toBe(2000);   // 1000 — не максимум
  });

  it('invites: 10 days in 2026, 30 days later', () => {
    expect(inviteLeadDays(2026)).toBe(10);
    expect(inviteLeadDays(2027)).toBe(30);
  });

  it('first Monday after tournament end', () => {
    // 25 января 2026 — воскресенье; первый понедельник после — 26.01
    const d = firstMondayAfter(new Date(2026, 0, 25));
    expect(d.getDay()).toBe(1);
    expect(d.getDate()).toBe(26);
  });

  it('BEAST Bounty S1: 32 teams, single elim, prizes and FMP applied', async () => {
    const db = buildDatabase('realistic', 40);
    const field = sortByFmp(db.teams).slice(0, 32);
    const budgetsBefore = new Map(field.map((t) => [t.id, t.budget]));
    const fmpBefore = new Map(field.map((t) => [t.id, t.fmpPoints]));
    const out = await runBeastBounty(field, POOL, null, undefined, mulberry32(61));
    expect(out.matches).toHaveLength(16 + 8 + 4 + 2 + 1);
    expect(out.standings).toHaveLength(32);
    const champ = out.standings.find((s) => s.place === '1')!;
    const champTeam = field.find((t) => t.id === champ.teamId)!;
    // Команда получает 70% призовых
    expect(champTeam.budget - budgetsBefore.get(champTeam.id)!).toBe(Math.round(280_000 * 0.7));
    // FMP выросли минимум на 150 (плюс очки за матчи)
    expect(champTeam.fmpPoints - fmpBefore.get(champTeam.id)!).toBeGreaterThanOrEqual(150);
    // Индивидуальные награды выдаются (призовой >= 500k)
    expect(out.mvp).toBeTruthy();
    expect(out.evps.length).toBeLessThanOrEqual(6);
    expect(out.topPlayers).toHaveLength(10);
    // MVP — из финалистов
    const final = out.matches[out.matches.length - 1];
    expect([final.a, final.b]).toContain(out.mvp!.teamId);
  });

  it('Roma Empire Cup: 16 teams, no individual awards (prize < 500k)', async () => {
    const db = buildDatabase('realistic', 40);
    const entrants = sortByFmp(db.teams).slice(24, 40);
    const out = await runRomaEmpireCup(entrants, POOL, mulberry32(67));
    expect(out.standings).toHaveLength(16);
    // 4 группы × 5 матчей + 4 QF + 2 SF + 1 финал = 27
    expect(out.matches).toHaveLength(27);
    expect(out.mvp).toBeUndefined();
    expect(out.evps).toHaveLength(0);
    const places = out.standings.map((s) => s.place);
    expect(places.filter((p) => p === '1')).toHaveLength(1);
    expect(places.filter((p) => p === '9-12')).toHaveLength(4);
    expect(places.filter((p) => p === '13-16')).toHaveLength(4);
  });

  it('prize tables match spec', () => {
    expect(BEAST_BOUNTY_2026.prizePool).toBe(1_150_000);
    expect(BEAST_BOUNTY_2026.slots.find((s) => s.place === '1')).toEqual({ place: '1', fmp: 150, prize: 280_000 });
    expect(BEAST_BOUNTY_2026.slots.find((s) => s.place === '17-32')).toEqual({ place: '17-32', fmp: 10, prize: 6_250 });
    expect(BEAST_BOUNTY_2027.prizePool).toBe(1_250_000);
    expect(BEAST_BOUNTY_2027.slots.find((s) => s.place === '1')).toEqual({ place: '1', fmp: 195, prize: 360_000 });
  });

  it('MVP goes to losing finalist only if 0.10+ rating higher', () => {
    const players = [
      { playerId: 'w1', nick: 'w1', teamId: 'W', maps: 5, kills: 0, deaths: 0, ratingSum: 5.5 },  // 1.10
      { playerId: 'l1', nick: 'l1', teamId: 'L', maps: 5, kills: 0, deaths: 0, ratingSum: 6.25 }, // 1.25
    ];
    const { mvp } = pickAwards(players, 'W', 'L', new Set(['W', 'L']), 1_000_000);
    expect(mvp!.playerId).toBe('l1');
    // Разница меньше 0.10 — MVP у победителя
    players[1].ratingSum = 5.9; // 1.18 → разница 0.08
    const { mvp: mvp2 } = pickAwards(players, 'W', 'L', new Set(['W', 'L']), 1_000_000);
    expect(mvp2!.playerId).toBe('w1');
  });
});

describe('winrate helper', () => {
  it('computes winrates with fallback 0.5', () => {
    const t = buildDatabase('realistic', 2).teams[0];
    expect(teamWinrate(t, 'de_nuke')).toBeCloseTo(18 / 23);
    expect(teamWinrate(t, 'de_cache')).toBe(0.5);
  });
});

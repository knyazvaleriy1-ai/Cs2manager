import type { MapName, Team, VetoStep } from '../types';
import type { RNG } from './rng';
import { bestMapByWinrate, worstMapByWinrate } from './maps';

export interface VetoResult {
  steps: VetoStep[];
  maps: { map: MapName; pickedBy: 0 | 1 | -1 }[];
}

const remaining = (pool: MapName[], steps: VetoStep[]) =>
  pool.filter((m) => !steps.some((s) => s.map === m));

function ban(steps: VetoStep[], team: 0 | 1, map: MapName, reason?: string) {
  steps.push({ team, action: 'ban', map, reason });
}

/** BO1: teams ban worst maps by winrate + permban, never their own best map. Last map plays. */
export function vetoBO1(pool: MapName[], a: Team, b: Team, rnd: RNG): VetoResult {
  const steps: VetoStep[] = [];
  const teams = [a, b];
  let turn: 0 | 1 = 0;
  while (remaining(pool, steps).length > 1) {
    const t = teams[turn];
    const rem = remaining(pool, steps);
    let target: MapName;
    if (rem.includes(t.permban) && t.permban !== t.bestMap) {
      target = t.permban;
    } else {
      target = worstMapByWinrate(t, rem, [t.bestMap]);
      if (!target) target = rem[0];
    }
    ban(steps, turn, target, target === t.permban ? 'permban' : 'худшая по винрейту');
    turn = turn === 0 ? 1 : 0;
  }
  const decider = remaining(pool, steps)[0];
  steps.push({ team: -1, action: 'decider', map: decider });
  return { steps, maps: [{ map: decider, pickedBy: -1 }] };
}

/** BO3 veto per spec:
 *  1) Both teams ban their permban. If permbans match, the second banning team
 *     bans the opponent's best map instead (unless it's also its own best map).
 *  2) Both teams pick their best map; if unavailable — best remaining by winrate (or random).
 *  3) Teams ban 2 random maps, never the best-by-winrate remaining map. Decider stays. */
export function vetoBO3(pool: MapName[], a: Team, b: Team, rnd: RNG): VetoResult {
  const steps: VetoStep[] = [];
  const teams = [a, b];

  // Phase 1: permbans
  ban(steps, 0, pool.includes(a.permban) ? a.permban : worstMapByWinrate(a, remaining(pool, steps)), 'permban');
  let bBan: MapName;
  if (b.permban === a.permban || !remaining(pool, steps).includes(b.permban)) {
    const oppBest = a.bestMap;
    if (remaining(pool, steps).includes(oppBest) && oppBest !== b.bestMap) {
      bBan = oppBest;
      ban(steps, 1, bBan, 'бан лучшей карты соперника');
    } else {
      bBan = worstMapByWinrate(b, remaining(pool, steps), [b.bestMap]);
      ban(steps, 1, bBan, 'худшая по винрейту');
    }
  } else {
    bBan = b.permban;
    ban(steps, 1, bBan, 'permban');
  }

  // Phase 2: picks
  const picks: { map: MapName; pickedBy: 0 | 1 | -1 }[] = [];
  for (const idx of [0, 1] as const) {
    const t = teams[idx];
    const rem = remaining(pool, steps).filter((m) => !picks.some((p) => p.map === m));
    let pick: MapName;
    if (rem.includes(t.bestMap)) {
      pick = t.bestMap;
      steps.push({ team: idx, action: 'pick', map: pick, reason: 'лучшая карта' });
    } else {
      pick = rnd() < 0.7 ? bestMapByWinrate(t, rem) : rem[Math.floor(rnd() * rem.length)];
      steps.push({ team: idx, action: 'pick', map: pick, reason: 'лучшая из оставшихся' });
    }
    picks.push({ map: pick, pickedBy: idx });
  }

  // Phase 3: 2 random bans, never the best-by-winrate remaining map
  for (const idx of [0, 1] as const) {
    const rem = remaining(pool, steps).filter((m) => !picks.some((p) => p.map === m));
    if (rem.length <= 1) break;
    const protectedMap = bestMapByWinrate(teams[idx], rem);
    const candidates = rem.filter((m) => m !== protectedMap);
    const target = candidates[Math.floor(rnd() * candidates.length)] ?? rem[0];
    ban(steps, idx, target, 'случайный бан');
  }

  const deciderPool = remaining(pool, steps).filter((m) => !picks.some((p) => p.map === m));
  const decider = deciderPool[Math.floor(rnd() * deciderPool.length)];
  steps.push({ team: -1, action: 'decider', map: decider });
  picks.push({ map: decider, pickedBy: -1 });
  return { steps, maps: picks };
}

/** BO5: teams ban worst maps, pick their best maps, then by winrate. */
export function vetoBO5(pool: MapName[], a: Team, b: Team, rnd: RNG): VetoResult {
  const steps: VetoStep[] = [];
  const teams = [a, b];
  // 1 ban each (worst / permban)
  for (const idx of [0, 1] as const) {
    const t = teams[idx];
    const rem = remaining(pool, steps);
    const target = rem.includes(t.permban) && t.permban !== t.bestMap
      ? t.permban
      : worstMapByWinrate(t, rem, [t.bestMap]);
    ban(steps, idx, target, target === t.permban ? 'permban' : 'худшая по винрейту');
  }
  const picks: { map: MapName; pickedBy: 0 | 1 | -1 }[] = [];
  let turn: 0 | 1 = 0;
  while (picks.length < 4 && remaining(pool, steps).filter((m) => !picks.some((p) => p.map === m)).length > 1) {
    const t = teams[turn];
    const rem = remaining(pool, steps).filter((m) => !picks.some((p) => p.map === m));
    const pick = rem.includes(t.bestMap) ? t.bestMap : bestMapByWinrate(t, rem);
    steps.push({ team: turn, action: 'pick', map: pick, reason: rem.includes(t.bestMap) ? 'лучшая карта' : 'лучшая по винрейту' });
    picks.push({ map: pick, pickedBy: turn });
    turn = turn === 0 ? 1 : 0;
  }
  const rem = remaining(pool, steps).filter((m) => !picks.some((p) => p.map === m));
  const decider = rem[Math.floor(rnd() * rem.length)];
  steps.push({ team: -1, action: 'decider', map: decider });
  picks.push({ map: decider, pickedBy: -1 });
  return { steps, maps: picks };
}

/** Starting CT side per format/map index. Returns 0 or 1 (which team starts CT). */
export function rollStartingCT(format: 'BO1' | 'BO3' | 'BO5', mapIndex: number, rnd: RNG): 0 | 1 {
  if (format === 'BO1') return rnd() < 0.5 ? 0 : 1;
  if (format === 'BO3') {
    if (mapIndex === 0) return rnd() < 0.7 ? 0 : 1;   // team 1: 70% CT
    if (mapIndex === 1) return rnd() < 0.7 ? 1 : 0;   // team 2: 70% CT
    return rnd() < 0.55 ? 1 : 0;                       // decider: team 2 55% CT
  }
  if (mapIndex === 0) return 0;                        // BO5 map 1: team 1 CT
  if (mapIndex === 1) return 1;                        // BO5 map 2: team 2 CT
  return rnd() < 0.5 ? 0 : 1;
}

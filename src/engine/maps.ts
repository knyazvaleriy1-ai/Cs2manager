import type { MapName, Team } from '../types';
import type { RNG } from './rng';
import { pickWeighted } from './rng';

/** Active pool at game start. % next to a map = chance it is removed at rotation. */
export const START_POOL_WEIGHTS: Record<string, number> = {
  de_mirage: 5,
  de_dust2: 5,
  de_nuke: 10,
  de_anubis: 15,
  de_ancient: 20,
  de_overpass: 25,
  de_inferno: 20,
};

/** Reserve pool. % = chance the map returns when a slot opens. */
export const START_RESERVE_WEIGHTS: Record<string, number> = {
  de_cache: 60,
  de_vertigo: 15,
  de_train: 15,
  de_cbble: 10,
};

export const MAP_LABELS: Record<MapName, string> = {
  de_mirage: 'Mirage', de_dust2: 'Dust 2', de_nuke: 'Nuke', de_anubis: 'Anubis',
  de_ancient: 'Ancient', de_overpass: 'Overpass', de_inferno: 'Inferno',
  de_cache: 'Cache', de_vertigo: 'Vertigo', de_train: 'Train', de_cbble: 'Cobblestone',
};

/** Side imbalance bonuses. Values are added to effective player ratings.
 *  sniperBonus replaces the base bonus for the CT sniper where specified. */
export interface MapBalance {
  ct: number;
  t: number;
  ctSniperBonus?: number;   // Overpass +4, Train +5 (for the CT sniper)
  tBestOnly?: number;       // Dust2: only the strongest T player gets +2 (instead of +0.5)
}

export const MAP_BALANCE: Record<MapName, MapBalance> = {
  de_mirage:   { ct: 2, t: 0 },
  de_dust2:    { ct: 0, t: 0.5, tBestOnly: 2 },
  de_nuke:     { ct: 2.5, t: 0 },
  de_anubis:   { ct: 0, t: 3 },
  de_ancient:  { ct: 2, t: 0 },
  de_overpass: { ct: 3, t: 0, ctSniperBonus: 4 },
  de_inferno:  { ct: 1, t: 0 },
  de_cache:    { ct: 0, t: 0 },
  de_vertigo:  { ct: 0, t: 0 },
  de_train:    { ct: 3, t: 0, ctSniperBonus: 5 },
  de_cbble:    { ct: 0, t: 1 },
};

export function teamWinrate(team: Team, map: MapName): number {
  const s = team.mapStats[map];
  if (!s || s.wins + s.losses === 0) return 0.5;
  return s.wins / (s.wins + s.losses);
}

export function worstMapByWinrate(team: Team, pool: MapName[], exclude: MapName[] = []): MapName {
  const cand = pool.filter((m) => !exclude.includes(m));
  return cand.reduce((worst, m) => (teamWinrate(team, m) < teamWinrate(team, worst) ? m : worst), cand[0]);
}

export function bestMapByWinrate(team: Team, pool: MapName[], exclude: MapName[] = []): MapName {
  const cand = pool.filter((m) => !exclude.includes(m));
  return cand.reduce((best, m) => (teamWinrate(team, m) > teamWinrate(team, best) ? m : best), cand[0]);
}

export interface RotationState {
  pool: MapName[];
  poolWeights: Record<string, number>;
  reserveWeights: Record<string, number>;
  enteredYear: Record<string, number>;
}

/** Map rotation 2 weeks after each Major: 80% chance to swap one map.
 *  A map that entered the pool less than a year ago cannot be removed. */
export function rotateAfterMajor(state: RotationState, currentYear: number, rnd: RNG): { removed?: MapName; added?: MapName } {
  if (rnd() >= 0.8) return {};
  const removable = state.pool.filter((m) => (state.enteredYear[m] ?? 0) <= currentYear - 1);
  if (removable.length === 0) return {};
  const removed = pickWeighted(removable, removable.map((m) => state.poolWeights[m] ?? 10), rnd);

  const reserve = Object.keys(state.reserveWeights) as MapName[];
  if (reserve.length === 0) return {};
  const added = pickWeighted(reserve, reserve.map((m) => state.reserveWeights[m]), rnd);

  state.pool = state.pool.filter((m) => m !== removed).concat(added);
  // Removed map goes to reserve with a middling return chance; new map inherits a middling removal chance
  const removedWeight = state.poolWeights[removed] ?? 10;
  delete state.poolWeights[removed];
  state.poolWeights[added] = Math.max(5, Math.min(25, removedWeight));
  delete state.reserveWeights[added];
  state.reserveWeights[removed] = 25;
  state.enteredYear[added] = currentYear;
  return { removed, added };
}

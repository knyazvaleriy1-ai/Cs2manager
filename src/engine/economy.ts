import type { BuyType, EconomyState } from '../types';
import type { RNG } from './rng';

export const ECONOMY_LABELS: Record<EconomyState, string> = {
  0: 'ECO NEED',
  1: 'BAD ECONOMY',
  2: 'NORMAL',
  3: 'GOOD ECONOMY',
  4: 'PERFECT ECONOMY',
};

/** Roll what the team buys this round given its economy bars. */
export function rollBuy(state: EconomyState, rnd: RNG): { buy: BuyType; sniperNoAwp: boolean } {
  switch (state) {
    case 0: return { buy: rnd() < 0.99 ? 'ECO' : 'FORCE', sniperNoAwp: false };
    case 1: return { buy: rnd() < 0.6 ? 'ECO' : 'FORCE', sniperNoAwp: false };
    case 2: return { buy: rnd() < 0.7 ? 'FULL' : 'FORCE', sniperNoAwp: false };
    case 3: return { buy: 'FULL', sniperNoAwp: rnd() < 0.2 }; // 20%: sniper without AWP → -3 rating
    case 4: return { buy: 'FULL', sniperNoAwp: false };
  }
}

/** Rating multiplier for a given buy. ECO: -80%, FORCE: -25%. */
export function buyMultiplier(buy: BuyType): number {
  if (buy === 'ECO') return 0.2;
  if (buy === 'FORCE') return 0.75;
  return 1;
}

export interface EconTeam {
  state: EconomyState;
  consecutiveFullBuyLosses: number;
}

/** Economy transition after a round, per spec (gaps filled with the same logic). */
export function transition(team: EconTeam, buy: BuyType, won: boolean, rnd: RNG): void {
  const s = team.state;
  if (won) {
    if (buy !== 'FULL') team.consecutiveFullBuyLosses = 0;
    if (buy === 'ECO') {
      if (s === 0) team.state = rnd() < 0.8 ? 3 : rnd() < 0.75 ? 2 : 4;         // 80% GOOD, 15% NORMAL, 5% PERFECT
      else if (s === 1) team.state = rnd() < 0.88 ? 3 : 4;                       // 88% GOOD, 12% PERFECT
      else team.state = Math.min(4, s + 2) as EconomyState;
    } else if (buy === 'FORCE') {
      team.state = Math.min(4, s + 2) as EconomyState;                           // won force → big boost
    } else if (buy === 'PISTOL') {
      team.state = 3;                                                            // won pistol → good economy
    } else {
      team.state = Math.min(4, s + 1) as EconomyState;                           // won full buy → climb
      team.consecutiveFullBuyLosses = 0;
    }
    return;
  }

  // Losses
  if (buy === 'PISTOL') {
    team.state = 0;                                                              // after pistol losers usually eco
    return;
  }
  if (buy === 'FULL') {
    team.consecutiveFullBuyLosses++;
    if (s === 4) {
      // Perfect drains only after 2 straight lost full buys
      if (team.consecutiveFullBuyLosses >= 2) {
        const r = rnd();
        team.state = r < 0.7 ? 2 : r < 0.95 ? 3 : 1;                             // 70% NORMAL, 25% GOOD, 5% BAD
        team.consecutiveFullBuyLosses = 0;
      } else {
        team.state = 3;
      }
    } else if (s === 3) {
      team.state = rnd() < 0.75 ? 2 : 1;                                         // 75% NORMAL, 25% BAD
    } else if (s === 2) {
      team.state = 0;                                                            // NORMAL + lost full → ECO NEED
    } else {
      team.state = 0;
    }
    return;
  }
  team.consecutiveFullBuyLosses = 0;
  if (buy === 'FORCE') {
    if (s === 0) {
      const r = rnd();
      team.state = r < 0.86 ? 0 : r < 0.99 ? 1 : 2;                              // 86% ECO NEED, 13% BAD, 1% NORMAL
    } else if (s === 1) {
      team.state = rnd() < 0.8 ? 1 : 2;                                          // 80% BAD, 20% NORMAL
    } else if (s === 2) {
      team.state = rnd() < 0.5 ? 1 : 2;                                          // 50/50 BAD or stays NORMAL
    } else {
      team.state = Math.max(0, s - 2) as EconomyState;
    }
    return;
  }
  // Lost ECO
  if (s === 0) team.state = rnd() < 0.95 ? 2 : 3;                                // 95% NORMAL, 5% GOOD
  else if (s === 1) team.state = rnd() < 0.7 ? 3 : 2;                            // 70% GOOD, 30% NORMAL
  else team.state = Math.min(4, s + 1) as EconomyState;
}

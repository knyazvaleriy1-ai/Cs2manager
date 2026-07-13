import type { PlayerMatchStats } from '../types';

/** FLTV Rating 3.0 — наш аналог HLTV Rating.
 *  Построен на взвешенных киллах/смертях (энтрифраг = 1.3 килла, последний килл
 *  победного раунда = 0.8, контекст экономики учитывается при начислении
 *  weightedKills: фулл-бай 100%, форс 50%, эко 20%, на эко против фулла 200%,
 *  против форса 140%, пистолетка 90%), плюс урон, импакт и KAST-приближение.
 *  Средний уровень ≈ 1.00. */
export function computeFltvRating(s: PlayerMatchStats): number {
  const r = Math.max(1, s.roundsPlayed);
  const kpr = s.weightedKills / r;                    // средние ~0.66
  const dpr = Math.min(1, s.weightedDeaths / r);      // средние ~0.66
  const adr = s.damage / r;                           // средние ~76
  const impact = (s.entryKills * 0.45 + s.clutchLastKills * 0.3) / r; // средние ~0.15
  const kast = Math.min(1, (s.kills + (r - s.deaths)) / r);           // средние ~0.7

  const rating =
    0.40 * (kpr / 0.48) +
    0.25 * ((1 - dpr) / 0.36) +
    0.15 * (adr / 68) +
    0.10 * (impact / 0.08) +
    0.10 * (kast / 0.79);

  return Math.round(Math.max(0, rating) * 100) / 100;
}

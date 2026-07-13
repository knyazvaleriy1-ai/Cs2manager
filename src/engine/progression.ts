import type { Player } from '../types';
import type { RNG } from './rng';

/** Максимальное изменение рейтинга за календарный год по возрасту. */
export function yearlyCapForAge(age: number): number {
  if (age <= 16) return 5;
  if (age === 17) return 4;
  if (age === 18) return 4;
  if (age === 19) return 3;
  if (age === 20) return 2;
  if (age <= 25) return 1;
  if (age <= 29) return -1;
  if (age <= 32) return -2;
  if (age <= 36) return -3;
  return -5;
}

/** 1-го числа каждого месяца: шанс 20% на изменение рейтинга (±1 шаг)
 *  в пределах годового ограничения, потенциала и границ 1..99. */
export function monthlyTick(p: Player, rnd: RNG): void {
  if (rnd() >= 0.2) return;
  const cap = yearlyCapForAge(p.age);
  const delta = p.yearlyDelta ?? 0;
  if (cap > 0) {
    if (delta >= cap) return;
    if (p.rating >= Math.min(99, p.potential)) return;
    p.rating = Math.min(99, Math.min(p.potential, p.rating + 1));
    p.yearlyDelta = delta + 1;
  } else {
    if (delta <= cap) return;
    if (p.rating <= 1) return;
    p.rating = Math.max(1, p.rating - 1);
    p.yearlyDelta = delta - 1;
  }
}

/** 1 января: возраст +1, годовые дельты обнуляются. */
export function newYearTick(p: Player): void {
  p.age += 1;
  p.yearlyDelta = 0;
}

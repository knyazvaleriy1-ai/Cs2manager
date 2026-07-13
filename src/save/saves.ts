import type { Database, GameState, MapName } from '../types';
import { START_POOL_WEIGHTS, START_RESERVE_WEIGHTS } from '../engine/maps';

declare global {
  interface Window {
    cs2m?: {
      listSaves(): Promise<{ name: string; mtime: number; size: number }[]>;
      writeSave(name: string, data: string): Promise<boolean>;
      readSave(name: string): Promise<string>;
      deleteSave(name: string): Promise<boolean>;
      isOnline(): Promise<boolean>;
      quit(): Promise<void>;
    };
  }
}

const LS_PREFIX = 'cs2m_save_';

// В Electron сейвы — файлы .cs2save в папке игры. В браузере (dev) — localStorage.
export async function listSaves(): Promise<{ name: string; mtime: number; size: number }[]> {
  if (window.cs2m) return window.cs2m.listSaves();
  const out: { name: string; mtime: number; size: number }[] = [];
  for (let i = 0; i < localStorage.length; i++) {
    const key = localStorage.key(i)!;
    if (key.startsWith(LS_PREFIX)) {
      const raw = localStorage.getItem(key)!;
      let mtime = 0;
      try { mtime = JSON.parse(raw).savedAt ?? 0; } catch { /* ignore */ }
      out.push({ name: key.slice(LS_PREFIX.length), mtime, size: raw.length });
    }
  }
  return out.sort((a, b) => b.mtime - a.mtime);
}

export async function writeSave(name: string, state: GameState): Promise<void> {
  const payload = JSON.stringify({ savedAt: Date.now(), state });
  if (window.cs2m) { await window.cs2m.writeSave(name, payload); return; }
  localStorage.setItem(LS_PREFIX + name, payload);
}

export async function readSave(name: string): Promise<GameState> {
  const raw = window.cs2m
    ? await window.cs2m.readSave(name)
    : localStorage.getItem(LS_PREFIX + name);
  if (!raw) throw new Error('Сейв не найден: ' + name);
  return JSON.parse(raw).state as GameState;
}

export async function deleteSave(name: string): Promise<void> {
  if (window.cs2m) { await window.cs2m.deleteSave(name); return; }
  localStorage.removeItem(LS_PREFIX + name);
}

export async function isOnline(): Promise<boolean> {
  if (window.cs2m) return window.cs2m.isOnline();
  if (!navigator.onLine) return false;
  try {
    await fetch('https://www.google.com/generate_204', { mode: 'no-cors', signal: AbortSignal.timeout(4000) });
    return true;
  } catch {
    return false;
  }
}

export function quitGame(): void {
  if (window.cs2m) { void window.cs2m.quit(); return; }
  window.close();
}

export function newGameState(db: Database, saveName: string, userTeamId: string | null): GameState {
  return {
    version: 1,
    createdAt: new Date().toISOString(),
    saveName,
    dbId: db.id,
    db,
    userTeamId,
    date: { year: 2026, month: 1, day: 1 },   // старт — 1 января 2026
    mapPool: Object.keys(START_POOL_WEIGHTS) as MapName[],
    mapPoolWeights: { ...START_POOL_WEIGHTS },
    reserveWeights: { ...START_RESERVE_WEIGHTS },
    mapEnteredYear: Object.fromEntries(Object.keys(START_POOL_WEIGHTS).map((m) => [m, 2024])),
    news: [
      {
        date: '2026-01-01',
        title: 'Добро пожаловать в сезон 2026!',
        body: 'Новый год — новые турниры. BEAST Bounty S1: онлайн-стадия 13–18 января, LAN в Копенгагене 22–25 января. Инвайты — за 10 дней до старта (в первый год сезон начинается раньше обычного). Для команд вне топ-25 открыта регистрация на Roma Empire Cup I (15–18 января, Vila Nova de Gaia, взнос $1000).',
      },
      {
        date: '2026-01-01',
        title: 'BEAST Bounty меняет формат с 2027 года',
        body: 'Организаторы объявили: со следующего сезона турнир сокращается до 16 команд, все матчи пройдут на LAN в Копенгагене, а призовой фонд вырастет до $1.250.000. Распределение: 1 место — 195 FMP и $360k, 2 — 130 и $220k, 3-4 — 90 и $130k, 5-8 — 60 и $65k, 9-16 — 35 и $25k.',
      },
    ],
    history: [],
  };
}

// ---------- Core domain types for CS2 Manager 2026 ----------

export type Role = 'Sniper' | 'IGL' | 'Entry' | 'Lurker' | 'Support' | '2nd Star' | 'IGL-Sniper' | 'Coach';

export type LineupType = 'Classic' | 'IGL Awper' | 'No Awper';

export type MapName =
  | 'de_mirage' | 'de_dust2' | 'de_nuke' | 'de_anubis' | 'de_ancient'
  | 'de_overpass' | 'de_inferno' | 'de_cache' | 'de_vertigo' | 'de_train' | 'de_cbble';

export interface Player {
  id: string;
  nick: string;
  realName: string;
  country: string;       // ISO-ish code: FR, IL, EE, UK...
  age: number;
  rating: number;        // 1..99
  potential: number;     // rating growth cap
  role: Role;
  leadership?: number;   // 0..10, captains (IGL) only
  reputation?: number;   // 0..200
  salaryMonthly: number; // $
  contractUntil: { year: number; month: number }; // inclusive
  yearlyDelta?: number;  // rating change accumulated this calendar year
}

export interface TeamMapStats {
  wins: number;
  losses: number;
}

export interface Team {
  id: string;
  name: string;
  tag: string;
  color: string;          // accent color hex
  budget: number;         // $
  reputation: number;     // 0..200
  bestMap: MapName;
  permban: MapName;
  lineupType: LineupType;
  players: Player[];      // 5 players
  coach?: Player;
  mapStats: Partial<Record<MapName, TeamMapStats>>;
  fmpPoints: number;      // world ranking points, never below 0, no upper cap
  isUserTeam?: boolean;
  isGenerated?: boolean;  // placeholder AI team, replaced when user fills DB
}

export interface Database {
  id: 'classic' | 'realistic' | 'custom';
  label: string;
  author?: string;
  teams: Team[];
}

// ---------- Match engine ----------

export type EconomyState = 0 | 1 | 2 | 3 | 4; // ECO NEED, BAD, NORMAL, GOOD, PERFECT
export type BuyType = 'ECO' | 'FORCE' | 'FULL' | 'PISTOL';

export interface PlayerMatchStats {
  playerId: string;
  nick: string;
  kills: number;
  deaths: number;
  entryKills: number;
  clutchLastKills: number;   // last kill in a won round
  weightedKills: number;     // FLTV-weighted kill value
  weightedDeaths: number;
  roundsPlayed: number;
  damage: number;
  fltvRating: number;
}

export interface RoundLogEntry {
  round: number;
  winner: 0 | 1;
  score: [number, number];
  buys: [BuyType, BuyType];
  events: string[];         // human-readable kill feed
}

export interface MapResult {
  map: MapName;
  pickedBy: 0 | 1 | -1;      // -1 = decider
  score: [number, number];
  winner: 0 | 1;
  overtime: boolean;
  rounds: RoundLogEntry[];
  playerStats: [PlayerMatchStats[], PlayerMatchStats[]];
  startingCT: 0 | 1;
}

export interface VetoStep {
  team: 0 | 1 | -1;          // -1 = decider / system
  action: 'ban' | 'pick' | 'decider';
  map: MapName;
  reason?: string;
}

export interface MatchResult {
  format: 'BO1' | 'BO3' | 'BO5';
  teams: [string, string];   // team ids
  teamNames: [string, string];
  veto: VetoStep[];
  maps: MapResult[];
  mapScore: [number, number];
  winner: 0 | 1;
  hudTheme: string;
}

// ---------- Tournaments ----------

export interface PrizeSlot {
  place: string;             // "1", "2", "3-4", ...
  fmp: number;
  prize: number;             // per team, $
}

export interface TournamentMatchRecord {
  round: string;
  a: string; b: string;      // team ids
  result?: MatchResult;
}

export interface TournamentPlayerAgg {
  playerId: string;
  nick: string;
  teamId: string;
  maps: number;
  kills: number;
  deaths: number;
  ratingSum: number;         // sum of per-map FLTV ratings
}

export interface TournamentResultRow {
  teamId: string;
  place: string;
  fmp: number;
  prize: number;
}

export interface TournamentOutcome {
  name: string;
  matches: TournamentMatchRecord[];
  standings: TournamentResultRow[];
  topPlayers: TournamentPlayerAgg[];  // top-10 by avg rating
  mvp?: TournamentPlayerAgg;
  evps: TournamentPlayerAgg[];
  fmpFromMatches: Record<string, number>;
  prizePool: number;
}

// ---------- Game/save state ----------

export interface NewsItem {
  date: string;              // ISO date
  title: string;
  body: string;
  requiresChoice?: 'pick-opponent';
  choiceOptions?: string[];  // team ids
  resolved?: boolean;
}

export interface GameState {
  version: number;
  createdAt: string;
  saveName: string;
  dbId: Database['id'];
  db: Database;
  userTeamId: string | null;
  date: { year: number; month: number; day: number }; // starts 2026-01-01
  mapPool: MapName[];
  mapPoolWeights: Record<string, number>;   // removal chances for active maps
  reserveWeights: Record<string, number>;   // return chances for reserve maps
  mapEnteredYear: Record<string, number>;   // year map entered pool (rotation lock)
  news: NewsItem[];
  history: TournamentOutcome[];
}

export const MONTH_NAMES_RU = [
  'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
  'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
];

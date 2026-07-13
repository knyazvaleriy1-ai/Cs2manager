import type { Database, Player, Team, MapName } from '../types';

// ---------- The single authored team: Vitality (Realistic) / Yellow Bees (Classic) ----------

interface PlayerSeed {
  nickR: string; nameR: string;
  nickC: string; nameC: string;
  country: string; age: number; rating: number; potential: number;
  role: Player['role'];
  leadership?: number; reputation?: number; salary: number;
  contractUntil: { year: number; month: number };
}

const VITALITY_SEED: PlayerSeed[] = [
  { nickR: 'ZywOo', nameR: 'Mathieu Herbaut', nickC: 'Zewo', nameC: 'Matt Hero',
    country: 'FR', age: 25, rating: 95, potential: 96, role: 'Sniper',
    reputation: 200, salary: 100000, contractUntil: { year: 2028, month: 12 } },
  { nickR: 'apEX', nameR: 'Dan Madesclaire', nickC: 'arex', nameC: 'Dam Nadecar',
    country: 'FR', age: 33, rating: 83, potential: 83, role: 'IGL',
    leadership: 10, reputation: 200, salary: 50000, contractUntil: { year: 2026, month: 12 } },
  { nickR: 'flameZ', nameR: 'Shahar Shushan', nickC: 'flems', nameC: 'Shahzod Sushil',
    country: 'IL', age: 22, rating: 89, potential: 91, role: 'Entry',
    salary: 30000, contractUntil: { year: 2027, month: 12 } },
  { nickR: 'ropz', nameR: 'Robin Kool', nickC: 'rope', nameC: 'Robert Cool',
    country: 'EE', age: 26, rating: 90, potential: 91, role: 'Lurker',
    salary: 40000, contractUntil: { year: 2028, month: 12 } },
  { nickR: 'mezii', nameR: 'William Merriman', nickC: 'mesii', nameC: 'Billy Messiman',
    country: 'UK', age: 27, rating: 85, potential: 86, role: 'Support',
    salary: 25000, contractUntil: { year: 2027, month: 12 } },
];

const VITALITY_COACH: PlayerSeed = {
  nickR: 'XTQZZZ', nameR: 'Rémy Quoniam', nickC: 'stazzz', nameC: 'René Quantum',
  country: 'FR', age: 37, rating: 83, potential: 83, role: 'Coach',
  salary: 20000, contractUntil: { year: 2027, month: 12 },
};

function mkPlayer(s: PlayerSeed, classic: boolean, idPrefix: string): Player {
  return {
    id: `${idPrefix}_${s.nickR.toLowerCase()}`,
    nick: classic ? s.nickC : s.nickR,
    realName: classic ? s.nameC : s.nameR,
    country: s.country,
    age: s.age,
    rating: s.rating,
    potential: s.potential,
    role: s.role,
    leadership: s.leadership,
    reputation: s.reputation ?? 100,
    salaryMonthly: s.salary,
    contractUntil: { ...s.contractUntil },
    yearlyDelta: 0,
  };
}

function mkVitality(classic: boolean): Team {
  return {
    id: 'vitality',
    name: classic ? 'Yellow Bees' : 'Vitality',
    tag: classic ? 'YLWB' : 'VITA',
    color: classic ? '#f5c518' : '#ffd200',
    budget: 2_000_000,
    reputation: 200,
    bestMap: 'de_nuke',
    permban: 'de_ancient',
    lineupType: 'Classic',
    players: VITALITY_SEED.map((s) => mkPlayer(s, classic, 'vita')),
    coach: mkPlayer(VITALITY_COACH, classic, 'vita'),
    mapStats: {
      de_nuke: { wins: 18, losses: 5 },
      de_inferno: { wins: 12, losses: 7 },
      de_overpass: { wins: 10, losses: 7 },
      de_anubis: { wins: 9, losses: 8 },
      de_mirage: { wins: 8, losses: 8 },
      de_dust2: { wins: 6, losses: 8 },
      de_ancient: { wins: 3, losses: 10 },
    },
    fmpPoints: 620,
    isUserTeam: false,
  };
}

// ---------- Procedural placeholder teams (until the user fills the DB) ----------

const GEN_NAMES: [string, string][] = [
  ['Crimson Owls', 'CROW'], ['Nordic Frost', 'FRST'], ['Iron Pact', 'IRON'],
  ['Violet Storm', 'VLST'], ['Baltic Wolves', 'BWLF'], ['Solar Flare', 'SOLR'],
  ['Night Parade', 'NPRD'], ['Steel Verdict', 'STLV'], ['Amber Foxes', 'AMBR'],
  ['Quantum Edge', 'QEDG'], ['Silent Vipers', 'SVPR'], ['Royal Anchors', 'RANC'],
  ['Dust Reapers', 'DSTR'], ['Polar Shift', 'PLSH'], ['Ember Kings', 'EMBK'],
  ['Gale Force', 'GALE'], ['Onyx Ravens', 'ONYX'], ['Static Pulse', 'STAT'],
  ['Marble Titans', 'MRBT'], ['Neon Serpents', 'NEON'], ['Winter Guard', 'WGRD'],
  ['Cobalt Lions', 'CBLT'], ['Rift Walkers', 'RIFT'], ['Ashen Crows', 'ASHC'],
  ['Turbo Falcons', 'TRBF'], ['Lunar Tide', 'LUNR'], ['Granite Bulls', 'GRNB'],
  ['Echo Chamber', 'ECHO'], ['Prime Vortex', 'PVTX'], ['Savage Pines', 'SVPN'],
  ['Scarlet Moths', 'SMTH'], ['Deep Current', 'DPCR'], ['Hollow Point', 'HLPT'],
  ['Zenith Five', 'ZNTH'], ['Void Callers', 'VOID'], ['Copper Hawks', 'CPHK'],
  ['Mirage Mirrors', 'MIRR'], ['Arctic Sons', 'ARCS'], ['Bold Motive', 'BOLD'],
];

const GEN_NICKS = [
  'zorky', 'panter', 'wexler', 'drops', 'nemo', 'kwazar', 'lint', 'shocker', 'preem', 'volt',
  'grizzly', 'saber', 'kudo', 'flick', 'mango', 'rzn', 'texel', 'orbit', 'plasma', 'jinx',
  'howl', 'creed', 'pyro', 'slate', 'venom', 'crux', 'delta', 'ficus', 'omen', 'talon',
  'brisk', 'chrome', 'dexter', 'ember', 'frostb', 'glide', 'hex', 'ion', 'jolt', 'karma',
  'lumen', 'mystic', 'nitro', 'onyx', 'pixel', 'quark', 'raptor', 'sonic', 'tempo', 'ultra',
];

const GEN_COUNTRIES = ['SE', 'DK', 'DE', 'PL', 'UA', 'RU', 'BR', 'US', 'FR', 'FI', 'NO', 'CZ', 'KZ', 'MN', 'CN', 'AU'];
const GEN_COLORS = ['#e74c3c', '#3498db', '#2ecc71', '#e67e22', '#9b59b6', '#1abc9c', '#f1c40f', '#e84393', '#00cec9', '#6c5ce7'];
const ACTIVE_MAPS: MapName[] = ['de_mirage', 'de_dust2', 'de_nuke', 'de_anubis', 'de_ancient', 'de_overpass', 'de_inferno'];
const ROLES: Player['role'][] = ['Sniper', 'IGL', 'Entry', 'Lurker', 'Support'];

// Deterministic PRNG so the generated world is stable per DB
function mulberry32(seed: number) {
  let a = seed >>> 0;
  return () => {
    a |= 0; a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function generateTeam(index: number, strengthTier: number, seed: number): Team {
  const rnd = mulberry32(seed * 7919 + index * 104729);
  const [name, tag] = GEN_NAMES[index % GEN_NAMES.length];
  const base = Math.max(55, 92 - strengthTier * 3 - Math.floor(rnd() * 6));
  const players: Player[] = ROLES.map((role, i) => {
    const rating = Math.min(97, Math.max(50, base + Math.floor(rnd() * 9) - 4));
    const age = 17 + Math.floor(rnd() * 14);
    return {
      id: `gen${index}_${i}`,
      nick: GEN_NICKS[Math.floor(rnd() * GEN_NICKS.length)] + (index % 10),
      realName: 'TBD Player',
      country: GEN_COUNTRIES[Math.floor(rnd() * GEN_COUNTRIES.length)],
      age,
      rating,
      potential: Math.min(99, rating + (age < 22 ? 4 + Math.floor(rnd() * 5) : Math.floor(rnd() * 2))),
      role,
      leadership: role === 'IGL' ? 4 + Math.floor(rnd() * 7) : undefined,
      reputation: 40 + Math.floor(rnd() * 140),
      salaryMonthly: 3000 + Math.floor(rnd() * 40) * 1000,
      contractUntil: { year: 2026 + Math.floor(rnd() * 3), month: 12 },
      yearlyDelta: 0,
    };
  });
  const coach: Player = {
    id: `gen${index}_coach`,
    nick: 'coach' + index,
    realName: 'TBD Coach',
    country: GEN_COUNTRIES[Math.floor(rnd() * GEN_COUNTRIES.length)],
    age: 28 + Math.floor(rnd() * 15),
    rating: Math.max(40, base - 6 + Math.floor(rnd() * 10)),
    potential: 90,
    role: 'Coach',
    salaryMonthly: 5000 + Math.floor(rnd() * 15) * 1000,
    contractUntil: { year: 2027, month: 12 },
    yearlyDelta: 0,
  };
  const bestMap = ACTIVE_MAPS[Math.floor(rnd() * ACTIVE_MAPS.length)];
  let permban = ACTIVE_MAPS[Math.floor(rnd() * ACTIVE_MAPS.length)];
  if (permban === bestMap) permban = ACTIVE_MAPS[(ACTIVE_MAPS.indexOf(bestMap) + 3) % ACTIVE_MAPS.length];
  const mapStats: Team['mapStats'] = {};
  for (const m of ACTIVE_MAPS) {
    const bias = m === bestMap ? 8 : m === permban ? -6 : 0;
    const wins = Math.max(1, 8 + bias + Math.floor(rnd() * 6));
    const losses = Math.max(1, 8 - bias + Math.floor(rnd() * 6));
    mapStats[m] = { wins, losses };
  }
  return {
    id: `gen_${index}`,
    name, tag,
    color: GEN_COLORS[index % GEN_COLORS.length],
    budget: 100_000 + Math.floor(rnd() * 1_500_000),
    reputation: Math.max(10, 190 - strengthTier * 12 - Math.floor(rnd() * 20)),
    bestMap, permban,
    lineupType: rnd() < 0.15 ? 'IGL Awper' : rnd() < 0.08 ? 'No Awper' : 'Classic',
    players, coach, mapStats,
    fmpPoints: Math.max(0, 900 - strengthTier * 55 - Math.floor(rnd() * 60)),
    isGenerated: true,
  };
}

/** Build a database. One authored team (Vitality / Yellow Bees) + generated placeholders
 *  so tournaments are playable until the user fills the DB himself. */
export function buildDatabase(id: 'classic' | 'realistic', teamCount = 40): Database {
  const classic = id === 'classic';
  const teams: Team[] = [mkVitality(classic)];
  for (let i = 0; i < teamCount - 1; i++) {
    teams.push(generateTeam(i, Math.floor(i / 3), classic ? 1 : 2));
  }
  return {
    id,
    label: classic ? 'Classic' : 'Realistic 2026',
    author: classic ? undefined : 'by knyazvitaliy37',
    teams,
  };
}

export function sortByFmp(teams: Team[]): Team[] {
  return [...teams].sort((a, b) => b.fmpPoints - a.fmpPoints);
}

/** World ranking position of a team (1-based) */
export function worldRank(teams: Team[], teamId: string): number {
  return sortByFmp(teams).findIndex((t) => t.id === teamId) + 1;
}

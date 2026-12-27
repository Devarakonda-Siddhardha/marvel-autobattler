export const ROSTER = [
  // 18 Starter Unlocked Heroes & Villains
  { id: "spider_man", name: "Spider-Man", faction: "hero", cost: 1, range: 3, traits: ["Avengers", "Striker"], starter: true },
  { id: "wolverine", name: "Wolverine", faction: "hero", cost: 1, range: 1, traits: ["X-Men", "Vanguard"], starter: true },
  { id: "solar_archer", name: "Hawkeye", faction: "hero", cost: 1, range: 4, traits: ["Avengers", "Tech", "Striker"], starter: true },
  { id: "black_panther", name: "Black Panther", faction: "hero", cost: 2, range: 1, traits: ["Avengers", "Tech", "Striker"], starter: true },
  { id: "captain_america", name: "Captain America", faction: "hero", cost: 2, range: 1, traits: ["Avengers", "Vanguard"], starter: true },
  { id: "storm", name: "Storm", faction: "hero", cost: 2, range: 3, traits: ["X-Men", "Arcanist"], starter: true },
  { id: "blink_runner", name: "Quicksilver", faction: "hero", cost: 2, range: 1, traits: ["Avengers", "X-Men", "Striker"], starter: true },
  { id: "frost_sentinel", name: "Iceman", faction: "hero", cost: 2, range: 3, traits: ["X-Men", "Arcanist"], starter: true },
  { id: "iron_man", name: "Iron Man", faction: "hero", cost: 3, range: 3, traits: ["Avengers", "Tech", "Striker"], starter: true },
  { id: "hulk", name: "Hulk", faction: "hero", cost: 3, range: 1, traits: ["Avengers", "Vanguard"], starter: true },
  { id: "pyro_nova", name: "Human Torch", faction: "hero", cost: 3, range: 3, traits: ["Cosmic", "Arcanist"], starter: true },
  { id: "psion_blade", name: "Psylocke", faction: "hero", cost: 3, range: 1, traits: ["X-Men", "Mystic", "Striker"], starter: true },
  { id: "doctor_strange", name: "Doctor Strange", faction: "hero", cost: 4, range: 4, traits: ["Mystic", "Arcanist"], starter: true },
  { id: "thor", name: "Thor", faction: "hero", cost: 4, range: 1, traits: ["Avengers", "Cosmic", "Vanguard"], starter: true },
  { id: "scarlet_witch", name: "Scarlet Witch", faction: "hero", cost: 5, range: 4, traits: ["Avengers", "Mystic", "Arcanist"], starter: true },
  { id: "venom", name: "Venom", faction: "villain", cost: 1, range: 2, traits: ["Cabal", "Vanguard"], starter: true },
  { id: "loki", name: "Loki", faction: "villain", cost: 2, range: 3, traits: ["Cabal", "Mystic", "Arcanist"], starter: true },
  { id: "ultron", name: "Ultron", faction: "villain", cost: 3, range: 3, traits: ["Cabal", "Tech", "Striker"], starter: true },

  // 12 Unlockable via Chests, Shards & Gems
  { id: "daredevil", name: "Daredevil", faction: "hero", cost: 2, range: 1, traits: ["Avengers", "Striker"], starter: false },
  { id: "deadpool", name: "Deadpool", faction: "hero", cost: 3, range: 1, traits: ["X-Men", "Striker"], starter: false },
  { id: "green_goblin", name: "Green Goblin", faction: "villain", cost: 3, range: 3, traits: ["Cabal", "Tech", "Striker"], starter: false },
  { id: "ghost_rider", name: "Ghost Rider", faction: "hero", cost: 4, range: 2, traits: ["Mystic", "Vanguard"], starter: false },
  { id: "juggernaut", name: "Juggernaut", faction: "villain", cost: 4, range: 1, traits: ["Cabal", "X-Men", "Vanguard"], starter: false },
  { id: "magneto", name: "Magneto", faction: "villain", cost: 4, range: 3, traits: ["X-Men", "Cabal", "Arcanist"], starter: false },
  { id: "doctor_doom", name: "Doctor Doom", faction: "villain", cost: 4, range: 3, traits: ["Cabal", "Tech", "Mystic"], starter: false },
  { id: "star_knight", name: "Nova", faction: "hero", cost: 4, range: 2, traits: ["Avengers", "Cosmic", "Vanguard"], starter: false },
  { id: "shadow_reaper", name: "Hela", faction: "villain", cost: 4, range: 3, traits: ["Cabal", "Mystic", "Striker"], starter: false },
  { id: "silver_surfer", name: "Silver Surfer", faction: "hero", cost: 5, range: 4, traits: ["Cosmic", "Arcanist"], starter: false },
  { id: "thanos", name: "Thanos", faction: "villain", cost: 5, range: 1, traits: ["Cabal", "Cosmic", "Vanguard"], starter: false },
  { id: "titan_colossus", name: "Sentinel", faction: "villain", cost: 5, range: 2, traits: ["Cabal", "Tech", "Vanguard"], starter: false },
];

export const ROSTER_BY_ID = new Map(ROSTER.map((u) => [u.id, u]));
export const STARTER_UNLOCKED_IDS = ROSTER.filter((u) => u.starter).map((u) => u.id);
export const VALID_UNIT_IDS = new Set(ROSTER.map((u) => u.id));

export const SHARD_COST_BY_TIER = { 1: 10, 2: 15, 3: 25, 4: 40, 5: 60 };
export const GEM_COST_MULT = 40;

export const VALID_EMBLEMS = new Set([
  "trait_avengers",
  "trait_cosmic",
  "trait_mystic",
  "trait_tech",
  "trait_xmen",
  "trait_cabal",
]);

export const CHEST_DEFS = {
  supply: {
    type: "supply",
    name: "Supply Chest",
    durationMs: 60 * 1000,
    instantGems: 15,
    coins: [45, 85],
    gems: [4, 10],
    shardRolls: 2,
    shardAmount: [4, 8],
    directUnlockChance: 0.08,
  },
  ranked: {
    type: "ranked",
    name: "Ranked Chest",
    durationMs: 120 * 1000,
    instantGems: 25,
    coins: [90, 160],
    gems: [10, 20],
    shardRolls: 3,
    shardAmount: [7, 13],
    directUnlockChance: 0.22,
  },
  heroic: {
    type: "heroic",
    name: "Heroic Chest",
    durationMs: 180 * 1000,
    instantGems: 30,
    coins: [120, 210],
    gems: [14, 26],
    shardRolls: 3,
    shardAmount: [10, 18],
    directUnlockChance: 0.35,
  },
  cosmic: {
    type: "cosmic",
    name: "Cosmic Chest",
    durationMs: 300 * 1000,
    instantGems: 40,
    coins: [220, 360],
    gems: [24, 44],
    shardRolls: 4,
    shardAmount: [14, 25],
    directUnlockChance: 0.55,
  },
};

export function getShardCost(unitId) {
  const u = ROSTER_BY_ID.get(unitId);
  if (!u) return 40;
  return SHARD_COST_BY_TIER[u.cost] || 40;
}

export function getGemCost(unitId) {
  const u = ROSTER_BY_ID.get(unitId);
  if (!u) return 160;
  return u.cost * GEM_COST_MULT;
}

export function getRankTier(elo) {
  const r = Number(elo) || 1000;
  if (r >= 2200) return "Cosmic";
  if (r >= 1900) return "Vibranium";
  if (r >= 1650) return "Diamond";
  if (r >= 1450) return "Platinum";
  if (r >= 1250) return "Gold";
  if (r >= 1100) return "Silver";
  return "Bronze";
}

export function getRivalProfiles() {
  return [
    {
      uid: "rival_stark_tower",
      displayName: "StarkTactician",
      emblem: "trait_tech",
      platform: "desktop",
      elo: 1040,
      favoriteHero: "iron_man",
      squads: [
        [
          { id: "captain_america", star: 1, col: 2, row: 2 },
          { id: "spider_man", star: 1, col: 1, row: 0 },
        ],
        [
          { id: "captain_america", star: 1, col: 2, row: 2 },
          { id: "black_panther", star: 1, col: 3, row: 2 },
          { id: "solar_archer", star: 1, col: 4, row: 0 },
        ],
        [
          { id: "captain_america", star: 2, col: 2, row: 2 },
          { id: "iron_man", star: 1, col: 2, row: 0 },
          { id: "spider_man", star: 2, col: 0, row: 0 },
          { id: "black_panther", star: 1, col: 3, row: 2 },
        ],
        [
          { id: "hulk", star: 1, col: 2, row: 2 },
          { id: "captain_america", star: 2, col: 3, row: 2 },
          { id: "iron_man", star: 2, col: 2, row: 0 },
          { id: "solar_archer", star: 2, col: 4, row: 0 },
          { id: "spider_man", star: 2, col: 0, row: 0 },
        ],
        [
          { id: "hulk", star: 2, col: 2, row: 2 },
          { id: "thor", star: 1, col: 3, row: 2 },
          { id: "iron_man", star: 2, col: 2, row: 0 },
          { id: "scarlet_witch", star: 1, col: 3, row: 0 },
          { id: "spider_man", star: 2, col: 0, row: 0 },
        ],
      ],
    },
    {
      uid: "rival_xavier_mobile",
      displayName: "KrakoaRunner",
      emblem: "trait_xmen",
      platform: "mobile",
      elo: 1120,
      favoriteHero: "wolverine",
      squads: [
        [
          { id: "wolverine", star: 1, col: 2, row: 2 },
          { id: "storm", star: 1, col: 3, row: 0 },
        ],
        [
          { id: "wolverine", star: 2, col: 2, row: 2 },
          { id: "blink_runner", star: 1, col: 3, row: 2 },
          { id: "frost_sentinel", star: 1, col: 1, row: 0 },
        ],
        [
          { id: "wolverine", star: 2, col: 2, row: 2 },
          { id: "deadpool", star: 1, col: 3, row: 2 },
          { id: "frost_sentinel", star: 2, col: 1, row: 0 },
          { id: "storm", star: 1, col: 4, row: 0 },
        ],
        [
          { id: "juggernaut", star: 1, col: 2, row: 2 },
          { id: "wolverine", star: 2, col: 3, row: 2 },
          { id: "psion_blade", star: 2, col: 1, row: 2 },
          { id: "storm", star: 2, col: 4, row: 0 },
          { id: "magneto", star: 1, col: 2, row: 0 },
        ],
        [
          { id: "juggernaut", star: 2, col: 2, row: 2 },
          { id: "wolverine", star: 2, col: 3, row: 2 },
          { id: "deadpool", star: 2, col: 1, row: 2 },
          { id: "magneto", star: 2, col: 2, row: 0 },
          { id: "frost_sentinel", star: 2, col: 4, row: 0 },
        ],
      ],
    },
    {
      uid: "rival_latveria_boss",
      displayName: "DoomsdayMobile",
      emblem: "trait_cabal",
      platform: "mobile",
      elo: 1180,
      favoriteHero: "doctor_doom",
      squads: [
        [
          { id: "venom", star: 1, col: 2, row: 1 },
          { id: "loki", star: 1, col: 3, row: 0 },
        ],
        [
          { id: "venom", star: 2, col: 2, row: 1 },
          { id: "ultron", star: 1, col: 1, row: 0 },
          { id: "green_goblin", star: 1, col: 4, row: 0 },
        ],
        [
          { id: "venom", star: 2, col: 2, row: 1 },
          { id: "green_goblin", star: 2, col: 4, row: 0 },
          { id: "doctor_doom", star: 1, col: 1, row: 0 },
          { id: "loki", star: 2, col: 3, row: 0 },
        ],
        [
          { id: "juggernaut", star: 1, col: 2, row: 2 },
          { id: "venom", star: 2, col: 3, row: 1 },
          { id: "doctor_doom", star: 1, col: 1, row: 0 },
          { id: "shadow_reaper", star: 1, col: 3, row: 0 },
          { id: "green_goblin", star: 2, col: 4, row: 0 },
        ],
        [
          { id: "thanos", star: 1, col: 2, row: 2 },
          { id: "doctor_doom", star: 2, col: 1, row: 0 },
          { id: "shadow_reaper", star: 2, col: 3, row: 0 },
          { id: "magneto", star: 1, col: 4, row: 0 },
          { id: "ultron", star: 2, col: 0, row: 0 },
        ],
      ],
    },
  ];
}

import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import cors from "cors";
import express from "express";
import admin from "firebase-admin";
import { getFirestore } from "firebase-admin/firestore";
import {
  CHEST_DEFS,
  ROSTER,
  ROSTER_BY_ID,
  STARTER_UNLOCKED_IDS,
  VALID_EMBLEMS,
  VALID_UNIT_IDS,
  getGemCost,
  getRankTier,
  getRivalProfiles,
  getShardCost,
} from "./roster.js";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const configPath = path.join(__dirname, "firebase-applet-config.json");
const firebaseConfig = JSON.parse(fs.readFileSync(configPath, "utf8"));
const DATABASE_ID = firebaseConfig.firestoreDatabaseId || "marvel-autobattler-db";

const adminApp = admin.apps.length
  ? admin.app()
  : admin.initializeApp({ projectId: firebaseConfig.projectId });
const db = getFirestore(adminApp, DATABASE_ID);
const auth = admin.auth(adminApp);

const app = express();
app.use(cors());
app.use(express.json({ limit: "256kb" }));

const PUBLIC_DIR = path.join(__dirname, "public");
app.use(express.static(PUBLIC_DIR));

function nowMs() {
  return Date.now();
}

function randInt(min, max) {
  return Math.floor(Math.random() * (max - min + 1)) + min;
}

function cleanPlatform(p) {
  const s = String(p || "desktop").toLowerCase();
  if (s === "mobile" || s === "android" || s === "ios") return "mobile";
  if (s === "web") return "web";
  return "desktop";
}

function cleanName(name, fallback = "Commander") {
  const s = String(name || "")
    .replace(/[\r\n\t<>]/g, " ")
    .trim()
    .slice(0, 28);
  return s || fallback;
}

function cleanEmblem(e) {
  const s = String(e || "trait_avengers").trim();
  return VALID_EMBLEMS.has(s) ? s : "trait_avengers";
}

function sanitizeBoardSnapshot(board) {
  if (!Array.isArray(board)) return [];
  const out = [];
  for (const item of board.slice(0, 9)) {
    if (!item || typeof item !== "object") continue;
    const id = String(item.id || "").trim();
    if (!VALID_UNIT_IDS.has(id)) continue;
    const star = Math.max(1, Math.min(3, Math.round(Number(item.star) || 1)));
    const col = Math.max(0, Math.min(5, Math.round(Number(item.col) || 0)));
    const row = Math.max(0, Math.min(2, Math.round(Number(item.row) || 0)));
    out.push({ id, star, col, row });
  }
  return out;
}

function sanitizeDecks(decks) {
  if (!Array.isArray(decks)) return [];
  const out = [];
  for (const d of decks.slice(0, 12)) {
    if (!d || typeof d !== "object") continue;
    const id = String(d.id || "").trim().slice(0, 48);
    if (!id) continue;
    const name = cleanName(d.name, "Custom Squad");
    const rawUnits = Array.isArray(d.unit_ids) ? d.unit_ids : [];
    const seen = new Set();
    const unitIds = [];
    for (const uid of rawUnits) {
      const s = String(uid || "").trim();
      if (VALID_UNIT_IDS.has(s) && !seen.has(s)) {
        seen.add(s);
        unitIds.push(s);
      }
    }
    out.push({ id, name, desc: `Custom deck (${unitIds.length} units)`, unit_ids: unitIds, is_preset: false });
  }
  return out;
}

function sanitizeCustomization(cust) {
  const validThemes = new Set(["skyforge_titanium", "astral_sanctum", "glacier_citadel", "volcanic_foundry"]);
  const validAuras = new Set(["cyan_holo", "solar_gold", "crimson_pulse", "astral_violet", "emerald_plasma"]);
  const src = cust && typeof cust === "object" ? cust : {};
  const theme = String(src.arena_theme_id || "skyforge_titanium");
  const aura = String(src.aura_style_id || "cyan_holo");
  const speed = Math.max(1.0, Math.min(2.0, Number(src.default_speed) || 1.0));
  return {
    arena_theme_id: validThemes.has(theme) ? theme : "skyforge_titanium",
    aura_style_id: validAuras.has(aura) ? aura : "cyan_holo",
    default_speed: speed,
    camera_shake: src.camera_shake !== false,
    speech_bubbles: src.speech_bubbles !== false,
  };
}

function makeChest(type, readyImmediately = false) {
  const def = CHEST_DEFS[type] || CHEST_DEFS.supply;
  return {
    id: `chest_${crypto.randomBytes(6).toString("hex")}`,
    type: def.type,
    name: def.name,
    unlockAtMs: readyImmediately ? nowMs() - 1000 : 0,
    durationMs: def.durationMs,
    instantGems: def.instantGems,
    ready: Boolean(readyImmediately),
    createdAtMs: nowMs(),
  };
}

function normalizeChests(chests) {
  if (!Array.isArray(chests)) return [];
  const t = nowMs();
  return chests.slice(0, 4).map((c) => {
    const def = CHEST_DEFS[c.type] || CHEST_DEFS.supply;
    const unlockAtMs = Number(c.unlockAtMs) || 0;
    const ready = Boolean(c.ready) || (unlockAtMs > 0 && t >= unlockAtMs);
    return {
      id: String(c.id || `chest_${crypto.randomBytes(4).toString("hex")}`),
      type: def.type,
      name: def.name,
      unlockAtMs,
      durationMs: def.durationMs,
      instantGems: def.instantGems,
      ready,
      createdAtMs: Number(c.createdAtMs) || t,
    };
  });
}

function makeDefaultProfile(uid, userRecord, platform = "desktop") {
  const fallbackName = userRecord?.name
    ? String(userRecord.name).split(" ")[0]
    : "Commander";
  return {
    uid,
    displayName: cleanName(fallbackName, "Commander"),
    emblem: "trait_avengers",
    platform: cleanPlatform(platform),
    elo: 1000,
    rankTier: getRankTier(1000),
    wins: 0,
    losses: 0,
    pveWins: 0,
    bestRound: 0,
    winStreak: 0,
    totalMatches: 0,
    goldCoins: 250,
    gems: 100,
    unlockedUnits: [...STARTER_UNLOCKED_IDS],
    unitShards: {},
    chests: [makeChest("heroic", true), makeChest("supply", false)],
    decks: [],
    activeDeckId: "all_stars",
    customization: sanitizeCustomization({}),
    lastBoardSnapshot: [
      { id: "spider_man", star: 1, col: 2, row: 0 },
      { id: "captain_america", star: 1, col: 2, row: 2 },
    ],
    favoriteHero: "spider_man",
    updatedAtMs: nowMs(),
  };
}

async function syncLeaderboard(profile) {
  const entry = {
    uid: profile.uid,
    displayName: cleanName(profile.displayName),
    emblem: cleanEmblem(profile.emblem),
    platform: cleanPlatform(profile.platform),
    elo: Math.max(0, Math.round(Number(profile.elo) || 1000)),
    rankTier: getRankTier(profile.elo),
    wins: Math.max(0, Math.round(Number(profile.wins) || 0)),
    losses: Math.max(0, Math.round(Number(profile.losses) || 0)),
    bestRound: Math.max(0, Math.round(Number(profile.bestRound) || 0)),
    favoriteHero: VALID_UNIT_IDS.has(profile.favoriteHero) ? profile.favoriteHero : "spider_man",
    updatedAtMs: nowMs(),
  };
  await db.collection("leaderboard").doc(profile.uid).set(entry, { merge: true });
  return entry;
}

async function getOrCreateProfile(uid, userToken, platformHint) {
  const ref = db.collection("profiles").doc(uid);
  const snap = await ref.get();
  if (snap.exists) {
    const data = snap.data();
    data.chests = normalizeChests(data.chests);
    data.rankTier = getRankTier(data.elo);
    if (!Array.isArray(data.unlockedUnits) || data.unlockedUnits.length === 0) {
      data.unlockedUnits = [...STARTER_UNLOCKED_IDS];
    }
    return { ref, profile: data };
  }
  const fresh = makeDefaultProfile(uid, userToken, platformHint);
  await ref.set(fresh);
  await syncLeaderboard(fresh);
  return { ref, profile: fresh };
}

function getRequestBaseUrl(req) {
  if (process.env.PUBLIC_BASE_URL) return process.env.PUBLIC_BASE_URL.replace(/\/$/, "");
  const proto = req.headers["x-forwarded-proto"] || req.protocol || "https";
  const host = req.headers["x-forwarded-host"] || req.headers.host;
  return `${proto}://${host}`;
}

async function verifyAuth(req, res, next) {
  try {
    const header = String(req.headers.authorization || "");
    if (!header.startsWith("Bearer ")) {
      return res.status(401).json({ error: "Missing Bearer authorization token." });
    }
    const idToken = header.slice(7).trim();
    if (!idToken) return res.status(401).json({ error: "Empty authorization token." });
    const decoded = await auth.verifyIdToken(idToken);
    req.user = decoded;
    return next();
  } catch (err) {
    return res.status(401).json({ error: "Invalid or expired sign-in token." });
  }
}

function computeEloDelta(ratingA, ratingB, scoreA) {
  const K = 32;
  const expectedA = 1 / (1 + Math.pow(10, (ratingB - ratingA) / 400));
  return Math.round(K * (scoreA - expectedA));
}

function buildRoundSquadFromSnapshot(snapshot, roundNum, fallbackHero = "spider_man") {
  const targetCount = Math.min(5, roundNum + 1);
  const starBoost = roundNum >= 4 ? 2 : 1;
  const clean = sanitizeBoardSnapshot(snapshot);
  if (clean.length === 0) {
    const rival = getRivalProfiles()[0];
    return rival.squads[Math.min(rival.squads.length - 1, Math.max(0, roundNum - 1))];
  }
  const squad = [];
  for (let i = 0; i < Math.min(targetCount, clean.length); i++) {
    const u = clean[i];
    squad.push({
      id: u.id,
      star: Math.min(3, Math.max(u.star, i === 0 && roundNum >= 3 ? starBoost : u.star)),
      col: u.col,
      row: u.row,
    });
  }
  // Pad early/short snapshots with thematic heroes so late ranked rounds stay exciting
  const fillerIds = ["captain_america", "iron_man", "thor", "storm", "doctor_strange"];
  let idx = 0;
  while (squad.length < targetCount) {
    const fid = squad.length === 0 && VALID_UNIT_IDS.has(fallbackHero)
      ? fallbackHero
      : fillerIds[idx % fillerIds.length];
    const umeta = ROSTER_BY_ID.get(fid);
    const col = (idx + 1) % 6;
    const row = umeta && umeta.range > 1 ? 0 : 2;
    squad.push({ id: fid, star: roundNum >= 4 ? 2 : 1, col, row });
    idx++;
  }
  return squad;
}

// ============================================================================
// PUBLIC ROUTES
// ============================================================================

app.get("/api/health", (_req, res) => {
  res.json({ ok: true, rosterCount: ROSTER.length, serverTimeMs: nowMs() });
});

app.get("/api/config", (_req, res) => {
  res.json({
    apiKey: firebaseConfig.apiKey,
    authDomain: firebaseConfig.authDomain,
    projectId: firebaseConfig.projectId,
    appId: firebaseConfig.appId,
    firestoreDatabaseId: DATABASE_ID,
  });
});

app.get("/api/roster", (_req, res) => {
  res.json({
    roster: ROSTER.map((u) => ({
      ...u,
      shardCost: getShardCost(u.id),
      gemCost: getGemCost(u.id),
    })),
    chests: CHEST_DEFS,
  });
});

app.get("/api/leaderboard", async (_req, res) => {
  try {
    const snap = await db.collection("leaderboard").orderBy("elo", "desc").limit(50).get();
    const entries = snap.docs.map((doc) => doc.data());
    if (entries.length < 3) {
      const existingIds = new Set(entries.map((e) => e.uid));
      for (const r of getRivalProfiles()) {
        if (!existingIds.has(r.uid)) {
          entries.push({
            uid: r.uid,
            displayName: r.displayName,
            emblem: r.emblem,
            platform: r.platform,
            elo: r.elo,
            rankTier: getRankTier(r.elo),
            wins: 14,
            losses: 6,
            bestRound: 12,
            favoriteHero: r.favoriteHero,
            isRival: true,
          });
        }
      }
      entries.sort((a, b) => (Number(b.elo) || 0) - (Number(a.elo) || 0));
    }
    return res.json({ entries, serverTimeMs: nowMs() });
  } catch (err) {
    console.error("leaderboard error:", err);
    return res.status(500).json({ error: "Failed to load leaderboard." });
  }
});

// ============================================================================
// DEVICE GOOGLE SIGN-IN LINK FLOW (DESKTOP & ANDROID <-> WEB PORTAL)
// ============================================================================

app.post("/api/device/start", async (req, res) => {
  try {
    const platform = cleanPlatform(req.body?.platform);
    const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    let code = "";
    const bytes = crypto.randomBytes(6);
    for (let i = 0; i < 6; i++) code += alphabet[bytes[i] % alphabet.length];
    const expiresInSec = 300;
    const doc = {
      code,
      platform,
      status: "pending",
      uid: "",
      customToken: "",
      expiresAtMs: nowMs() + expiresInSec * 1000,
    };
    await db.collection("deviceLinks").doc(code).set(doc);
    const base = getRequestBaseUrl(req);
    return res.json({
      code,
      linkUrl: `${base}/link?code=${code}`,
      expiresInSec,
    });
  } catch (err) {
    console.error("device/start error:", err);
    return res.status(500).json({ error: "Failed to create link code." });
  }
});

app.post("/api/device/approve", verifyAuth, async (req, res) => {
  try {
    const code = String(req.body?.code || "").toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 6);
    if (code.length !== 6) return res.status(400).json({ error: "Enter a valid 6-character link code." });
    const ref = db.collection("deviceLinks").doc(code);
    const snap = await ref.get();
    if (!snap.exists) return res.status(404).json({ error: "Link code not found or expired." });
    const data = snap.data();
    if (nowMs() > Number(data.expiresAtMs || 0)) {
      await ref.delete();
      return res.status(410).json({ error: "Link code expired. Request a new code in the game." });
    }
    if (data.status !== "pending") {
      return res.status(409).json({ error: "Link code was already used." });
    }
    const customToken = await auth.createCustomToken(req.user.uid);
    await getOrCreateProfile(req.user.uid, req.user, data.platform || "desktop");
    await ref.update({
      status: "approved",
      uid: req.user.uid,
      customToken,
    });
    return res.json({ ok: true, uid: req.user.uid });
  } catch (err) {
    console.error("device/approve error:", err);
    return res.status(500).json({ error: "Failed to approve device link." });
  }
});

app.get("/api/device/poll", async (req, res) => {
  try {
    const code = String(req.query.code || "").toUpperCase().replace(/[^A-Z0-9]/g, "").slice(0, 6);
    if (code.length !== 6) return res.status(400).json({ error: "Invalid code." });
    const ref = db.collection("deviceLinks").doc(code);
    const result = await db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      if (!snap.exists) return { http: 404, body: { status: "expired" } };
      const data = snap.data();
      if (nowMs() > Number(data.expiresAtMs || 0)) {
        tx.delete(ref);
        return { http: 410, body: { status: "expired" } };
      }
      if (data.status !== "approved" || !data.customToken) {
        return { http: 200, body: { status: "pending" } };
      }
      tx.delete(ref);
      return {
        http: 200,
        body: {
          status: "approved",
          uid: data.uid,
          customToken: data.customToken,
          apiKey: firebaseConfig.apiKey,
        },
      };
    });
    return res.status(result.http).json(result.body);
  } catch (err) {
    console.error("device/poll error:", err);
    return res.status(500).json({ error: "Poll failed." });
  }
});

// ============================================================================
// PROFILE, COLLECTION, CHESTS & PVE RESULTS
// ============================================================================

app.get("/api/profile", verifyAuth, async (req, res) => {
  try {
    const { profile } = await getOrCreateProfile(req.user.uid, req.user, req.query.platform);
    return res.json({ profile, serverTimeMs: nowMs() });
  } catch (err) {
    console.error("GET /api/profile error:", err);
    return res.status(500).json({ error: "Failed to load profile." });
  }
});

app.put("/api/profile", verifyAuth, async (req, res) => {
  try {
    const { ref, profile } = await getOrCreateProfile(req.user.uid, req.user, req.body?.platform);
    const body = req.body || {};
    if (typeof body.displayName === "string") profile.displayName = cleanName(body.displayName, profile.displayName);
    if (typeof body.emblem === "string") profile.emblem = cleanEmblem(body.emblem);
    if (typeof body.platform === "string") profile.platform = cleanPlatform(body.platform);
    if (Array.isArray(body.decks)) profile.decks = sanitizeDecks(body.decks);
    if (typeof body.activeDeckId === "string") profile.activeDeckId = body.activeDeckId.trim().slice(0, 64) || "all_stars";
    if (body.customization && typeof body.customization === "object") {
      profile.customization = sanitizeCustomization(body.customization);
    }
    if (Array.isArray(body.lastBoardSnapshot) && body.lastBoardSnapshot.length > 0) {
      profile.lastBoardSnapshot = sanitizeBoardSnapshot(body.lastBoardSnapshot);
    }
    if (typeof body.favoriteHero === "string" && VALID_UNIT_IDS.has(body.favoriteHero)) {
      profile.favoriteHero = body.favoriteHero;
    }
    profile.updatedAtMs = nowMs();
    await ref.set(profile, { merge: true });
    await syncLeaderboard(profile);
    return res.json({ profile, serverTimeMs: nowMs() });
  } catch (err) {
    console.error("PUT /api/profile error:", err);
    return res.status(500).json({ error: "Failed to save profile." });
  }
});

app.post("/api/chests/start", verifyAuth, async (req, res) => {
  try {
    const chestId = String(req.body?.chestId || "");
    const { ref, profile } = await getOrCreateProfile(req.user.uid, req.user);
    const chests = normalizeChests(profile.chests);
    const alreadyUnlocking = chests.find((c) => !c.ready && c.unlockAtMs > nowMs());
    if (alreadyUnlocking && alreadyUnlocking.id !== chestId) {
      return res.status(409).json({ error: "Another chest is already unlocking." });
    }
    const target = chests.find((c) => c.id === chestId);
    if (!target) return res.status(404).json({ error: "Chest not found." });
    if (target.ready) return res.json({ profile, serverTimeMs: nowMs() });
    target.unlockAtMs = nowMs() + target.durationMs;
    profile.chests = chests;
    profile.updatedAtMs = nowMs();
    await ref.set({ chests: profile.chests, updatedAtMs: profile.updatedAtMs }, { merge: true });
    return res.json({ profile, serverTimeMs: nowMs() });
  } catch (err) {
    console.error("chests/start error:", err);
    return res.status(500).json({ error: "Failed to start chest timer." });
  }
});

app.post("/api/chests/open", verifyAuth, async (req, res) => {
  try {
    const chestId = String(req.body?.chestId || "");
    const instant = Boolean(req.body?.instant);
    const { ref, profile } = await getOrCreateProfile(req.user.uid, req.user);
    const chests = normalizeChests(profile.chests);
    const idx = chests.findIndex((c) => c.id === chestId);
    if (idx === -1) return res.status(404).json({ error: "Chest not found." });
    const chest = chests[idx];
    const def = CHEST_DEFS[chest.type] || CHEST_DEFS.supply;

    if (!chest.ready) {
      if (!instant) {
        return res.status(400).json({ error: "Chest is still locked. Start timer or open with Gems." });
      }
      if ((Number(profile.gems) || 0) < def.instantGems) {
        return res.status(400).json({ error: `Need ${def.instantGems} Gems to instant-open.` });
      }
      profile.gems = (Number(profile.gems) || 0) - def.instantGems;
    }

    const coinsEarned = randInt(def.coins[0], def.coins[1]);
    const gemsEarned = randInt(def.gems[0], def.gems[1]);
    profile.goldCoins = (Number(profile.goldCoins) || 0) + coinsEarned;
    profile.gems = (Number(profile.gems) || 0) + gemsEarned;

    const unlockedSet = new Set(profile.unlockedUnits || STARTER_UNLOCKED_IDS);
    const shards = { ...(profile.unitShards || {}) };
    const shardAwards = {};
    const newlyUnlocked = [];

    const lockedPool = ROSTER.filter((u) => !unlockedSet.has(u.id)).map((u) => u.id);
    const allPool = ROSTER.map((u) => u.id);

    for (let i = 0; i < def.shardRolls; i++) {
      const pool = lockedPool.length > 0 && Math.random() < 0.78 ? lockedPool : allPool;
      const pick = pool[randInt(0, pool.length - 1)];
      const amt = randInt(def.shardAmount[0], def.shardAmount[1]);
      shards[pick] = (Number(shards[pick]) || 0) + amt;
      shardAwards[pick] = (shardAwards[pick] || 0) + amt;
      if (!unlockedSet.has(pick) && shards[pick] >= getShardCost(pick)) {
        unlockedSet.add(pick);
        newlyUnlocked.push(pick);
      }
    }

    if (lockedPool.length > 0 && Math.random() < def.directUnlockChance) {
      const stillLocked = lockedPool.filter((id) => !unlockedSet.has(id));
      if (stillLocked.length > 0) {
        const bonusHero = stillLocked[randInt(0, stillLocked.length - 1)];
        unlockedSet.add(bonusHero);
        newlyUnlocked.push(bonusHero);
      }
    }

    chests.splice(idx, 1);
    profile.chests = chests;
    profile.unlockedUnits = Array.from(unlockedSet);
    profile.unitShards = shards;
    profile.updatedAtMs = nowMs();

    await ref.set(
      {
        goldCoins: profile.goldCoins,
        gems: profile.gems,
        chests: profile.chests,
        unlockedUnits: profile.unlockedUnits,
        unitShards: profile.unitShards,
        updatedAtMs: profile.updatedAtMs,
      },
      { merge: true }
    );

    return res.json({
      rewards: {
        chestType: def.type,
        chestName: def.name,
        coins: coinsEarned,
        gems: gemsEarned,
        shards: shardAwards,
        newlyUnlocked,
      },
      profile,
      serverTimeMs: nowMs(),
    });
  } catch (err) {
    console.error("chests/open error:", err);
    return res.status(500).json({ error: "Failed to open chest." });
  }
});

app.post("/api/collection/unlock", verifyAuth, async (req, res) => {
  try {
    const unitId = String(req.body?.unitId || "").trim();
    const useGems = Boolean(req.body?.useGems);
    if (!VALID_UNIT_IDS.has(unitId)) return res.status(400).json({ error: "Unknown hero or villain." });

    const { ref, profile } = await getOrCreateProfile(req.user.uid, req.user);
    const unlockedSet = new Set(profile.unlockedUnits || STARTER_UNLOCKED_IDS);
    if (unlockedSet.has(unitId)) return res.json({ ok: true, alreadyUnlocked: true, profile });

    const shards = { ...(profile.unitShards || {}) };
    if (useGems) {
      const gemCost = getGemCost(unitId);
      if ((Number(profile.gems) || 0) < gemCost) {
        return res.status(400).json({ error: `Need ${gemCost} Gems to unlock.` });
      }
      profile.gems = (Number(profile.gems) || 0) - gemCost;
    } else {
      const need = getShardCost(unitId);
      const have = Number(shards[unitId]) || 0;
      if (have < need) {
        return res.status(400).json({ error: `Need ${need} shards (${have}/${need}).` });
      }
      shards[unitId] = have - need;
    }

    unlockedSet.add(unitId);
    profile.unlockedUnits = Array.from(unlockedSet);
    profile.unitShards = shards;
    profile.updatedAtMs = nowMs();

    await ref.set(
      {
        gems: profile.gems,
        unlockedUnits: profile.unlockedUnits,
        unitShards: profile.unitShards,
        updatedAtMs: profile.updatedAtMs,
      },
      { merge: true }
    );
    return res.json({ ok: true, unlockedUnitId: unitId, profile, serverTimeMs: nowMs() });
  } catch (err) {
    console.error("collection/unlock error:", err);
    return res.status(500).json({ error: "Failed to unlock unit." });
  }
});

app.post("/api/match/pve-result", verifyAuth, async (req, res) => {
  try {
    const victory = Boolean(req.body?.victory);
    const finalRound = Math.max(1, Math.min(12, Math.round(Number(req.body?.finalRound) || 1)));
    const { ref, profile } = await getOrCreateProfile(req.user.uid, req.user, req.body?.platform);

    if (typeof req.body?.platform === "string") profile.platform = cleanPlatform(req.body.platform);
    if (Array.isArray(req.body?.boardSnapshot) && req.body.boardSnapshot.length > 0) {
      profile.lastBoardSnapshot = sanitizeBoardSnapshot(req.body.boardSnapshot);
    }
    if (typeof req.body?.favoriteHero === "string" && VALID_UNIT_IDS.has(req.body.favoriteHero)) {
      profile.favoriteHero = req.body.favoriteHero;
    }

    profile.totalMatches = (Number(profile.totalMatches) || 0) + 1;
    profile.bestRound = Math.max(Number(profile.bestRound) || 0, finalRound);
    if (victory) profile.pveWins = (Number(profile.pveWins) || 0) + 1;

    const coinsEarned = victory ? 110 : Math.max(20, finalRound * 8);
    const gemsEarned = victory ? 18 : finalRound >= 6 ? 6 : 2;
    profile.goldCoins = (Number(profile.goldCoins) || 0) + coinsEarned;
    profile.gems = (Number(profile.gems) || 0) + gemsEarned;

    const chests = normalizeChests(profile.chests);
    let droppedChest = null;
    if (chests.length < 4 && (victory || finalRound >= 3)) {
      const cType = victory ? "heroic" : finalRound >= 8 ? "ranked" : "supply";
      droppedChest = makeChest(cType, false);
      chests.push(droppedChest);
    }
    profile.chests = chests;
    profile.updatedAtMs = nowMs();

    await ref.set(profile, { merge: true });
    await syncLeaderboard(profile);

    return res.json({
      rewards: { coins: coinsEarned, gems: gemsEarned, chest: droppedChest },
      profile,
      serverTimeMs: nowMs(),
    });
  } catch (err) {
    console.error("pve-result error:", err);
    return res.status(500).json({ error: "Failed to record campaign result." });
  }
});

// ============================================================================
// LIVE RANKED PUBLIC MATCHMAKING (DESKTOP <-> MOBILE)
// ============================================================================

async function createRankedMatch(playerTicketA, playerTicketB, isGhost = false) {
  const matchId = `rm_${crypto.randomBytes(6).toString("hex")}`;
  const t = nowMs();
  const isCrossPlatform = playerTicketA.platform !== playerTicketB.platform;
  const match = {
    matchId,
    status: "prep",
    round: 1,
    isCrossPlatform,
    playerA: {
      uid: playerTicketA.uid,
      name: cleanName(playerTicketA.displayName),
      emblem: cleanEmblem(playerTicketA.emblem),
      platform: cleanPlatform(playerTicketA.platform),
      elo: Number(playerTicketA.elo) || 1000,
      rankTier: getRankTier(playerTicketA.elo),
      hp: 3,
      roundWins: 0,
      board: [],
      ready: false,
      isGhost: false,
      favoriteHero: playerTicketA.favoriteHero || "spider_man",
    },
    playerB: {
      uid: playerTicketB.uid,
      name: cleanName(playerTicketB.displayName),
      emblem: cleanEmblem(playerTicketB.emblem),
      platform: cleanPlatform(playerTicketB.platform),
      elo: Number(playerTicketB.elo) || 1000,
      rankTier: getRankTier(playerTicketB.elo),
      hp: 3,
      roundWins: 0,
      board: [],
      ready: Boolean(isGhost),
      isGhost: Boolean(isGhost),
      ghostSnapshot: isGhost ? (playerTicketB.boardSnapshot || []) : [],
      rivalSquads: isGhost && Array.isArray(playerTicketB.squads) ? playerTicketB.squads : null,
      favoriteHero: playerTicketB.favoriteHero || "captain_america",
    },
    winnerUid: "",
    eloDeltaA: 0,
    eloDeltaB: 0,
    createdAtMs: t,
    updatedAtMs: t,
  };
  await db.collection("matches").doc(matchId).set(match);
  return match;
}

app.post("/api/ranked/queue", verifyAuth, async (req, res) => {
  try {
    const uid = req.user.uid;
    const { ref, profile } = await getOrCreateProfile(uid, req.user, req.body?.platform);
    const platform = cleanPlatform(req.body?.platform || profile.platform);
    const boardSnapshot = sanitizeBoardSnapshot(req.body?.boardSnapshot || profile.lastBoardSnapshot);

    if (profile.platform !== platform || boardSnapshot.length > 0) {
      profile.platform = platform;
      if (boardSnapshot.length > 0) profile.lastBoardSnapshot = boardSnapshot;
      profile.updatedAtMs = nowMs();
      await ref.set({ platform, lastBoardSnapshot: profile.lastBoardSnapshot, updatedAtMs: profile.updatedAtMs }, { merge: true });
    }

    // Look for another live waiting player (prefer opposite platform: PC vs MOBILE!)
    const waitingSnap = await db.collection("rankedQueue").where("status", "==", "waiting").limit(20).get();
    let bestOpponent = null;
    for (const doc of waitingSnap.docs) {
      const ticket = doc.data();
      if (ticket.uid === uid) continue;
      if (nowMs() - Number(ticket.queuedAtMs || 0) > 60000) continue;
      if (!bestOpponent) {
        bestOpponent = ticket;
      } else {
        const oppCross = ticket.platform !== platform;
        const curCross = bestOpponent.platform !== platform;
        if (oppCross && !curCross) bestOpponent = ticket;
      }
    }

    const myTicket = {
      uid,
      displayName: profile.displayName,
      emblem: profile.emblem,
      platform,
      elo: Number(profile.elo) || 1000,
      rankTier: getRankTier(profile.elo),
      boardSnapshot: profile.lastBoardSnapshot || [],
      favoriteHero: profile.favoriteHero || "spider_man",
      status: "waiting",
      matchId: "",
      queuedAtMs: nowMs(),
    };

    if (bestOpponent) {
      const match = await createRankedMatch(bestOpponent, myTicket, false);
      await Promise.all([
        db.collection("rankedQueue").doc(bestOpponent.uid).set({ ...bestOpponent, status: "matched", matchId: match.matchId }),
        db.collection("rankedQueue").doc(uid).set({ ...myTicket, status: "matched", matchId: match.matchId }),
      ]);
      return res.json({ status: "matched", match });
    }

    await db.collection("rankedQueue").doc(uid).set(myTicket);
    return res.json({ status: "waiting", queuedAtMs: myTicket.queuedAtMs });
  } catch (err) {
    console.error("ranked/queue error:", err);
    return res.status(500).json({ error: "Failed to join ranked queue." });
  }
});

app.get("/api/ranked/queue/status", verifyAuth, async (req, res) => {
  try {
    const uid = req.user.uid;
    const tRef = db.collection("rankedQueue").doc(uid);
    const tSnap = await tRef.get();
    if (!tSnap.exists) return res.json({ status: "idle" });
    const ticket = tSnap.data();

    if (ticket.status === "matched" && ticket.matchId) {
      const mSnap = await db.collection("matches").doc(ticket.matchId).get();
      if (mSnap.exists) {
        await tRef.delete();
        return res.json({ status: "matched", match: mSnap.data() });
      }
    }

    const waitedMs = nowMs() - Number(ticket.queuedAtMs || nowMs());
    if (waitedMs >= 8500) {
      // Backfill with another real player's saved profile snapshot (prefer opposite platform!) or curated rival
      const lbSnap = await db.collection("leaderboard").orderBy("updatedAtMs", "desc").limit(15).get();
      let ghostCandidate = null;
      for (const doc of lbSnap.docs) {
        const entry = doc.data();
        if (entry.uid === uid) continue;
        if (!ghostCandidate || (entry.platform !== ticket.platform && ghostCandidate.platform === ticket.platform)) {
          const pSnap = await db.collection("profiles").doc(entry.uid).get();
          if (pSnap.exists && Array.isArray(pSnap.data().lastBoardSnapshot) && pSnap.data().lastBoardSnapshot.length > 0) {
            ghostCandidate = {
              uid: entry.uid,
              displayName: entry.displayName,
              emblem: entry.emblem,
              platform: entry.platform,
              elo: entry.elo,
              favoriteHero: entry.favoriteHero,
              boardSnapshot: pSnap.data().lastBoardSnapshot,
            };
          }
        }
      }

      if (!ghostCandidate) {
        const rivals = getRivalProfiles();
        const opposite = rivals.filter((r) => r.platform !== ticket.platform);
        const pool = opposite.length > 0 ? opposite : rivals;
        ghostCandidate = pool[randInt(0, pool.length - 1)];
      }

      const match = await createRankedMatch(ticket, ghostCandidate, true);
      await tRef.delete();
      return res.json({ status: "matched", match });
    }

    return res.json({ status: "waiting", waitedMs });
  } catch (err) {
    console.error("ranked/queue/status error:", err);
    return res.status(500).json({ error: "Failed to check matchmaking status." });
  }
});

app.delete("/api/ranked/queue", verifyAuth, async (req, res) => {
  try {
    await db.collection("rankedQueue").doc(req.user.uid).delete();
    return res.json({ ok: true });
  } catch (err) {
    return res.status(500).json({ error: "Failed to leave queue." });
  }
});

app.post("/api/ranked/match/:matchId/board", verifyAuth, async (req, res) => {
  try {
    const uid = req.user.uid;
    const matchRef = db.collection("matches").doc(req.params.matchId);
    const board = sanitizeBoardSnapshot(req.body?.board);
    const out = await db.runTransaction(async (tx) => {
      const snap = await tx.get(matchRef);
      if (!snap.exists) return { http: 404, body: { error: "Match not found." } };
      const match = snap.data();
      const isA = match.playerA.uid === uid;
      const isB = !isA && !match.playerB.isGhost && match.playerB.uid === uid;
      if (!isA && !isB) return { http: 403, body: { error: "Not a participant in this match." } };
      if (match.status === "finished") return { http: 409, body: { error: "Match already finished." } };

      const round = Number(match.round) || 1;
      if (isA) {
        match.playerA.board = board;
        match.playerA.ready = true;
      } else {
        match.playerB.board = board;
        match.playerB.ready = true;
      }

      if (match.playerB.isGhost) {
        if (Array.isArray(match.playerB.rivalSquads) && match.playerB.rivalSquads.length > 0) {
          match.playerB.board = match.playerB.rivalSquads[Math.min(match.playerB.rivalSquads.length - 1, round - 1)];
        } else {
          match.playerB.board = buildRoundSquadFromSnapshot(match.playerB.ghostSnapshot, round, match.playerB.favoriteHero);
        }
        match.playerB.ready = true;
      }

      if (match.playerA.ready && match.playerB.ready) {
        match.status = "combat";
      }
      match.updatedAtMs = nowMs();
      tx.set(matchRef, match);
      return { http: 200, body: { match } };
    });

    if (out.http === 200 && board.length > 0) {
      await db.collection("profiles").doc(uid).set({ lastBoardSnapshot: board, updatedAtMs: nowMs() }, { merge: true });
    }
    return res.status(out.http).json(out.body);
  } catch (err) {
    console.error("ranked/board error:", err);
    return res.status(500).json({ error: "Failed to submit ranked board." });
  }
});

app.get("/api/ranked/match/:matchId", verifyAuth, async (req, res) => {
  try {
    const uid = req.user.uid;
    const matchRef = db.collection("matches").doc(req.params.matchId);
    const snap = await matchRef.get();
    if (!snap.exists) return res.status(404).json({ error: "Match not found." });
    const match = snap.data();
    const isA = match.playerA.uid === uid;
    const isB = !isA && !match.playerB.isGhost && match.playerB.uid === uid;
    if (!isA && !isB) return res.status(403).json({ error: "Not a participant in this match." });

    if (match.status === "prep" && nowMs() - Number(match.updatedAtMs || nowMs()) > 18000) {
      if (!match.playerA.ready) {
        match.playerA.board = buildRoundSquadFromSnapshot(match.playerA.board, match.round, match.playerA.favoriteHero);
        match.playerA.ready = true;
      }
      if (!match.playerB.ready) {
        match.playerB.board = buildRoundSquadFromSnapshot(match.playerB.board, match.round, match.playerB.favoriteHero);
        match.playerB.ready = true;
      }
      match.status = "combat";
      match.updatedAtMs = nowMs();
      await matchRef.set(match);
    }

    return res.json({ match });
  } catch (err) {
    return res.status(500).json({ error: "Failed to load match." });
  }
});

app.post("/api/ranked/match/:matchId/round-result", verifyAuth, async (req, res) => {
  try {
    const uid = req.user.uid;
    const won = Boolean(req.body?.won);
    const reqRound = Math.round(Number(req.body?.round) || 0);
    const matchRef = db.collection("matches").doc(req.params.matchId);

    const txRes = await db.runTransaction(async (tx) => {
      const snap = await tx.get(matchRef);
      if (!snap.exists) return { http: 404, body: { error: "Match not found." } };
      const match = snap.data();
      const isA = match.playerA.uid === uid;
      const isB = !isA && !match.playerB.isGhost && match.playerB.uid === uid;
      if (!isA && !isB) return { http: 403, body: { error: "Not a participant." } };

      if (match.status === "finished") {
        return { http: 200, body: { match, finished: true, alreadyFinished: true } };
      }

      const curRound = Number(match.round) || 1;
      if (match.status !== "combat" || (reqRound > 0 && reqRound !== curRound)) {
        return { http: 200, body: { match, finished: false, ignored: true } };
      }

      const resolvedRounds = match.resolvedRounds && typeof match.resolvedRounds === "object" ? match.resolvedRounds : {};
      if (resolvedRounds[String(curRound)]) {
        return { http: 200, body: { match, finished: false, duplicate: true } };
      }
      resolvedRounds[String(curRound)] = { reporter: uid, won };
      match.resolvedRounds = resolvedRounds;

      if (isA) {
        if (won) {
          match.playerA.roundWins = (match.playerA.roundWins || 0) + 1;
          match.playerB.hp = Math.max(0, (match.playerB.hp || 3) - 1);
        } else {
          match.playerB.roundWins = (match.playerB.roundWins || 0) + 1;
          match.playerA.hp = Math.max(0, (match.playerA.hp || 3) - 1);
        }
      } else {
        if (won) {
          match.playerB.roundWins = (match.playerB.roundWins || 0) + 1;
          match.playerA.hp = Math.max(0, (match.playerA.hp || 3) - 1);
        } else {
          match.playerA.roundWins = (match.playerA.roundWins || 0) + 1;
          match.playerB.hp = Math.max(0, (match.playerB.hp || 3) - 1);
        }
      }

      const done =
        match.playerA.hp <= 0 ||
        match.playerB.hp <= 0 ||
        match.playerA.roundWins >= 3 ||
        match.playerB.roundWins >= 3 ||
        curRound >= 5;

      let finalizeInfo = null;
      if (done) {
        match.status = "finished";
        const aWon = (match.playerA.roundWins || 0) >= (match.playerB.roundWins || 0);
        match.winnerUid = aWon ? match.playerA.uid : match.playerB.uid;
        match.eloDeltaA = computeEloDelta(match.playerA.elo, match.playerB.elo, aWon ? 1 : 0);
        match.eloDeltaB = computeEloDelta(match.playerB.elo, match.playerA.elo, aWon ? 0 : 1);
        finalizeInfo = { aWon };
      } else {
        match.round = curRound + 1;
        match.status = "prep";
        match.playerA.ready = false;
        match.playerB.ready = Boolean(match.playerB.isGhost);
      }

      match.updatedAtMs = nowMs();
      tx.set(matchRef, match);
      return { http: 200, body: { match, finished: done }, finalizeInfo };
    });

    if (txRes.http !== 200) return res.status(txRes.http).json(txRes.body);
    const match = txRes.body.match;
    let rewards = null;
    let updatedProfile = null;

    if (txRes.body.alreadyFinished) {
      const { profile } = await getOrCreateProfile(uid, req.user);
      return res.json({ match, finished: true, profile });
    }

    if (txRes.finalizeInfo) {
      const aWon = txRes.finalizeInfo.aWon;
      const participants = [
        { p: match.playerA, delta: match.eloDeltaA, isWinner: aWon },
        ...(match.playerB.isGhost ? [] : [{ p: match.playerB, delta: match.eloDeltaB, isWinner: !aWon }]),
      ];
      for (const entry of participants) {
        const pRef = db.collection("profiles").doc(entry.p.uid);
        const pSnap = await pRef.get();
        if (!pSnap.exists) continue;
        const prof = pSnap.data();
        prof.elo = Math.max(100, (Number(prof.elo) || 1000) + entry.delta);
        prof.rankTier = getRankTier(prof.elo);
        prof.totalMatches = (Number(prof.totalMatches) || 0) + 1;
        if (entry.isWinner) {
          prof.wins = (Number(prof.wins) || 0) + 1;
          prof.winStreak = (Number(prof.winStreak) || 0) + 1;
        } else {
          prof.losses = (Number(prof.losses) || 0) + 1;
          prof.winStreak = 0;
        }
        const cAmt = entry.isWinner ? 130 : 50;
        const gAmt = entry.isWinner ? 20 : 6;
        prof.goldCoins = (Number(prof.goldCoins) || 0) + cAmt;
        prof.gems = (Number(prof.gems) || 0) + gAmt;
        const chests = normalizeChests(prof.chests);
        let chestDrop = null;
        if (chests.length < 4) {
          chestDrop = makeChest(entry.isWinner ? "ranked" : "supply", false);
          chests.push(chestDrop);
        }
        prof.chests = chests;
        prof.updatedAtMs = nowMs();
        await pRef.set(prof, { merge: true });
        await syncLeaderboard(prof);

        if (entry.p.uid === uid) {
          rewards = { coins: cAmt, gems: gAmt, eloDelta: entry.delta, chest: chestDrop, won: entry.isWinner };
          updatedProfile = prof;
        }
      }
    }

    return res.json({ match, finished: Boolean(txRes.body.finished), rewards, profile: updatedProfile });
  } catch (err) {
    console.error("ranked/round-result error:", err);
    return res.status(500).json({ error: "Failed to record round result." });
  }
});

// SPA fallback for /, /link, etc.
app.get("*", (_req, res) => {
  res.sendFile(path.join(PUBLIC_DIR, "index.html"));
});

const PORT = Number(process.env.PORT) || 8080;
const HOST = process.env.K_SERVICE ? "0.0.0.0" : "127.0.0.1";
app.listen(PORT, HOST, () => {
  console.log(`Marvel Autobattler backend listening on http://localhost:${PORT}`);
});

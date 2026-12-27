import { initializeApp } from "https://www.gstatic.com/firebasejs/11.0.2/firebase-app.js";
import {
  GoogleAuthProvider,
  getAuth,
  onAuthStateChanged,
  signInWithPopup,
  signOut,
} from "https://www.gstatic.com/firebasejs/11.0.2/firebase-auth.js";

const standaloneUrl = new URL(window.location.href);
if (standaloneUrl.hostname === "127.0.0.1") {
  standaloneUrl.hostname = "localhost";
  window.location.replace(standaloneUrl.toString());
}

const el = (id) => document.getElementById(id);
let auth = null;
let roster = [];
let currentProfile = null;
const linkCode = (new URLSearchParams(window.location.search).get("code") || "")
  .toUpperCase()
  .replace(/[^A-Z0-9]/g, "")
  .slice(0, 6);

function showBanner(msg, ok = false) {
  const b = el("banner");
  b.textContent = msg;
  b.classList.toggle("ok", ok);
  b.classList.remove("hidden");
}

function clearBanner() {
  el("banner").classList.add("hidden");
}

function handleClientError(error, operationType, path) {
  const u = auth?.currentUser;
  const errInfo = {
    error: error instanceof Error ? error.message : String(error),
    operationType,
    path,
    authInfo: {
      userId: u?.uid || null,
      email: u?.email || null,
      emailVerified: u?.emailVerified ?? null,
    },
  };
  console.error("Operation Error:", JSON.stringify(errInfo));
  showBanner(errInfo.error);
}

function showIframeFallback() {
  const a = el("iframe-fallback");
  a.href = standaloneUrl.toString();
  a.classList.remove("hidden");
}

async function apiFetch(path, opts = {}) {
  const headers = { "Content-Type": "application/json", ...(opts.headers || {}) };
  if (auth?.currentUser) {
    const token = await auth.currentUser.getIdToken();
    headers.Authorization = `Bearer ${token}`;
  }
  const resp = await fetch(path, { ...opts, headers });
  const data = await resp.json().catch(() => ({}));
  if (!resp.ok) throw new Error(data.error || `Request failed (${resp.status})`);
  return data;
}

function platformBadge(platform) {
  const p = String(platform || "desktop").toLowerCase();
  if (p === "mobile") return `<span class="pill pill-mobile">MOBILE</span>`;
  if (p === "web") return `<span class="pill pill-gold">WEB</span>`;
  return `<span class="pill pill-pc">PC</span>`;
}

async function loadLeaderboard() {
  try {
    const data = await apiFetch("/api/leaderboard");
    const tbody = el("lb-body");
    const entries = data.entries || [];
    if (entries.length === 0) {
      tbody.innerHTML = `<tr><td colspan="6" class="center muted">No ranked commanders yet.</td></tr>`;
      return;
    }
    tbody.innerHTML = entries
      .map(
        (e, i) => `
      <tr>
        <td><strong>#${i + 1}</strong></td>
        <td>${escapeHtml(e.displayName || "Commander")}</td>
        <td>${platformBadge(e.platform)}</td>
        <td><span class="pill pill-gold">${escapeHtml(e.rankTier || "Bronze")}</span></td>
        <td><strong>${Number(e.elo) || 1000}</strong></td>
        <td>${Number(e.wins) || 0} - ${Number(e.losses) || 0}</td>
      </tr>`
      )
      .join("");
  } catch (err) {
    handleClientError(err, "get", "/api/leaderboard");
  }
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
}

async function doGoogleSignIn() {
  clearBanner();
  try {
    if (window.self !== window.top) showIframeFallback();
    await signInWithPopup(auth, new GoogleAuthProvider());
  } catch (err) {
    const code = err?.code || "";
    if (
      code === "auth/popup-blocked" ||
      code === "auth/popup-closed-by-user" ||
      code === "auth/cancelled-popup-request" ||
      code === "auth/unauthorized-domain"
    ) {
      showIframeFallback();
    }
    handleClientError(err, "write", "auth");
  }
}

async function approveDeviceLink() {
  if (!linkCode) return;
  try {
    if (!auth.currentUser) {
      await doGoogleSignIn();
      if (!auth.currentUser) return;
    }
    el("link-status").textContent = "Linking your game device...";
    await apiFetch("/api/device/approve", {
      method: "POST",
      body: JSON.stringify({ code: linkCode }),
    });
    el("link-status").textContent = "Linked! Return to Marvel Autobattler — your profile is syncing now.";
    el("btn-approve-link").disabled = true;
    el("btn-approve-link").textContent = "Device Linked";
    showBanner("Game client linked successfully. You can switch back to the game.", true);
  } catch (err) {
    el("link-status").textContent = err.message;
    handleClientError(err, "write", "/api/device/approve");
  }
}

function renderProfile(profile) {
  currentProfile = profile;
  if (!profile) {
    el("profile-section").classList.add("hidden");
    el("chests-section").classList.add("hidden");
    el("collection-section").classList.add("hidden");
    return;
  }
  el("profile-section").classList.remove("hidden");
  el("chests-section").classList.remove("hidden");
  el("collection-section").classList.remove("hidden");

  el("profile-rank-badge").textContent = `${profile.rankTier} • ${profile.elo}`;
  el("stat-elo").textContent = String(profile.elo);
  el("stat-wl").textContent = `${profile.wins} - ${profile.losses}`;
  el("stat-round").textContent = String(profile.bestRound || 0);
  el("stat-coins").textContent = String(profile.goldCoins || 0);
  el("stat-gems").textContent = String(profile.gems || 0);
  el("stat-unlocked").textContent = `${(profile.unlockedUnits || []).length}/${roster.length || 30}`;

  renderChests(profile.chests || []);
  renderCollection(profile);
}

function renderChests(chests) {
  const grid = el("chests-grid");
  if (!chests.length) {
    grid.innerHTML = `<p class="muted">Play Campaign or Ranked PvP matches to earn reward chests.</p>`;
    return;
  }
  const now = Date.now();
  grid.innerHTML = chests
    .map((c) => {
      const remSec = c.unlockAtMs > now ? Math.ceil((c.unlockAtMs - now) / 1000) : 0;
      const isReady = c.ready || (c.unlockAtMs > 0 && now >= c.unlockAtMs);
      const statusText = isReady ? "READY TO OPEN!" : c.unlockAtMs > 0 ? `Unlocking: ${remSec}s left` : `Locked (${Math.round((c.durationMs || 60000) / 1000)}s)`;
      return `
      <div class="chest-card ${isReady ? "ready" : ""}">
        <h3>${escapeHtml(c.name || "Chest")}</h3>
        <p class="muted">${statusText}</p>
        ${
          isReady
            ? `<button class="btn btn-gold" data-open="${escapeHtml(c.id)}" data-instant="0">Open Free</button>`
            : c.unlockAtMs > 0
              ? `<button class="btn btn-outline" data-open="${escapeHtml(c.id)}" data-instant="1">Instant (${c.instantGems} Gems)</button>`
              : `<button class="btn btn-red" data-start="${escapeHtml(c.id)}">Start Timer</button>`
        }
      </div>`;
    })
    .join("");

  grid.querySelectorAll("[data-start]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      try {
        const res = await apiFetch("/api/chests/start", {
          method: "POST",
          body: JSON.stringify({ chestId: btn.dataset.start }),
        });
        renderProfile(res.profile);
      } catch (err) {
        showBanner(err.message);
      }
    });
  });

  grid.querySelectorAll("[data-open]").forEach((btn) => {
    btn.addEventListener("click", async () => {
      try {
        const res = await apiFetch("/api/chests/open", {
          method: "POST",
          body: JSON.stringify({ chestId: btn.dataset.open, instant: btn.dataset.instant === "1" }),
        });
        renderProfile(res.profile);
        showRewards(res.rewards);
      } catch (err) {
        showBanner(err.message);
      }
    });
  });
}

function showRewards(r) {
  if (!r) return;
  el("reward-title").textContent = `${r.chestName} Opened!`;
  const lines = [`+${r.coins} Coins`, `+${r.gems} Gems`];
  for (const [id, amt] of Object.entries(r.shards || {})) {
    const hero = roster.find((u) => u.id === id);
    lines.push(`+${amt} ${hero ? hero.name : id} Shards`);
  }
  for (const id of r.newlyUnlocked || []) {
    const hero = roster.find((u) => u.id === id);
    lines.push(`UNLOCKED: ${hero ? hero.name : id}!`);
  }
  el("reward-body").innerHTML = lines.map((l) => `<div class="pill pill-gold">${escapeHtml(l)}</div>`).join("");
  el("reward-modal").classList.remove("hidden");
}

function renderCollection(profile) {
  const unlocked = new Set(profile.unlockedUnits || []);
  const shards = profile.unitShards || {};
  el("collection-grid").innerHTML = roster
    .map((u) => {
      const isOwned = unlocked.has(u.id);
      const have = Number(shards[u.id]) || 0;
      const need = u.shardCost || 40;
      const pct = Math.min(100, Math.round((have / need) * 100));
      return `
      <div class="hero-chip ${isOwned ? "" : "locked"}">
        <div class="hero-chip-top">
          <strong>${escapeHtml(u.name)}</strong>
          <span class="pill ${isOwned ? "pill-cyan" : "pill-gold"}">${u.cost}g</span>
        </div>
        <span class="muted">${escapeHtml((u.traits || []).join(" • "))} • RNG ${u.range}</span>
        ${
          isOwned
            ? `<span class="pill pill-gold">Unlocked</span>`
            : `<div class="progress-bar"><div class="progress-fill" style="width:${pct}%"></div></div>
               <span class="muted">${have}/${need} Shards</span>`
        }
      </div>`;
    })
    .join("");
}

async function boot() {
  if (linkCode.length === 6) {
    el("link-card").classList.remove("hidden");
    el("link-code-display").textContent = linkCode;
    if (window.self !== window.top) showIframeFallback();
  }

  try {
    const [cfg, rosterRes] = await Promise.all([apiFetch("/api/config"), apiFetch("/api/roster")]);
    roster = rosterRes.roster || [];
    const app = initializeApp(cfg);
    auth = getAuth(app);

    onAuthStateChanged(auth, async (user) => {
      if (user) {
        el("btn-signin").classList.add("hidden");
        el("user-pill").classList.remove("hidden");
        el("user-name").textContent = user.displayName || user.email || "Commander";
        try {
          const profRes = await apiFetch("/api/profile?platform=web");
          renderProfile(profRes.profile);
          if (linkCode.length === 6) {
            el("btn-approve-link").textContent = `Link Device (${linkCode})`;
          }
        } catch (err) {
          handleClientError(err, "get", "/api/profile");
        }
      } else {
        el("btn-signin").classList.remove("hidden");
        el("user-pill").classList.add("hidden");
        renderProfile(null);
      }
      loadLeaderboard();
    });
  } catch (err) {
    handleClientError(err, "get", "/api/config");
  }

  el("btn-signin").addEventListener("click", doGoogleSignIn);
  el("btn-signout").addEventListener("click", () => auth && signOut(auth));
  el("btn-approve-link").addEventListener("click", approveDeviceLink);
  el("btn-refresh-lb").addEventListener("click", loadLeaderboard);
  el("btn-close-reward").addEventListener("click", () => el("reward-modal").classList.add("hidden"));
}

boot();

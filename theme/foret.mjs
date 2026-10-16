// Fond d'écran « forêt dans la brume » par saison et moment de la journée (inspiré des fonds Solus).
// Usage : node foret.mjs <hiver|printemps|ete|automne> [aube|jour|soir|nuit] [largeur] [hauteur] > fond.svg
// Déterministe (graine fixe par saison) : la même forêt à tous les moments, seule la lumière change.

const saison = process.argv[2] ?? "hiver";
const moment = process.argv[3] ?? "jour";
const W = Number(process.argv[4] ?? 3840);
const H = Number(process.argv[5] ?? 2160);
const k = W / 3840; // échelle

// ---------- Palettes par saison ----------
const SAISONS = {
  hiver: {
    ciel: ["#2b3a4f", "#5d7189", "#a9b8c8", "#dfe6ee"],
    brume: "#c9d4df", proche: "#16202b", feuillus: 0, sol: "#e8eef4", solOmbre: "#b8c6d4",
    soleil: { x: 0.62, y: 0.28, r: 260, c: "#f4f1ea", o: 0.35 },
    neigeArbres: true, particules: "neige",
  },
  printemps: {
    ciel: ["#3c5662", "#7c9aa0", "#c7d6cf", "#eef0e4"],
    brume: "#d3e0d6", proche: "#17251f", feuillus: 0.35, feuilles: ["#f2b6c6", "#e891ab", "#f7d3dc", "#9cc58a", "#b9d99c"],
    sol: "#4e6e47", solOmbre: "#2f4a31",
    soleil: { x: 0.3, y: 0.3, r: 300, c: "#fff6e0", o: 0.45 },
    particules: "petales",
  },
  ete: {
    ciel: ["#2e4a3a", "#6f8f5e", "#d9c98f", "#f6deb0"],
    brume: "#e8d9a8", proche: "#0f1c12", feuillus: 0.25, feuilles: ["#4f7a3a", "#3d6630", "#6a9446", "#86a95a"],
    sol: "#2f4a24", solOmbre: "#1b2e17",
    soleil: { x: 0.72, y: 0.36, r: 340, c: "#ffe7a8", o: 0.6 }, rayons: true,
    particules: "lucioles",
  },
  automne: {
    ciel: ["#3a2a2a", "#7a4f3e", "#d29a6a", "#f1cfa3"],
    brume: "#e2b98f", proche: "#1d1210", feuillus: 0.55, feuilles: ["#d9622b", "#c2412d", "#e8a33d", "#b5532a", "#f0c05a"],
    sol: "#6b3a22", solOmbre: "#3d2014",
    soleil: { x: 0.4, y: 0.34, r: 320, c: "#ffd9a0", o: 0.5 }, rayons: true,
    particules: "feuilles",
  },
};
const P0 = SAISONS[saison];
if (!P0) throw new Error(`saison inconnue : ${saison}`);

// ---------- Outils ----------
let graine = 1337 + saison.length * 101;
const alea = () => {
  graine |= 0; graine = (graine + 0x6d2b79f5) | 0;
  let t = Math.imul(graine ^ (graine >>> 15), 1 | graine);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const entre = (a, b) => a + (b - a) * alea();
const hex = (c) => [1, 3, 5].map((i) => parseInt(c.slice(i, i + 2), 16));
const melange = (a, b, t) => {
  const [x, y] = [hex(a), hex(b)];
  return "#" + x.map((v, i) => Math.round(v + (y[i] - v) * t).toString(16).padStart(2, "0")).join("");
};
const f = (n) => n.toFixed(1);

// ---------- Moments de la journée : même scène, autre lumière ----------
function eclairage(P, m) {
  if (m === "jour") return P;
  const [c0, c1, c2, c3] = P.ciel;
  const teinte = (couleurs, cible, t) => couleurs && couleurs.map((x) => melange(x, cible, t));
  const neigeux = !!P.neigeArbres;
  if (m === "aube") return { ...P,
    ciel: [melange(c0, "#2a3350", 0.5), melange(c1, "#7d6f9a", 0.45), melange(c2, "#f2b8a0", 0.5), melange(c3, "#ffe2c4", 0.5)],
    soleil: { x: 0.32, y: 0.46, r: 300, c: "#ffd2a8", o: 0.65 }, rayons: true, disque: "#fff0dc",
    brume: melange(P.brume, "#f3d9cf", 0.35), proche: melange(P.proche, "#1a1424", 0.2),
    sol: melange(P.sol, neigeux ? "#f4dcd6" : "#2a2230", neigeux ? 0.25 : 0.15),
  };
  if (m === "soir") return { ...P,
    ciel: [melange(c0, "#2a1d3d", 0.6), melange(c1, "#8a4a6a", 0.55), melange(c2, "#f08a5d", 0.55), melange(c3, "#ffc27a", 0.55)],
    soleil: { x: 0.8, y: 0.5, r: 340, c: "#ffb070", o: 0.8 }, rayons: true, disque: "#ffd9a8",
    brume: melange(P.brume, "#e9a882", 0.45), proche: melange(P.proche, "#1a0f14", 0.35),
    sol: melange(P.sol, neigeux ? "#e8b8a8" : "#3a2028", neigeux ? 0.35 : 0.3),
    feuilles: teinte(P.feuilles, "#ff9a5a", 0.15),
  };
  if (m === "nuit") return { ...P,
    ciel: ["#070b16", "#101a2e", "#1d2a44", melange(c3, "#33415e", 0.8)],
    soleil: { x: 0.7, y: 0.2, r: 220, c: "#e8eefc", o: 0.35 }, rayons: false, lune: true, etoiles: true,
    brume: melange(P.brume, "#2a3650", 0.8), proche: melange(P.proche, "#04060a", 0.6),
    sol: melange(P.sol, neigeux ? "#2e3a52" : "#0a0f14", neigeux ? 0.7 : 0.7),
    solOmbre: melange(P.solOmbre, "#05080d", 0.7),
    feuilles: teinte(P.feuilles, "#101622", 0.75), nuit: true,
  };
  throw new Error(`moment inconnu : ${m}`);
}
const P = eclairage(P0, moment);

// Second générateur (étoiles) : ne perturbe pas le tirage des arbres
let graine2 = 4242;
const alea2 = () => { graine2 = (graine2 * 1103515245 + 12345) % 2147483648; return graine2 / 2147483648; };

// ---------- Arbres ----------
function sapin(x, base, h, couleur, neige) {
  const etages = Math.round(entre(7, 10));
  const l = h * entre(0.32, 0.4);
  const haut = base - h;
  const gauche = [], droite = [], calottes = [];
  for (let i = 1; i <= etages; i++) {
    const t = i / etages;
    const y = haut + h * 0.94 * t;
    const w = (l / 2) * (0.25 + 0.75 * t) * entre(0.85, 1.15);
    const rentre = w * entre(0.45, 0.6);
    const ym = y - h * 0.035;
    gauche.push(`${f(x - w)},${f(y)} ${f(x - rentre)},${f(ym)}`);
    droite.unshift(`${f(x + rentre)},${f(ym)} ${f(x + w * entre(0.9, 1.1))},${f(y)}`);
    if (neige && alea() < 0.75) {
      const e = h * entre(0.006, 0.016);
      calottes.push(`<path d="M${f(x - w)},${f(y)} Q${f(x - w * 0.5)},${f(y - h * 0.05)} ${f(x)},${f(ym - h * 0.03)} Q${f(x + w * 0.5)},${f(y - h * 0.05)} ${f(x + w)},${f(y)} Q${f(x + w * 0.5)},${f(y - h * 0.05 + e * 2)} ${f(x)},${f(ym - h * 0.03 + e * 3)} Q${f(x - w * 0.5)},${f(y - h * 0.05 + e * 2)} ${f(x - w)},${f(y)}Z"/>`);
    }
  }
  const tronc = `<rect x="${f(x - h * 0.012)}" y="${f(base - h * 0.08)}" width="${f(h * 0.024)}" height="${f(h * 0.09)}"/>`;
  let s = `<g fill="${couleur}">${tronc}<polygon points="${f(x)},${f(haut)} ${gauche.join(" ")} ${droite.join(" ")}"/></g>`;
  if (neige) s += `<g fill="${neige}">${calottes.join("")}</g>`;
  return s;
}

function feuillu(x, base, h, couleur, teintes, profondeur) {
  const r = h * 0.26;
  let s = `<path d="M${f(x)},${f(base)} L${f(x)},${f(base - h * 0.55)}" stroke="${couleur}" stroke-width="${f(h * 0.03)}"/>`;
  const n = Math.round(entre(22, 32));
  const touffes = [];
  for (let i = 0; i < n; i++) {
    const a = entre(0, Math.PI * 2), d = Math.sqrt(alea()) * r;
    touffes.push([x + Math.cos(a) * d * 1.25, base - h * 0.64 + Math.sin(a) * d * 0.85, r * entre(0.22, 0.42)]);
  }
  touffes.sort((u, v) => u[1] - v[1]);
  for (const [cx, cy, rr] of touffes) {
    const ombre = Math.max(0, (cy - (base - h * 0.64)) / r) * 0.35;
    const c = melange(melange(teintes[Math.floor(alea() * teintes.length)], couleur, profondeur), couleur, ombre);
    s += `<circle cx="${f(cx)}" cy="${f(cy)}" r="${f(rr)}" fill="${c}"/>`;
  }
  return s;
}

// ---------- Composition ----------
const out = [];
const [c0, c1, c2, c3] = P.ciel;
out.push(`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
<defs>
  <linearGradient id="ciel" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="${c0}"/><stop offset=".3" stop-color="${c1}"/><stop offset=".55" stop-color="${c2}"/><stop offset=".75" stop-color="${c3}"/>
  </linearGradient>
  <radialGradient id="soleil"><stop offset="0" stop-color="${P.soleil.c}" stop-opacity="${P.soleil.o}"/><stop offset=".25" stop-color="${P.soleil.c}" stop-opacity="${P.soleil.o * 0.5}"/><stop offset="1" stop-color="${P.soleil.c}" stop-opacity="0"/></radialGradient>
  <linearGradient id="brume" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${P.brume}" stop-opacity="0"/><stop offset=".6" stop-color="${P.brume}" stop-opacity=".55"/><stop offset="1" stop-color="${P.brume}" stop-opacity=".8"/></linearGradient>
  <linearGradient id="rayon" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${P.soleil.c}" stop-opacity=".22"/><stop offset="1" stop-color="${P.soleil.c}" stop-opacity="0"/></linearGradient>
  <filter id="flou1"><feGaussianBlur stdDeviation="${f(6 * k)}"/></filter>
  <filter id="flou2"><feGaussianBlur stdDeviation="${f(2.5 * k)}"/></filter>
  <filter id="flouP"><feGaussianBlur stdDeviation="${f(14 * k)}"/></filter>
  <filter id="lueur" x="-200%" y="-200%" width="500%" height="500%"><feGaussianBlur stdDeviation="${f(5 * k)}"/></filter>
  <filter id="grain"><feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="2" stitchTiles="stitch"/><feColorMatrix values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 .045 0"/></filter>
</defs>
<rect width="${W}" height="${H}" fill="url(#ciel)"/>
<circle cx="${f(W * P.soleil.x)}" cy="${f(H * P.soleil.y)}" r="${f(P.soleil.r * 4 * k)}" fill="url(#soleil)"/>`);

if (P.etoiles) {
  out.push(`<g fill="#f2f5ff">`);
  for (let i = 0; i < 420; i++) {
    const p = alea2();
    out.push(`<circle cx="${f(alea2() * W)}" cy="${f(Math.pow(alea2(), 1.6) * H * 0.6)}" r="${f((0.6 + p * p * 2.6) * k)}" opacity="${f(0.25 + 0.7 * alea2())}"/>`);
  }
  out.push(`</g>`);
}
if (P.disque) {
  const r = 46 * k;
  out.push(`<circle cx="${f(W * P.soleil.x)}" cy="${f(H * P.soleil.y)}" r="${f(r * 1.6)}" fill="${P.disque}" opacity=".35" filter="url(#flouP)"/><circle cx="${f(W * P.soleil.x)}" cy="${f(H * P.soleil.y)}" r="${f(r)}" fill="${P.disque}"/>`);
}
if (P.lune) {
  const lx = W * P.soleil.x, ly = H * P.soleil.y, r = 64 * k;
  out.push(`<circle cx="${f(lx)}" cy="${f(ly)}" r="${f(r)}" fill="#eef2fb"/><circle cx="${f(lx + r * 0.35)}" cy="${f(ly - r * 0.2)}" r="${f(r * 0.92)}" fill="#c9d3ea" opacity=".25"/>`);
}
{
  // Rayons de soleil (le hasard est consommé dans tous les cas pour garder la même forêt)
  const sx = W * P.soleil.x, sy = H * P.soleil.y, rayons = [];
  for (let i = 0; i < 9; i++) {
    const a = entre(-0.6, 0.6) + Math.PI / 2, da = entre(0.03, 0.07), L = H * 1.3;
    rayons.push(`<polygon fill="url(#rayon)" points="${f(sx)},${f(sy)} ${f(sx + Math.cos(a - da) * L)},${f(sy + Math.sin(a - da) * L)} ${f(sx + Math.cos(a + da) * L)},${f(sy + Math.sin(a + da) * L)}"/>`);
  }
  if (P.rayons) out.push(`<g filter="url(#flouP)">`, ...rayons, `</g>`);
}

// Couches de la plus lointaine à la plus proche
const COUCHES = 7;
for (let c = 0; c < COUCHES; c++) {
  const t = c / (COUCHES - 1); // 0 = loin, 1 = près
  const couleur = melange(P.brume, P.proche, 0.1 + 0.9 * Math.pow(t, 2.2));
  const base = H * (0.62 + 0.05 * c);
  const hMoy = H * (0.14 + 0.5 * Math.pow(t, 2));
  const pas = W * (0.011 + 0.045 * t);
  const neige = P.neigeArbres ? melange(P.sol, couleur, 0.15 + 0.35 * (1 - t)) : null;
  const filtre = c < 3 ? ' filter="url(#flou1)"' : c < 5 ? ' filter="url(#flou2)"' : "";
  out.push(`<g${filtre}>`);
  // sol de la couche
  const sol = P.neigeArbres ? melange(P.sol, P.brume, 0.5 * (1 - t)) : melange(P.sol, couleur, 0.5 + 0.3 * (1 - t));
  const solPath = `<path fill="${sol}" d="M0,${f(base)} ${Array.from({ length: 9 }, (_, i) => `Q${f(W * (i + 0.5) / 8)},${f(base - entre(-20, 50) * k)} ${f(W * (i + 1) / 8)},${f(base + entre(-15, 15) * k)}`).join(" ")} L${W},${H} L0,${H}Z"/>`;
  for (let x = -pas; x < W + pas; x += pas * entre(0.55, 1.35)) {
    const centre = Math.abs(x / W - 0.5);
    if (c >= COUCHES - 2 && centre < 0.3 && alea() < 0.85 - centre) continue; // trouée au centre
    if (c === COUCHES - 1 && centre < 0.38) continue;
    const h = hMoy * entre(0.65, 1.3) * (c >= COUCHES - 2 ? 0.8 + centre : 1);
    const b = base + entre(20, 60) * k;
    if (alea() < (P.feuillus ?? 0) * (0.3 + t)) out.push(feuillu(x, b, h * 0.75, couleur, P.feuilles, 0.25 + 0.6 * (1 - t)));
    else out.push(sapin(x, b, h, couleur, neige));
  }
  out.push(solPath, `</g>`);
  // voile de brume entre les couches
  if (c < COUCHES - 1) out.push(`<rect y="${f(base - hMoy)}" width="${W}" height="${f(hMoy * 1.4)}" fill="url(#brume)" opacity="${f(0.85 - 0.5 * t)}"/>`);
}

// Premier plan : sol
out.push(`<path fill="${P.sol}" d="M0,${f(H * 0.93)} Q${f(W * 0.25)},${f(H * 0.9)} ${f(W * 0.5)},${f(H * 0.94)} T${W},${f(H * 0.92)} L${W},${H} L0,${H}Z"/>`);
out.push(`<path fill="${P.solOmbre}" opacity=".5" d="M0,${f(H * 0.97)} Q${f(W * 0.3)},${f(H * 0.95)} ${f(W * 0.6)},${f(H * 0.975)} T${W},${f(H * 0.965)} L${W},${H} L0,${H}Z"/>`);

// Particules
const N = { neige: 900, petales: 260, lucioles: 140, feuilles: 180 }[P.particules];
out.push(`<g>`);
for (let i = 0; i < N; i++) {
  const x = entre(0, W), y = entre(0, H), p = alea();
  if (P.particules === "neige") {
    const r = (0.8 + p * p * 5) * k;
    out.push(`<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="#ffffff" opacity="${f((0.35 + 0.5 * p) * (P.nuit ? 0.55 : 1))}"${r > 3.5 * k ? ' filter="url(#flou2)"' : ""}/>`);
  } else if (P.particules === "lucioles") {
    const yy = H * entre(0.55, 0.95);
    out.push(`<circle cx="${f(x)}" cy="${f(yy)}" r="${f((3 + p * 5) * k)}" fill="#ffe9a0" opacity="${f(0.5 + 0.4 * p)}" filter="url(#lueur)"/><circle cx="${f(x)}" cy="${f(yy)}" r="${f(1.5 * k)}" fill="#fffbe6"/>`);
  } else {
    const teinte = P.feuilles[Math.floor(alea() * (P.particules === "petales" ? 3 : P.feuilles.length))];
    const r = (4 + p * 10) * k;
    out.push(`<ellipse cx="${f(x)}" cy="${f(y)}" rx="${f(r)}" ry="${f(r * 0.45)}" transform="rotate(${f(entre(0, 180))} ${f(x)} ${f(y)})" fill="${teinte}" opacity="${f(0.55 + 0.4 * p)}"${p > 0.8 ? ' filter="url(#flou2)"' : ""}/>`);
  }
}
out.push(`</g>`);

// Vignettage léger + grain
out.push(`<radialGradient id="vignette" cx=".5" cy=".45" r=".75"><stop offset=".6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="${P.nuit ? ".5" : ".35"}"/></radialGradient>
<rect width="${W}" height="${H}" fill="url(#vignette)"/>
<rect width="${W}" height="${H}" filter="url(#grain)"/>
</svg>`);
process.stdout.write(out.join("\n"));

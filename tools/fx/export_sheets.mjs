#!/usr/bin/env node
// Bakes pixelfx effects (https://github.com/patch-gg/pixelfx, MIT) into sprite sheets for the game.
// tools/fx/import_pixelfx.py runs this; run it by hand only with a pixelfx checkout:
//
//   node tools/fx/export_sheets.mjs --pixelfx DIR --sets tools/fx/sets --out assets/fx [--only a,b] [--commit SHA]
//
// Every entry of tools/fx/sets/*.json becomes, under --out:
//   <name>.png        the effect's colour buffer (normal blend), frames in a grid, cropped to what the effect touches
//   <name>_light.png  its light buffer (draw it with additive blend), only when the effect gives off light
//   <name>.json       frames, columns, frame size, fps, loop, the pivot (the effect's origin in a frame) and,
//                     for effects with a body, pixelfx's act timing (wind-up, hits with their freeze, shake, push)
//
// An entry: { "id": "fire/brazier", "palette": [...dark to bright], "opts": {...}, "fps": 24, "seed": 1,
//             "until": 1.6 (seconds kept of a one-shot), "scale": 2.5 (how big the game draws it),
//             "smooth": false (true: the game filters it smoothly instead of as crisp pixels) }

import { readdirSync, readFileSync, writeFileSync, mkdirSync, existsSync } from "node:fs";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";

const args = process.argv.slice(2), flags = {};
for (let i = 0; i < args.length; i++) if (args[i].startsWith("--")) flags[args[i].slice(2)] = args[++i];
if (!flags.pixelfx) {
  console.error("usage: node tools/fx/export_sheets.mjs --pixelfx DIR [--sets DIR] [--out DIR] [--only a,b] [--commit SHA]");
  process.exit(1);
}
const PFX = resolve(flags.pixelfx), SETS = resolve(flags.sets ?? "tools/fx/sets"), OUT = resolve(flags.out ?? "assets/fx");
const only = flags.only ? new Set(flags.only.split(",")) : null;
const lib = await import(pathToFileURL(join(PFX, "tools/lib/fxlib.mjs")).href);
const { encodePNG } = await import(pathToFileURL(join(PFX, "tools/lib/png.mjs")).href);
const core = await import(pathToFileURL(join(PFX, "src/core/index.js")).href);

const MAX_SIDE = 8192;

function entries() {
  const out = [];
  for (const f of readdirSync(SETS).sort()) {
    if (!f.endsWith(".json")) continue;
    const set = JSON.parse(readFileSync(join(SETS, f), "utf8"));
    for (const [name, e] of Object.entries(set)) {
      if (name.startsWith("_")) continue;
      out.push({ name, set: f.replace(/\.json$/, ""), ...e });
    }
  }
  return out;
}

/** Frames of one entry, cropped to the box every kept frame fits in. */
function bake(fx, e) {
  const fps = e.fps ?? Math.min(fx.meta.fps ?? 30, 24);
  const options = { ...(e.opts ?? {}) };
  if (e.palette) options.palette = e.palette;
  const r = lib.renderFrames(fx, { fps, seed: e.seed, bg: "none", actor: false, options });
  const { w, h } = r;
  let frames = r.frames;
  if (e.until !== undefined && !fx.meta.loop) frames = frames.filter((f) => f.t <= e.until + 1e-6);
  const touched = (f, i) => (f.raw[i] >>> 24) > 0 || (f.light[i] & 0xffffff) !== 0;
  if (!fx.meta.loop) {
    // a one-shot ends on its last frame that shows anything
    while (frames.length > 1 && !frames[frames.length - 1].raw.some((_, i) => touched(frames[frames.length - 1], i))) frames.pop();
  }
  let x0 = w, y0 = h, x1 = -1, y1 = -1;
  for (const f of frames)
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++)
        if (touched(f, y * w + x)) {
          if (x < x0) x0 = x;
          if (x > x1) x1 = x;
          if (y < y0) y0 = y;
          if (y > y1) y1 = y;
        }
  if (x1 < 0) throw new Error(`${e.name}: draws nothing`);
  x0 = Math.max(0, x0 - 1); y0 = Math.max(0, y0 - 1); x1 = Math.min(w - 1, x1 + 1); y1 = Math.min(h - 1, y1 + 1);
  const cw = x1 - x0 + 1, ch = y1 - y0 + 1;
  let hasLight = false;
  const out = frames.map((f) => {
    const col = new Uint8ClampedArray(cw * ch * 4), lit = new Uint8ClampedArray(cw * ch * 4);
    for (let y = 0; y < ch; y++)
      for (let x = 0; x < cw; x++) {
        const s = (y + y0) * w + (x + x0), d = (y * cw + x) * 4, c = f.raw[s], l = f.light[s];
        col[d] = c & 255; col[d + 1] = (c >>> 8) & 255; col[d + 2] = (c >>> 16) & 255; col[d + 3] = c >>> 24;
        if (l & 0xffffff) {
          hasLight = true;
          lit[d] = l & 255; lit[d + 1] = (l >>> 8) & 255; lit[d + 2] = (l >>> 16) & 255; lit[d + 3] = 255;
        }
      }
    return { col, lit };
  });
  const [ox, oy] = fx.meta.origin;
  return { fps, frames: out, w: cw, h: ch, pivot: [ox - x0, oy - y0], hasLight };
}

function sheet(b, key) {
  const n = b.frames.length;
  let cols = Math.min(n, Math.max(1, Math.ceil(Math.sqrt((n * b.h) / b.w))));
  while (cols * b.w > MAX_SIDE) cols--;
  const rows = Math.ceil(n / cols);
  if (rows * b.h > MAX_SIDE) throw new Error(`sheet ${cols * b.w}x${rows * b.h} is too big: lower fps or until`);
  const W = cols * b.w, H = rows * b.h, img = new Uint8ClampedArray(W * H * 4);
  b.frames.forEach((f, i) => {
    const X = (i % cols) * b.w, Y = Math.floor(i / cols) * b.h, src = f[key];
    for (let y = 0; y < b.h; y++) img.set(src.subarray(y * b.w * 4, (y + 1) * b.w * 4), ((Y + y) * W + X) * 4);
  });
  return { png: encodePNG(W, H, img), cols, W, H };
}

mkdirSync(OUT, { recursive: true });
let failed = 0, pixels = 0;
for (const e of entries()) {
  if (only && !only.has(e.name)) continue;
  try {
    const fx = await lib.loadEffect(e.id, join(PFX, "src/fx"));
    const b = bake(fx, e);
    const c = sheet(b, "col");
    writeFileSync(join(OUT, `${e.name}.png`), c.png);
    const lightFile = join(OUT, `${e.name}_light.png`);
    if (b.hasLight) writeFileSync(lightFile, sheet(b, "lit").png);
    const timing = fx.mod.act ? core.actTiming(fx.mod) : null;
    if (timing) delete timing.poses; // the stock dummy's poses mean nothing to the game's figures
    const meta = {
      name: e.name, set: e.set, id: e.id, fps: b.fps, loop: !!fx.meta.loop, frames: b.frames.length, columns: c.cols,
      size: [b.w, b.h], pivot: b.pivot, light: b.hasLight, smooth: !!e.smooth, scale: e.scale ?? 2,
      duration: +(b.frames.length / b.fps).toFixed(3), act: timing,
      source: `pixelfx ${flags.commit ?? "local"} ${e.id}, MIT, Copyright (c) 2026 Patch and Hugo Duprez`,
    };
    writeFileSync(join(OUT, `${e.name}.json`), JSON.stringify(meta, null, 1) + "\n");
    pixels += c.W * c.H * (b.hasLight ? 2 : 1);
    console.log(`${e.name.padEnd(22)} ${e.id.padEnd(28)} ${String(b.frames.length).padStart(3)} frames ${b.w}x${b.h}  sheet ${c.W}x${c.H}${b.hasLight ? " +light" : ""}`);
  } catch (err) {
    failed++;
    console.error(`${e.name}  FAILED: ${err.stack ?? err}`);
  }
}
console.log(`sheet pixels: ${(pixels / 1e6).toFixed(1)} M (about ${((pixels * 4) / 1048576).toFixed(0)} MB of video memory if all are loaded)`);
process.exit(failed ? 1 : 0);

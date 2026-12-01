#!/usr/bin/env node
// WCAG 2.x contrast check for every PaletteSpec in ios/OurDays/DesignSystem/Theme.swift.
// Text and button tokens must reach AA for normal text (4.5:1). Decorative accents are not checked.
// Usage: node scripts/check-contrast.mjs
import { readFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const source = readFileSync(join(root, "ios", "OurDays", "DesignSystem", "Theme.swift"), "utf8");

const luminance = (hex) => {
  const [r, g, b] = [0, 2, 4].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
    .map((v) => (v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};
const ratio = (a, b) => {
  const [x, y] = [luminance(a), luminance(b)];
  return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
};

// Collect palettes: explicit `PaletteSpec(` blocks and `light(.id, ...)` helper calls.
const palettes = [];
const field = (block, name) => block.match(new RegExp(`${name}:\\s*0x([0-9A-Fa-f]{6})`))?.[1];

const helperStart = source.indexOf("private static func light(");
for (const m of source.matchAll(/(\w+):\s*PaletteSpec\(([^)]*)\)/g)) {
  if (helperStart >= 0 && m.index > helperStart) continue; // the helper template, handled below
  const before = source.slice(0, m.index);
  const theme = [...before.matchAll(/static let (\w+) = AppTheme\(/g)].pop()?.[1] ?? "?";
  palettes.push({ name: `${theme}.${m[1]}`, block: m[2] });
}
const helper = source.match(/private static func light\([\s\S]*?PaletteSpec\(([\s\S]*?)\)/)?.[1] ?? "";
for (const m of source.matchAll(/static let (\w+) = light\(\.\w+,([^)]*)\)/g)) {
  // Fill helper defaults (textPrimary/textSecondary/onAction) from the helper body.
  palettes.push({ name: m[1], block: `${m[2]}, ${helper}` });
}

const CHECKS = [
  ["textPrimary", "background"], ["textPrimary", "surface"], ["textPrimary", "blush"],
  ["textSecondary", "background"], ["textSecondary", "surface"], ["textSecondary", "blush"],
  ["onAction", "action"], ["action", "surface"], ["action", "background"],
];
// `action` is also used as text (selected tab label, tinted text buttons), so it needs 4.5:1 too.
const MIN = 4.5;

let failed = false;
for (const { name, block } of palettes) {
  const row = [];
  for (const [fg, bg] of CHECKS) {
    const a = field(block, fg), b = field(block, bg);
    if (!a || !b) { console.error(`${name}: missing ${fg} or ${bg}`); failed = true; continue; }
    const r = ratio(a, b);
    const ok = r >= MIN;
    if (!ok) failed = true;
    row.push(`${fg}/${bg} ${r.toFixed(2)}${ok ? "" : " ✗"}`);
  }
  console.log(`${name.padEnd(22)} ${row.join(" | ")}`);
}
console.log(`${palettes.length} palettes checked (all text/action pairs ≥ ${MIN}:1)`);
if (palettes.length < 10) { console.error("Expected 10 palettes (default light+dark and 8 named themes)"); failed = true; }
if (failed) { console.error("Contrast check FAILED"); process.exit(1); }
console.log("Contrast check passed");

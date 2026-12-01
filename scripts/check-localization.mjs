#!/usr/bin/env node
// Verifies that every localization key used in ios/OurDays/**/*.swift exists in both
// vi.lproj and en.lproj Localizable.strings with matching format specifiers, and reports unused keys.
// Keys are namespaced string literals (e.g. "home.counter.unit"). SwiftUI interpolations "\(x)"
// are matched against any %-specifier in the .strings key.
// Usage: node scripts/check-localization.mjs [--list]
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, relative, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const srcDir = join(root, "ios", "OurDays");
const PREFIXES = ["app", "a11y", "album", "calendar", "common", "countdown", "counter", "create", "error", "event",
  "goal", "home", "inbox", "interaction", "media", "memories", "milestone", "mood", "notif", "onboarding", "pairing", "settings",
  "data", "editor", "push", "security", "setup", "signIn", "space", "tab", "theme", "us", "v2", "badge", "special", "widget"];

const walk = (dir) => readdirSync(dir).flatMap((f) => {
  const p = join(dir, f);
  return statSync(p).isDirectory() ? walk(p) : p.endsWith(".swift") ? [p] : [];
});

const INTERPOLATION = /\\\((?:[^()]|\([^()]*\))*\)/g;
const SPECIFIER = /%(\d+\$)?(lld|ld|d|@|f|\.\d+f)/g;
const STRING_LITERAL = /"((?:\\\((?:[^()]|\([^()]*\))*\)|\\.|[^"\\])*)"/g;

// Normalize both sides: every interpolation / format specifier becomes "%".
const normSwift = (s) => s.replace(INTERPOLATION, "%");
const normKey = (s) => s.replace(SPECIFIER, "%");
const keyRe = new RegExp(`^(${PREFIXES.join("|")})\\.[A-Za-z0-9_.]+( .*)?$`);
// Lines whose literals are identifiers, not localization keys.
const SKIP_LINE = /accessibilityIdentifier\(|AppStorage\(|forKey:|static let \w+ = "|UserDefaults\(suiteName/;

const used = new Map(); // normalized key -> first location
for (const file of walk(srcDir)) {
  readFileSync(file, "utf8").split(/\r?\n/).forEach((line, i) => {
    if (SKIP_LINE.test(line)) return;
    for (const m of line.matchAll(STRING_LITERAL)) {
      // SF Symbol names look like keys ("calendar.badge.plus"); skip them.
      if (/(systemImage|systemName):\s*$/.test(line.slice(0, m.index))) continue;
      if (keyRe.test(m[1])) {
        const n = normSwift(m[1]);
        if (!used.has(n)) used.set(n, `${relative(root, file)}:${i + 1}`);
      }
    }
  });
}

if (process.argv.includes("--list")) {
  console.log([...used.keys()].sort().join("\n"));
  process.exit(0);
}

const parseStrings = (path) => {
  const map = new Map();
  for (const m of readFileSync(path, "utf8").matchAll(/^"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)";/gm)) {
    if (map.has(m[1])) { console.error(`Duplicate key in ${relative(root, path)}: ${m[1]}`); failed = true; }
    map.set(m[1], m[2]);
  }
  return map;
};
const specifiers = (s) => (s.match(SPECIFIER) || []).map((x) => x.replace(/\d+\$/, "")).sort().join(",");

let failed = false;
for (const lang of ["vi", "en"]) {
  const path = join(srcDir, "Resources", `${lang}.lproj`, "Localizable.strings");
  const strings = parseStrings(path);
  const normalized = new Set([...strings.keys()].map(normKey));
  for (const [key, where] of used) {
    if (!normalized.has(key)) { console.error(`[${lang}] MISSING "${key}"  (${where})`); failed = true; }
  }
  for (const [k, v] of strings) {
    // push.* keys are APNs loc-keys: arguments come from loc-args, not from the key.
    if (!k.startsWith("push.") && specifiers(k) !== specifiers(v)) { console.error(`[${lang}] FORMAT MISMATCH "${k}" -> "${v}"`); failed = true; }
    if (!used.has(normKey(k))) console.warn(`[${lang}] unused "${k}"`);
  }
  console.log(`[${lang}] ${strings.size} strings, ${used.size} keys used in code`);
}
if (failed) { console.error("Localization check FAILED"); process.exit(1); }
console.log("Localization check passed");

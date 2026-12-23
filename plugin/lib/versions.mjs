// The names a release goes by, and how to read them (2026-12-23, the user's rule).
//
// An engine is released by its date, and its version is its name: `<stage>.<YY>.<M>.<D>`, the
// stage one of alpha, beta and rc, the month and the day without a leading zero — alpha.26.12.23
// is the release of 23 December 2026. A second release of the engine on one day adds its number
// after a dot: alpha.26.12.23.2. The tag is the version, and so is the name of its page on
// GitHub. npm reads a version as semver, which this is not until `0.0.0-` stands before it:
// package.json says 0.0.0-alpha.26.12.23, the same version in the only spelling npm accepts,
// and it orders as the dates do.
//
// The plugin follows the engine: a release of it is the engine version it binds followed by its
// own iteration, alpha.26.12.23.ver1, .ver2, … — the tag, the name of its page and the
// `version` of its manifests, one spelling. A new engine version starts the plugin again at
// .ver1; between two engine versions every iteration binds the latest engine, the one before it.
//
//   import { compareEngine, engineVersion, npmVersion, pluginVersion } from "./versions.mjs";
//   engineVersion("alpha.26.12.23");     // { version, stage, year, month, day, again }
//   pluginVersion("alpha.26.12.23.ver1"); // { version, engine, iteration }
//   npmVersion("alpha.26.12.23");         // "0.0.0-alpha.26.12.23"
//   compareEngine("alpha.26.12.23", "beta.26.1.5") < 0;

export const STAGES = ["alpha", "beta", "rc"];

// the most engine versions a plugin runs on: the one it follows and the four before it
export const WINDOW = 5;

const STAGE = STAGES.join("|");
const DATE = String.raw`(?:${STAGE})\.\d{2}\.\d{1,2}\.\d{1,2}(?:\.\d+)?`;
const ENGINE = new RegExp(String.raw`^(?<stage>${STAGE})\.(?<year>\d{2})\.(?<month>\d{1,2})\.(?<day>\d{1,2})(?:\.(?<again>\d+))?$`);
const PLUGIN = new RegExp(String.raw`^(?<engine>${DATE})\.ver(?<iteration>\d+)$`);
const NPM = new RegExp(String.raw`^0\.0\.0-(?<version>${DATE})$`);

const days = { 1: 31, 2: 28, 3: 31, 4: 30, 5: 31, 6: 30, 7: 31, 8: 31, 9: 30, 10: 31, 11: 30, 12: 31 };
// the year a version's two digits name is this century's (26 is 2026), and its February 29 is a
// day in a leap year only
const leap = (year) => year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
const daysIn = (year, month) => days[month] + (month === 2 && leap(2000 + year) ? 1 : 0);
// a number as it is written, which is to say without a leading zero: one date, one spelling
const plain = (digits) => String(Number(digits)) === digits;

// an engine's version as it is written, or null: the stage, the date it names — a real one — and
// the number of a day's later release, which is never 1 (the first needs no number)
export function engineVersion(version) {
  const found = typeof version === "string" ? ENGINE.exec(version) : null;
  if (!found) return null;
  const { stage, year, month, day, again } = found.groups;
  if (!plain(month) || !plain(day) || Number(month) < 1 || Number(month) > 12 || Number(day) < 1 || Number(day) > daysIn(Number(year), Number(month))) return null;
  if (again !== undefined && (!plain(again) || Number(again) < 2)) return null;
  return { version, stage, stageAt: STAGES.indexOf(stage), year: Number(year), month: Number(month), day: Number(day), again: again === undefined ? 0 : Number(again) };
}

// a plugin's version as it is written, or null: the engine version it follows and its own
// iteration, which counts from 1
export function pluginVersion(version) {
  const found = typeof version === "string" ? PLUGIN.exec(version) : null;
  // the engine version in it is read as one, so that a date is spelled one way here too
  // the iteration is written without a leading zero too: ver1, ver2, … ver10
  if (!found || !engineVersion(found.groups.engine) || !plain(found.groups.iteration) || Number(found.groups.iteration) < 1) return null;
  return { version, engine: found.groups.engine, iteration: Number(found.groups.iteration) };
}

// a tag's name and what it releases: an engine's version, or a plugin's
export function tagKind(name) {
  if (engineVersion(name)) return "engine";
  if (pluginVersion(name)) return "plugin";
  return null;
}

// the version an npm package says, where it is an engine's: the semver spelling back to the
// version, or null for any other
export function fromNpm(semver) {
  const found = typeof semver === "string" ? NPM.exec(semver) : null;
  return found && engineVersion(found.groups.version) ? found.groups.version : null;
}

// the version in the spelling npm accepts
export const npmVersion = (version) => `0.0.0-${version}`;

// two engine versions by age: negative when the first is the older, positive when the newer, 0
// when they are one — the stage first, then the date, then a day's number
export function compareEngine(left, right) {
  const a = engineVersion(left);
  const b = engineVersion(right);
  if (!a || !b) throw new Error(`compareEngine takes two engine versions, not ${left} and ${right}`);
  for (const key of ["stageAt", "year", "month", "day", "again"]) {
    if (a[key] !== b[key]) return a[key] - b[key];
  }
  return 0;
}

// the addresses an engine version is had by: the tag's archive for a package manager, a CDN
// mirroring the tag (where its tree carries dist/), and the release's page
export function addresses(version, repository) {
  const owner = repository.replace(/^https:\/\/github\.com\//, "").replace(/\/$/, "");
  return {
    npm: `${repository.replace(/\/$/, "")}/archive/refs/tags/${version}.tar.gz`,
    cdn: `https://cdn.jsdelivr.net/gh/${owner}@${version}/dist/`,
    github: `${repository.replace(/\/$/, "")}/releases/download/${version}/`,
  };
}

// an engine version's own date, that day at midnight by the world's clock (UTC), in seconds since
// the epoch: the time a file of that version's package carries — one instant wherever it is packed
export const midnight = (version) => {
  const found = engineVersion(version);
  if (!found) throw new Error(`midnight takes an engine version, not ${version}`);
  return Date.UTC(2000 + found.year, found.month - 1, found.day) / 1000;
};

// the plugin's next release: the iteration after this one, on the same engine version
export const nextIteration = (version) => {
  const parsed = pluginVersion(version);
  if (!parsed) throw new Error(`nextIteration takes a plugin's version, not ${version}`);
  return `${parsed.engine}.ver${parsed.iteration + 1}`;
};

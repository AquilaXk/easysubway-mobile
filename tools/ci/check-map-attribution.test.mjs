import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";
import test, { afterEach } from "node:test";
import { CANONICAL_REVIEW_STATUS_VALUES, validateMapAttributionManifest } from "./check-map-attribution.mjs";

const root = path.resolve(import.meta.dirname, "../..");
const script = path.join(root, "tools/ci/check-map-attribution.mjs");
const sandboxes = [];

afterEach(() => {
  for (const dir of sandboxes.splice(0)) rmSync(dir, { recursive: true, force: true });
});

function sampleMap(overrides = {}) {
  return {
    id: "busan",
    license: {
      name: "self-drawn",
      spdx: "LicenseRef-Self-Drawn",
      url: "internal:route-map/busan.svg",
      source: "self-drawn schematic",
      source_page: "internal:route-map/busan.svg",
      date: "2026-07-25",
      authors: ["owner"],
      changes: "compiled vec basemap",
      attributionRequired: false,
      commercialUseAllowed: true,
      derivativeWorkAllowed: true,
      redistributionAllowed: true,
      reviewStatus: CANONICAL_REVIEW_STATUS_VALUES[0],
      ...overrides,
    },
  };
}

test("validateMapAttributionManifest rejects missing license, invalid booleans, and invalid reviewStatus", () => {
  assert.deepEqual(validateMapAttributionManifest({ maps: [{ id: "busan" }] }), [
    "busan: missing license block",
  ]);
  assert.ok(
    validateMapAttributionManifest({
      maps: [sampleMap({ attributionRequired: "yes" })],
    }).includes("busan: license.attributionRequired must be boolean"),
  );
  assert.ok(
    validateMapAttributionManifest({
      maps: [sampleMap({ reviewStatus: "UNKNOWN_STATUS" })],
    }).some((msg) => msg.includes("license.reviewStatus must be one of")),
  );
});

test("bundled metro_map_pack manifest and offline assets pass attribution check", () => {
  const res = spawnSync(process.execPath, [script], { cwd: root, encoding: "utf8" });
  assert.equal(res.status, 0, res.stderr);
  assert.match(res.stdout, /map attribution ok:/);
});

test("CLI fails closed when target manifest is missing", () => {
  const dir = mkdtempSync(path.join(tmpdir(), "map-attr-missing-"));
  sandboxes.push(dir);
  const missingManifest = path.join(dir, "missing-manifest.json");
  const res = spawnSync(process.execPath, [script, "--manifest", missingManifest], {
    cwd: root,
    encoding: "utf8",
  });
  assert.notEqual(res.status, 0);
  assert.match(res.stderr, /manifest not found/);
});

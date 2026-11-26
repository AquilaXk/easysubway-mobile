#!/usr/bin/env node
import { existsSync, lstatSync, readFileSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const requiredLicenseFields = [
  "name",
  "spdx",
  "url",
  "source",
  "source_page",
  "date",
  "authors",
  "changes",
  "attributionRequired",
  "commercialUseAllowed",
  "derivativeWorkAllowed",
  "redistributionAllowed",
  "reviewStatus",
];

// Canonical values mirrored from tools/route-map/route-map-license-decision.json in easysubway-data.
export const CANONICAL_REVIEW_STATUS_VALUES = Object.freeze([
  "self-drawn-confirmed",
  "self-drawn-fact-based",
  "legal-review-required",
  "permission-required",
]);

const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");

function resolveAllowedReviewStatuses(licenseDecisionPath) {
  if (!licenseDecisionPath) {
    return CANONICAL_REVIEW_STATUS_VALUES;
  }
  if (!existsSync(licenseDecisionPath)) {
    throw new Error(`route-map license decision not found: ${licenseDecisionPath}`);
  }
  const decision = JSON.parse(readFileSync(licenseDecisionPath, "utf8"));
  if (!Array.isArray(decision.reviewStatusValues) || decision.reviewStatusValues.length === 0) {
    throw new Error(`invalid reviewStatusValues in ${licenseDecisionPath}`);
  }
  return decision.reviewStatusValues;
}

export function validateMapAttributionManifest(
  manifest,
  {
    allowedReviewStatus = CANONICAL_REVIEW_STATUS_VALUES,
    mobileAppRoot = null,
  } = {},
) {
  const maps = Array.isArray(manifest?.maps) ? manifest.maps : [];
  if (maps.length === 0) {
    return ["manifest.maps must contain at least one map entry"];
  }
  const failures = [];
  for (const map of maps) {
    const id = map.id ?? "(unknown)";
    if (!map.license || typeof map.license !== "object") {
      failures.push(`${id}: missing license block`);
      continue;
    }
    for (const field of requiredLicenseFields) {
      const value = map.license[field];
      if (value === undefined || value === null || value === "") {
        failures.push(`${id}: missing license.${field}`);
      }
    }
    if (!Array.isArray(map.license.authors) || map.license.authors.length === 0) {
      failures.push(`${id}: license.authors must be a non-empty array`);
    }
    for (const field of ["attributionRequired", "commercialUseAllowed", "derivativeWorkAllowed", "redistributionAllowed"]) {
      if (typeof map.license[field] !== "boolean") {
        failures.push(`${id}: license.${field} must be boolean`);
      }
    }
    if (
      map.license.reviewStatus !== undefined &&
      map.license.reviewStatus !== null &&
      map.license.reviewStatus !== "" &&
      !allowedReviewStatus.includes(map.license.reviewStatus)
    ) {
      failures.push(
        `${id}: license.reviewStatus must be one of ${allowedReviewStatus.join(", ")}`,
      );
    }
    if (mobileAppRoot && map.offline?.included === true) {
      const assetRel = map.offline?.path;
      if (typeof assetRel !== "string" || assetRel.length === 0 || path.isAbsolute(assetRel) || assetRel.split(/[\\/]/).includes("..")) {
        failures.push(`${id}: invalid offline.path`);
      } else {
        const assetPath = path.resolve(mobileAppRoot, assetRel);
        if (!existsSync(assetPath) || !lstatSync(assetPath).isFile()) {
          failures.push(`${id}: missing bundled map asset ${assetRel}`);
        }
      }
    }
  }
  return failures;
}

function parseCliArgs(argv) {
  const parsed = {};
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "--manifest" || arg === "--license-decision") {
      const value = argv[i + 1];
      if (!value || value.startsWith("--")) {
        throw new Error(`${arg} requires a file path`);
      }
      parsed[arg.slice(2)] = path.resolve(value);
      i += 1;
      continue;
    }
    throw new Error(`unexpected argument: ${arg}`);
  }
  return parsed;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const args = parseCliArgs(process.argv.slice(2));
  const manifestPath = args.manifest ?? path.join(repoRoot, "apps/mobile/assets/datapacks/metro_map_pack/manifest.json");
  if (!existsSync(manifestPath)) {
    throw new Error(`map attribution manifest not found: ${manifestPath}`);
  }
  const defaultDecisionPath = path.join(repoRoot, "tools/route-map/route-map-license-decision.json");
  const decisionPath = args["license-decision"] ?? (existsSync(defaultDecisionPath) ? defaultDecisionPath : null);
  const allowedReviewStatus = resolveAllowedReviewStatuses(decisionPath);
  const manifest = JSON.parse(readFileSync(manifestPath, "utf8"));
  const mobileAppRoot = args.manifest ? null : path.join(repoRoot, "apps/mobile");
  const failures = validateMapAttributionManifest(manifest, { allowedReviewStatus, mobileAppRoot });
  if (failures.length > 0) {
    console.error(failures.join("\n"));
    process.exitCode = 1;
  } else {
    console.log(`map attribution ok: ${manifest.maps.length} map(s) verified`);
  }
}

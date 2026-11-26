#!/usr/bin/env node
import { createHash } from "node:crypto";
import { mkdtemp, readFile, rm, stat, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { DatabaseSync } from "node:sqlite";
import { gunzipSync, gzipSync } from "node:zlib";

const minimumRows = {
  station_exits: 1,
  data_quality_records: 1,
};
const bundledAccessibilityTables = ["facilities", "station_facility_evidence"];
// 번들 gz는 APK와 최초 설치 자산 읽기량을 정한다. Z_RLE 같은 전략은 SQLite에서 약 6배 커진다(#453).
const maxCompressedRatioVsDefaultLevel9 = 1.05;
const defaultMaxCompressedBytes = 128 * 1024 * 1024;
const defaultMaxOutputBytes = 512 * 1024 * 1024;

const args = parseArgs(process.argv.slice(2));
const indexPath = path.resolve(requiredArg(args, "index"));
const root = path.resolve(requiredArg(args, "root"));
const maxCompressedBytes = optionalPositiveIntegerArg(args, "max-compressed-bytes", defaultMaxCompressedBytes);
const maxOutputBytes = optionalPositiveIntegerArg(args, "max-output-bytes", defaultMaxOutputBytes);
const index = JSON.parse(await readFile(indexPath, "utf8"));
const temporaryDir = await mkdtemp(path.join(tmpdir(), "easysubway-mobile-datapack-audit-"));

try {
  const packs = [];
  for (const pack of index.packs ?? []) {
    const id = requiredString(pack.id, "pack.id");
    assertNoFixtureManifestMetadata(pack, id);
    const compressedPath = path.join(root, requiredString(pack.asset, "pack.asset"));
    const compressedStats = await stat(compressedPath);
    if (compressedStats.size > maxCompressedBytes) {
      throw new Error(`${id} compressed payload exceeds maxCompressedBytes (${maxCompressedBytes} B)`);
    }
    const compressedBytes = await readFile(compressedPath);
    if (compressedBytes.length > maxCompressedBytes) {
      throw new Error(`${id} compressed payload exceeds maxCompressedBytes (${maxCompressedBytes} B)`);
    }
    if (pack.sha256 && pack.sha256 !== sha256(compressedBytes)) {
      throw new Error(`${id} compressed checksum mismatch`);
    }
    let sqliteBytes;
    try {
      sqliteBytes = gunzipSync(compressedBytes, { maxOutputLength: maxOutputBytes });
    } catch (error) {
      if (error?.code === "ERR_BUFFER_TOO_LARGE") {
        throw new Error(`${id} decompressed payload exceeds maxOutputLength (${maxOutputBytes} B)`, { cause: error });
      }
      throw error;
    }
    if (pack.sqliteSha256 && pack.sqliteSha256 !== sha256(sqliteBytes)) {
      throw new Error(`${id} sqlite checksum mismatch`);
    }
    const sqlitePath = path.join(temporaryDir, `${id}.sqlite`);
    await writeFile(sqlitePath, sqliteBytes);
    packs.push(auditPack(sqlitePath, pack, compressedBytes, sqliteBytes));
  }
  for (const tableName of bundledAccessibilityTables) {
    const count = packs.reduce((sum, pack) => sum + pack.rowCounts[tableName], 0);
    if (count < 1) throw new Error(`bundled ${tableName} row count ${count} is below 1`);
  }
  const report = {
    artifactKind: "mobile-datapack-asset-audit",
    auditedAt: new Date().toISOString(),
    packs,
  };
  console.log(JSON.stringify(report, null, 2));
} finally {
  await rm(temporaryDir, { recursive: true, force: true });
}

function assertNoFixtureManifestMetadata(pack, packId) {
  if (String(pack.artifactKind ?? "").toLowerCase() === "fixture") {
    throw new Error(`${packId} manifest artifactKind must not be fixture`);
  }
  for (const source of pack.sourceInventory ?? []) {
    const sourceText = [
      source.id,
      source.license,
      source.licenseStatus,
      source.license_status,
    ]
      .filter((value) => typeof value === "string")
      .join(" ")
      .toLowerCase();
    if (sourceText.includes("fixture") || sourceText.includes("review-required")) {
      throw new Error(`${packId} sourceInventory contains review-only source: ${source.id ?? "unknown"}`);
    }
  }
}

function auditPack(sqlitePath, pack, compressedBytes, sqliteBytes) {
  const id = requiredString(pack.id, "pack.id");
  if (pack.sha256 && pack.sha256 !== sha256(compressedBytes)) {
    throw new Error(`${id} compressed checksum mismatch`);
  }
  if (pack.sqliteSha256 && pack.sqliteSha256 !== sha256(sqliteBytes)) {
    throw new Error(`${id} sqlite checksum mismatch`);
  }
  const baselineSize = gzipSync(sqliteBytes, { level: 9, mtime: 0 }).length;
  if (compressedBytes.length > baselineSize * maxCompressedRatioVsDefaultLevel9) {
    throw new Error(
      `${id} compression is inefficient: ${compressedBytes.length} B exceeds ${maxCompressedRatioVsDefaultLevel9}x of default deflate level 9 (${baselineSize} B)`,
    );
  }

  const database = new DatabaseSync(sqlitePath, { readOnly: true });
  try {
    const metadata = Object.fromEntries(
      database.prepare("SELECT key, value FROM catalog_metadata").all().map((row) => [row.key, row.value]),
    );
    if (String(metadata.artifactKind ?? "").toLowerCase() === "fixture") {
      throw new Error(`${id} artifactKind must not be fixture`);
    }

    const rowCounts = {};
    for (const [tableName, minimum] of Object.entries(minimumRows)) {
      rowCounts[tableName] = tableCount(database, tableName);
      if (rowCounts[tableName] < minimum) {
        throw new Error(`${id} ${tableName} row count ${rowCounts[tableName]} is below ${minimum}`);
      }
    }
    for (const tableName of bundledAccessibilityTables) rowCounts[tableName] = tableCount(database, tableName);
    assertNoFixtureSourceInventory(database, id);
    return {
      id,
      artifactKind: metadata.artifactKind ?? "unspecified",
      schemaVersion: metadata.schemaVersion ?? "unknown",
      rowCounts,
    };
  } finally {
    database.close();
  }
}

function tableCount(database, tableName) {
  const table = database
    .prepare("SELECT name FROM sqlite_schema WHERE type = 'table' AND name = ?")
    .get(tableName);
  if (!table) {
    return 0;
  }
  return database.prepare(`SELECT COUNT(*) AS count FROM ${tableName}`).get().count;
}

function assertNoFixtureSourceInventory(database, packId) {
  const table = database
    .prepare("SELECT name FROM sqlite_schema WHERE type = 'table' AND name = 'source_inventory'")
    .get();
  if (!table) {
    return;
  }
  const source = database
    .prepare(`
      SELECT id
      FROM source_inventory
      WHERE LOWER(COALESCE(id, '')) LIKE '%fixture%'
         OR LOWER(COALESCE(license, '')) LIKE '%fixture%'
         OR LOWER(COALESCE(license_status, '')) LIKE '%fixture%'
      LIMIT 1
    `)
    .get();
  if (source) {
    throw new Error(`${packId} sourceInventory contains fixture source: ${source.id}`);
  }
}

function parseArgs(values) {
  const parsed = {};
  for (let index = 0; index < values.length; index += 1) {
    const value = values[index];
    if (!value.startsWith("--")) {
      throw new Error(`unexpected argument: ${value}`);
    }
    parsed[value.slice(2)] = values[index + 1];
    index += 1;
  }
  return parsed;
}

function requiredArg(args, name) {
  return requiredString(args[name], `--${name}`);
}

function optionalPositiveIntegerArg(args, name, fallback) {
  const raw = args[name];
  if (raw === undefined) {
    return fallback;
  }
  const normalized = requiredString(raw, `--${name}`);
  if (!/^[1-9]\d*$/u.test(normalized)) {
    throw new Error(`--${name} must be a positive integer`);
  }
  const value = Number(normalized);
  if (!Number.isSafeInteger(value) || value <= 0) {
    throw new Error(`--${name} must be a safe positive integer`);
  }
  return value;
}

function requiredString(value, label) {
  if (typeof value !== "string" || value.trim() === "") {
    throw new Error(`${label} is required`);
  }
  return value.trim();
}

function sha256(bytes) {
  return createHash("sha256").update(bytes).digest("hex");
}

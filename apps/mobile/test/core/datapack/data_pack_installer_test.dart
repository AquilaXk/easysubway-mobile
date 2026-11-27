import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:easysubway_mobile/core/database/catalog/catalog_database.dart';
import 'package:easysubway_mobile/core/database/catalog/catalog_schema_diagnostics.dart';
import 'package:easysubway_mobile/core/database/user/user_database.dart'
    as user_db;
import 'package:easysubway_mobile/core/datapack/data_pack_installer.dart';
import 'package:easysubway_mobile/core/datapack/data_pack_manifest.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  test('installer는 손상 gzip이면 기존 current pointer를 유지한다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-corrupt-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    await catalogDirectory.create(recursive: true);
    final oldPack = File('${catalogDirectory.path}/capital-v17.sqlite');
    await oldPack.writeAsString('old pack');
    final current = File('${catalogDirectory.path}/current.json');
    await current.writeAsString(
      jsonEncode({
        'id': 'capital',
        'version': '17',
        'path': oldPack.path,
        'sha256': 'old-sha',
      }),
    );
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );

    final corruptBytes = [1, 2, 3, 4];
    final result = await installer.install(
      pack: _pack(
        version: '18',
        sha256: sha256.convert(corruptBytes).toString(),
        sqliteSha256: '1' * 64,
        sizeBytes: corruptBytes.length,
      ),
      compressedBytes: corruptBytes,
    );
    final pointer = await installer.readCurrentPointer();

    expect(result.status, DataPackInstallStatus.rejected);
    expect(result.reason, DataPackInstallRejectionReason.invalidArchive);
    expect(pointer?.version, '17');
    expect(await oldPack.exists(), isTrue);
  });

  test('installer는 빈 sqlite payload를 rejected로 처리하고 임시 파일을 지운다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-empty-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );
    final sqliteBytes = <int>[];
    final compressedBytes = gzip.encode(sqliteBytes);

    final result = await installer.install(
      pack: _pack(
        version: '18',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: compressedBytes.length,
      ),
      compressedBytes: compressedBytes,
    );

    expect(result.status, DataPackInstallStatus.rejected);
    expect(result.reason, DataPackInstallRejectionReason.invalidSqliteHeader);
    expect(
      await File('${catalogDirectory.path}/capital-v18.sqlite.tmp').exists(),
      isFalse,
    );
    expect(
      await File('${catalogDirectory.path}/current.json').exists(),
      isFalse,
    );
  });

  test('installer는 검증된 sqlite pack을 버전별 파일로 설치하고 current를 전환한다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-install-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final sqliteBytes = await _validCatalogSqliteBytes(directory);
    final compressedBytes = gzip.encode(sqliteBytes);
    final installer = DataPackInstaller(
      catalogDirectory: Directory('${directory.path}/catalog'),
      userDatabase: userDatabase,
    );

    final result = await installer.install(
      pack: _pack(
        version: '18',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: compressedBytes.length,
      ),
      compressedBytes: compressedBytes,
    );
    final pointer = await installer.readCurrentPointer();
    final installedRows = await userDatabase
        .select(userDatabase.installedDataPacks)
        .get();

    expect(result.status, DataPackInstallStatus.installed);
    expect(pointer?.path.endsWith('catalog/capital-v18.sqlite'), isTrue);
    expect(File(pointer!.path).existsSync(), isTrue);
    expect(
      pointer.sha256,
      sha256.convert(await File(pointer.path).readAsBytes()).toString(),
    );
    expect(installedRows.single.packId, 'capital');
    expect(installedRows.single.version, '18');
  });

  test('installer는 schema v2 realtime mapping pack을 설치한다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-schema-v2-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final sqliteBytes = await _validRealtimeMappingCatalogSqliteBytes(
      directory,
    );
    final compressedBytes = gzip.encode(sqliteBytes);
    final installer = DataPackInstaller(
      catalogDirectory: Directory('${directory.path}/catalog'),
      userDatabase: userDatabase,
    );

    final result = await installer.install(
      pack: _pack(
        version: '19',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: compressedBytes.length,
        schemaVersion: '2',
        requiredTables: const [
          'catalog_metadata',
          'stations',
          'station_lines',
          'realtime_provider_line_mappings',
          'realtime_provider_station_mappings',
        ],
        minimumTableRows: const {
          'stations': 2,
          'realtime_provider_line_mappings': 1,
          'realtime_provider_station_mappings': 1,
        },
      ),
      compressedBytes: compressedBytes,
    );

    expect(result.status, DataPackInstallStatus.installed);
    expect(result.pointer?.version, '19');
    expect(
      result.pointer?.sha256,
      sha256.convert(await File(result.pointer!.path).readAsBytes()).toString(),
    );
  });

  test('installer는 legacy schema v1 pack을 검증 중 변형하지 않는다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-legacy-schema-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final sqliteBytes = await _legacySchema1CatalogSqliteBytes(directory);
    final sqliteHash = sha256.convert(sqliteBytes).toString();
    final compressedBytes = gzip.encode(sqliteBytes);
    final installer = DataPackInstaller(
      catalogDirectory: Directory('${directory.path}/catalog'),
      userDatabase: userDatabase,
    );

    final result = await installer.install(
      pack: _pack(
        version: '20',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sqliteHash,
        sizeBytes: compressedBytes.length,
      ),
      compressedBytes: compressedBytes,
    );

    expect(result.status, DataPackInstallStatus.installed);
    expect(result.pointer?.sha256, sqliteHash);
    expect(
      sha256.convert(await File(result.pointer!.path).readAsBytes()).toString(),
      sqliteHash,
    );
  });

  test('installer는 앱 catalog schema보다 높은 user_version pack을 거부한다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-future-user-version-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final sqliteBytes = await _legacySchema1CatalogSqliteBytes(
      directory,
      userVersion: catalogDatabaseSchemaVersion + 1,
    );
    final compressedBytes = gzip.encode(sqliteBytes);
    final installer = DataPackInstaller(
      catalogDirectory: Directory('${directory.path}/catalog'),
      userDatabase: userDatabase,
    );

    final result = await installer.install(
      pack: _pack(
        version: '21',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: compressedBytes.length,
      ),
      compressedBytes: compressedBytes,
    );

    expect(result.status, DataPackInstallStatus.rejected);
    expect(
      result.reason,
      DataPackInstallRejectionReason.unsupportedCatalogUserVersion,
    );
    expect(
      await File('${directory.path}/catalog/capital-v21.sqlite').exists(),
      isFalse,
    );
  });

  test('installer는 legacy manifest에 sizeBytes가 없으면 길이 검사를 건너뛴다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-legacy-size-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final sqliteBytes = await _validCatalogSqliteBytes(directory);
    final compressedBytes = gzip.encode(sqliteBytes);
    final installer = DataPackInstaller(
      catalogDirectory: Directory('${directory.path}/catalog'),
      userDatabase: userDatabase,
    );

    final result = await installer.install(
      pack: _pack(
        version: '18',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: null,
      ),
      compressedBytes: compressedBytes,
    );

    expect(result.status, DataPackInstallStatus.installed);
    expect(result.pointer?.version, '18');
  });

  test('installer는 gzip pack file을 streaming으로 검증하고 설치한다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-streaming-install-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final sqliteBytes = await _validCatalogSqliteBytes(directory);
    final compressedBytes = gzip.encode(sqliteBytes);
    final compressedFile = File('${directory.path}/capital-v18.sqlite.gz');
    await compressedFile.writeAsBytes(compressedBytes, flush: true);
    final installer = DataPackInstaller(
      catalogDirectory: Directory('${directory.path}/catalog'),
      userDatabase: userDatabase,
    );

    final result = await installer.installFromCompressedFile(
      pack: _pack(
        version: '18',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: compressedBytes.length,
      ),
      compressedFile: compressedFile,
    );

    expect(result.status, DataPackInstallStatus.installed);
    expect(result.pointer?.version, '18');
    expect(await compressedFile.exists(), isFalse);
  });

  test('installer는 설치 journal의 완성 candidate를 current로 복구한다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-journal-recover-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    await catalogDirectory.create(recursive: true);
    final sqliteBytes = await _validCatalogSqliteBytes(directory);
    final installedPack = File('${catalogDirectory.path}/capital-v18.sqlite');
    await installedPack.writeAsBytes(sqliteBytes, flush: true);
    await File(
      '${catalogDirectory.path}/current.json.installing',
    ).writeAsString(
      jsonEncode({
        'id': 'capital',
        'version': '18',
        'path': installedPack.path,
        'sha256': sha256.convert(sqliteBytes).toString(),
      }),
      flush: true,
    );
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );

    await installer.recoverInstallJournal();
    final pointer = await installer.readCurrentPointer();

    expect(pointer?.version, '18');
    expect(
      await File('${catalogDirectory.path}/current.json.installing').exists(),
      isFalse,
    );
  });

  test('installer는 새 pack 설치 후 같은 pack의 오래된 버전을 정리한다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-prune-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    await catalogDirectory.create(recursive: true);
    final oldest = File('${catalogDirectory.path}/capital-v16.sqlite');
    final previous = File('${catalogDirectory.path}/capital-v17.sqlite');
    await oldest.writeAsString('oldest');
    await previous.writeAsString('previous');
    final sqliteBytes = await _validCatalogSqliteBytes(directory);
    final compressedBytes = gzip.encode(sqliteBytes);
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );

    await installer.install(
      pack: _pack(
        version: '18',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: compressedBytes.length,
      ),
      compressedBytes: compressedBytes,
    );

    expect(await oldest.exists(), isFalse);
    expect(await previous.exists(), isTrue);
    expect(
      await File('${catalogDirectory.path}/capital-v18.sqlite').exists(),
      isTrue,
    );
  });

  test('installer는 emergency override 대상 버전을 정리하지 않는다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-prune-override-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    await catalogDirectory.create(recursive: true);
    final overridePack = File('${catalogDirectory.path}/capital-v17.sqlite');
    final previous = File('${catalogDirectory.path}/capital-v18.sqlite');
    await overridePack.writeAsString('override');
    await previous.writeAsString('previous');
    final sqliteBytes = await _validCatalogSqliteBytes(directory);
    final compressedBytes = gzip.encode(sqliteBytes);
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );

    await installer.install(
      pack: _pack(
        version: '19',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: compressedBytes.length,
      ),
      compressedBytes: compressedBytes,
      protectedVersions: const {'17'},
    );

    expect(await overridePack.exists(), isTrue);
    expect(
      await File('${catalogDirectory.path}/capital-v19.sqlite').exists(),
      isTrue,
    );
  });

  test('installer는 staged install 중 기존 current pack을 정리하지 않는다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-stage-prune-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    await catalogDirectory.create(recursive: true);
    final currentPack = File('${catalogDirectory.path}/capital-v16.sqlite');
    final previousPack = File('${catalogDirectory.path}/capital-v17.sqlite');
    await currentPack.writeAsString('current');
    await previousPack.writeAsString('previous');
    await File('${catalogDirectory.path}/current.json').writeAsString(
      jsonEncode({
        'id': 'capital',
        'version': '16',
        'path': currentPack.path,
        'sha256': 'current-sha',
      }),
    );
    final sqliteBytes = await _validCatalogSqliteBytes(directory);
    final compressedBytes = gzip.encode(sqliteBytes);
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );

    final result = await installer.install(
      pack: _pack(
        version: '18',
        sha256: sha256.convert(compressedBytes).toString(),
        sqliteSha256: sha256.convert(sqliteBytes).toString(),
        sizeBytes: compressedBytes.length,
      ),
      compressedBytes: compressedBytes,
      activateCurrent: false,
    );

    expect(result.status, DataPackInstallStatus.installed);
    expect(await currentPack.exists(), isTrue);
    expect(await previousPack.exists(), isTrue);
    expect(
      await File('${catalogDirectory.path}/capital-v18.sqlite').exists(),
      isTrue,
    );
  });

  test('installer는 설치된 pack을 다시 가리킬 때 기대 해시와 대조한다', () async {
    final fixture = await _installedFixture('reactivate-ok-');

    final lookup = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );

    expect(lookup.rejection, isNull);
    expect(lookup.pointer?.version, '18');
    expect(lookup.pointer?.sha256, fixture.sqliteSha256);
    expect(lookup.pointer?.path, fixture.pack.path);
  });

  test('installer는 설치 후 변조된 pack을 재활성화하지 않는다', () async {
    final logged = <String>[];
    CatalogSchemaDiagnostics.replaceForTest(logged.add);
    addTearDown(CatalogSchemaDiagnostics.reset);
    final fixture = await _installedFixture('reactivate-tampered-');
    await fixture.pack.writeAsBytes([
      ...await fixture.pack.readAsBytes(),
      0,
    ], flush: true);

    final lookup = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );

    expect(lookup.pointer, isNull);
    expect(lookup.rejection, InstalledDataPackRejection.sha256Mismatch);
    expect(
      CatalogSchemaDiagnostics
          .instance
          .rejectedPackCounts['capital-v18.sqlite'],
      1,
    );
    expect(logged.where((line) => line.contains('무결성')), hasLength(1));
  });

  test('installer는 manifest 기대 해시가 어긋나면 재활성화하지 않는다', () async {
    final fixture = await _installedFixture('reactivate-manifest-');

    final lookup = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
      expectedSha256: '0' * 64,
    );

    expect(lookup.pointer, isNull);
    expect(lookup.rejection, InstalledDataPackRejection.sha256Mismatch);
  });

  test('installer는 기준선 파일이 없으면 설치 기록 해시로 대조한다', () async {
    final fixture = await _installedFixture('reactivate-record-');
    await File('${fixture.pack.path}.sha256').delete();

    final lookup = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );
    await fixture.pack.writeAsBytes([
      ...await fixture.pack.readAsBytes(),
      0,
    ], flush: true);
    final tampered = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );

    expect(lookup.pointer?.sha256, fixture.sqliteSha256);
    expect(tampered.pointer, isNull);
    expect(tampered.rejection, InstalledDataPackRejection.sha256Mismatch);
  });

  test('installer는 기준선이 하나도 없으면 재활성화하지 않는다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-reactivate-baseline-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    await catalogDirectory.create(recursive: true);
    final pack = File('${catalogDirectory.path}/capital-v18.sqlite');
    await pack.writeAsBytes(
      await _validCatalogSqliteBytes(directory),
      flush: true,
    );
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );

    final lookup = await installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );

    expect(lookup.pointer, isNull);
    expect(lookup.rejection, InstalledDataPackRejection.baselineMissing);
  });

  test('installer는 pack 정리에서 기준선 파일도 함께 지운다', () async {
    final fixture = await _installedFixture('prune-baseline-');
    final obsolete = File('${fixture.pack.parent.path}/capital-v15.sqlite');
    await obsolete.writeAsString('obsolete');
    final obsoleteBaseline = File('${obsolete.path}.sha256');
    await obsoleteBaseline.writeAsString('${'0' * 64}\n');

    await fixture.installer.pruneObsoletePacks(
      'capital',
      keepVersionCount: 1,
      protectedVersions: const {},
    );

    expect(await obsolete.exists(), isFalse);
    expect(await obsoleteBaseline.exists(), isFalse);
    expect(await File('${fixture.pack.path}.sha256').exists(), isTrue);
  });

  test('installer는 중단된 기준선 교체를 되살려 재활성화를 막지 않는다', () async {
    final fixture = await _installedFixture('baseline-restore-');
    final baseline = File('${fixture.pack.path}.sha256');
    await baseline.rename('${baseline.path}.previous');

    final lookup = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );

    expect(lookup.pointer?.sha256, fixture.sqliteSha256);
    expect(await baseline.exists(), isTrue);
    expect(await File('${baseline.path}.previous').exists(), isFalse);
  });

  test('installer는 정리에서 pack 교체 잔재도 함께 지운다', () async {
    // 잔재는 정리 필터(`.sqlite`)에 걸리지 않는다. 여기서 지우지 않으면 팩 한 벌 크기로
    // 남고, 나중에 잔재 복구가 이미 정리된 버전을 되살리기까지 한다.
    final fixture = await _installedFixture('prune-residue-');
    final obsolete = File('${fixture.pack.parent.path}/capital-v15.sqlite');
    await obsolete.writeAsString('obsolete');
    final obsoleteResidue = File('${obsolete.path}.previous');
    await obsoleteResidue.writeAsString('obsolete residue');
    final obsoleteBaselineResidue = File('${obsolete.path}.sha256.previous');
    await obsoleteBaselineResidue.writeAsString('${'0' * 64}\n');

    await fixture.installer.pruneObsoletePacks(
      'capital',
      keepVersionCount: 1,
      protectedVersions: const {},
    );

    expect(await obsolete.exists(), isFalse);
    expect(await obsoleteResidue.exists(), isFalse);
    expect(await obsoleteBaselineResidue.exists(), isFalse);
  });

  test('installer는 중단된 pack 교체로 사라진 설치본을 되살린다', () async {
    final fixture = await _installedFixture('pack-restore-');
    await fixture.pack.rename('${fixture.pack.path}.previous');

    final lookup = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );

    expect(lookup.pointer?.sha256, fixture.sqliteSha256);
    expect(await fixture.pack.exists(), isTrue);
    expect(await File('${fixture.pack.path}.previous').exists(), isFalse);
  });

  test('installer는 대문자 hex 설치 기록도 기대 해시로 받아들인다', () async {
    final fixture = await _installedFixture('record-uppercase-');
    await File('${fixture.pack.path}.sha256').delete();
    await File('${fixture.pack.parent.path}/current.json').delete();
    await fixture.userDatabase
        .into(fixture.userDatabase.installedDataPacks)
        .insertOnConflictUpdate(
          user_db.InstalledDataPacksCompanion.insert(
            packId: 'capital',
            version: '18',
            sha256: fixture.sqliteSha256.toUpperCase(),
            installedAt: DateTime.utc(2026, 7, 26),
          ),
        );

    final lookup = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );

    expect(lookup.pointer?.sha256, fixture.sqliteSha256);
  });

  test('installer는 형식이 깨진 설치 기록을 기대 해시로 쓰지 않는다', () async {
    final fixture = await _installedFixture('record-malformed-');
    await File('${fixture.pack.path}.sha256').delete();
    await File('${fixture.pack.parent.path}/current.json').delete();
    await fixture.userDatabase
        .into(fixture.userDatabase.installedDataPacks)
        .insertOnConflictUpdate(
          user_db.InstalledDataPacksCompanion.insert(
            packId: 'capital',
            version: '18',
            sha256: 'not-a-sha256',
            installedAt: DateTime.utc(2026, 7, 26),
          ),
        );

    final lookup = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );

    expect(lookup.rejection, InstalledDataPackRejection.baselineMissing);
  });

  test('installer는 manifest 기대 해시를 기준선보다 우선한다', () async {
    final fixture = await _installedFixture('manifest-precedence-');
    // 앱이 파일을 바꿔 기준선을 다시 쓴 상태를 흉내 낸다.
    await fixture.pack.writeAsBytes([
      ...await fixture.pack.readAsBytes(),
      0,
    ], flush: true);
    final mutatedSha256 = sha256
        .convert(await fixture.pack.readAsBytes())
        .toString();
    await File(
      '${fixture.pack.path}.sha256',
    ).writeAsString('$mutatedSha256\n', flush: true);

    final byBaseline = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
    );
    final byManifest = await fixture.installer.readInstalledPointer(
      id: 'capital',
      version: '18',
      expectedSha256: fixture.sqliteSha256,
    );

    expect(byBaseline.pointer?.sha256, mutatedSha256);
    expect(byManifest.pointer, isNull);
    expect(byManifest.rejection, InstalledDataPackRejection.sha256Mismatch);
  });

  test('installer는 journal 동시 복구로 rename이 실패해도 pointer를 잃지 않는다', () async {
    // updater와 열기 경로가 같은 journal을 동시에 복구하면 뒤늦은 쪽의 rename이
    // 실패한다(#2532). delete-후-rename 폴백은 이때 current pointer를 지웠다.
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-journal-race-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    await catalogDirectory.create(recursive: true);
    final sqliteBytes = await _validCatalogSqliteBytes(directory);
    final installedPack = File('${catalogDirectory.path}/capital-v18.sqlite');
    await installedPack.writeAsBytes(sqliteBytes, flush: true);
    await File(
      '${catalogDirectory.path}/current.json.installing',
    ).writeAsString(
      jsonEncode({
        'id': 'capital',
        'version': '18',
        'path': installedPack.path,
        'sha256': sha256.convert(sqliteBytes).toString(),
      }),
      flush: true,
    );
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );

    await Future.wait([
      installer.recoverInstallJournal(),
      installer.recoverInstallJournal(),
    ]);
    final pointer = await installer.readCurrentPointer();

    expect(pointer?.version, '18');
    expect(
      await File('${catalogDirectory.path}/current.json').exists(),
      isTrue,
    );
  });

  test('installer는 교체 중단으로 남은 직전 pointer를 되살린다', () async {
    final directory = await Directory.systemTemp.createTemp(
      'easysubway-datapack-pointer-restore-',
    );
    addTearDown(() => directory.delete(recursive: true));
    final userDatabase = user_db.UserDatabase.memory();
    addTearDown(userDatabase.close);
    final catalogDirectory = Directory('${directory.path}/catalog');
    await catalogDirectory.create(recursive: true);
    final pack = File('${catalogDirectory.path}/capital-v17.sqlite');
    await pack.writeAsString('previous pack');
    await File('${catalogDirectory.path}/current.json.previous').writeAsString(
      jsonEncode({
        'id': 'capital',
        'version': '17',
        'path': pack.path,
        'sha256': 'previous-sha',
      }),
      flush: true,
    );
    final installer = DataPackInstaller(
      catalogDirectory: catalogDirectory,
      userDatabase: userDatabase,
    );

    final pointer = await installer.readCurrentPointer();

    expect(pointer?.version, '17');
    expect(
      await File('${catalogDirectory.path}/current.json.previous').exists(),
      isFalse,
    );
  });

  test(
    'installer는 압축 해제 크기가 상한을 넘으면 invalidArchive로 거부하고 임시 파일을 지운다',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'easysubway-datapack-decompress-limit-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final userDatabase = user_db.UserDatabase.memory();
      addTearDown(userDatabase.close);
      final catalogDirectory = Directory('${directory.path}/catalog');
      await catalogDirectory.create(recursive: true);
      final installer = DataPackInstaller(
        catalogDirectory: catalogDirectory,
        userDatabase: userDatabase,
        maxDecompressedPackBytes: 64,
      );
      final oversizedPayload = List<int>.filled(256, 65);
      final compressedBytes = gzip.encode(oversizedPayload);

      final result = await installer.install(
        pack: _pack(
          version: '18',
          sha256: sha256.convert(compressedBytes).toString(),
          sqliteSha256: sha256.convert(oversizedPayload).toString(),
          sizeBytes: compressedBytes.length,
        ),
        compressedBytes: compressedBytes,
      );

      expect(result.status, DataPackInstallStatus.rejected);
      expect(result.reason, DataPackInstallRejectionReason.invalidArchive);
      expect(
        await File('${catalogDirectory.path}/capital-v18.sqlite.tmp').exists(),
        isFalse,
      );
    },
  );

  test(
    'installer는 cleanStalePartials와 installFromCompressedFile을 직렬화하고 유사 접두사·0패딩 버전을 보호한다',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'easysubway-datapack-serialize-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final userDatabase = user_db.UserDatabase.memory();
      addTearDown(userDatabase.close);
      final catalogDirectory = Directory('${directory.path}/catalog');
      await catalogDirectory.create(recursive: true);

      final sqliteBytes = await _validCatalogSqliteBytes(directory);
      final compressedBytes = gzip.encode(sqliteBytes);
      final compressedFile = File('${directory.path}/capital-v18.sqlite.gz');
      await compressedFile.writeAsBytes(compressedBytes, flush: true);

      final installer = DataPackInstaller(
        catalogDirectory: catalogDirectory,
        userDatabase: userDatabase,
      );

      final installFuture = installer.installFromCompressedFile(
        pack: _pack(
          version: '18',
          sha256: sha256.convert(compressedBytes).toString(),
          sqliteSha256: sha256.convert(sqliteBytes).toString(),
          sizeBytes: compressedBytes.length,
        ),
        compressedFile: compressedFile,
      );
      final cleanFuture = installer.cleanStalePartials();
      final results = await Future.wait<Object?>([installFuture, cleanFuture]);

      final installResult = results.first! as DataPackInstallResult;
      expect(installResult.status, DataPackInstallStatus.installed);
      expect(
        await File('${catalogDirectory.path}/capital-v18.sqlite').exists(),
        isTrue,
      );

      // 유사 prefix(`capital-v2-v1.sqlite`)와 protectedVersion('005', '2026.10.1') 보존
      final unrelatedPack = File(
        '${catalogDirectory.path}/capital-v2-v1.sqlite',
      );
      final protectedZeroPadded = File(
        '${catalogDirectory.path}/capital-v005.sqlite',
      );
      final protectedDotted = File(
        '${catalogDirectory.path}/capital-v2026.10.1.sqlite',
      );
      final obsoletePack = File('${catalogDirectory.path}/capital-v1.sqlite');
      await unrelatedPack.writeAsString('other-pack');
      await protectedZeroPadded.writeAsString('protected-zero');
      await protectedDotted.writeAsString('protected-dotted');
      await obsoletePack.writeAsString('obsolete');

      await installer.pruneObsoletePacks(
        'capital',
        keepVersionCount: 1,
        protectedVersions: const {'005', '2026.10.1'},
      );

      expect(await unrelatedPack.exists(), isTrue);
      expect(await protectedZeroPadded.exists(), isTrue);
      expect(await protectedDotted.exists(), isTrue);
      expect(await obsoletePack.exists(), isFalse);
    },
  );

  test(
    'installer는 깨진 installing journal을 삭제하고 version 비교 규칙을 일관되게 적용한다',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'easysubway-datapack-corrupt-journal-versions-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final userDatabase = user_db.UserDatabase.memory();
      addTearDown(userDatabase.close);
      final catalogDirectory = Directory('${directory.path}/catalog');
      await catalogDirectory.create(recursive: true);

      final brokenJournal = File(
        '${catalogDirectory.path}/current.json.installing',
      );
      await brokenJournal.writeAsString('{broken-json', flush: true);

      final installer = DataPackInstaller(
        catalogDirectory: catalogDirectory,
        userDatabase: userDatabase,
      );
      await installer.recoverInstallJournal();

      expect(await brokenJournal.exists(), isFalse);
      expect(
        await File('${catalogDirectory.path}/current.json').exists(),
        isFalse,
      );

      // 영숫자 suffix 비교(_compareVersionStrings 문자열 세그먼트 비교) 검증
      final alphaA = File('${catalogDirectory.path}/capital-v1.0_a.sqlite');
      final alphaB = File('${catalogDirectory.path}/capital-v1.0_b.sqlite');
      await alphaA.writeAsString('a');
      await alphaB.writeAsString('b');
      await installer.pruneObsoletePacks(
        'capital',
        keepVersionCount: 1,
        protectedVersions: const {},
      );
      expect(await alphaB.exists(), isTrue);
      expect(await alphaA.exists(), isFalse);
      await alphaB.delete();

      // 수치 동치 버전('1.0' vs '1.0.0') 타이브레이크 정렬 검증
      final shortVer = File('${catalogDirectory.path}/capital-v1.0.sqlite');
      final paddedVer = File('${catalogDirectory.path}/capital-v1.0.0.sqlite');
      await shortVer.writeAsString('short');
      await paddedVer.writeAsString('padded');
      await installer.pruneObsoletePacks(
        'capital',
        keepVersionCount: 1,
        protectedVersions: const {},
      );
      expect(await paddedVer.exists(), isTrue);
      expect(await shortVer.exists(), isFalse);
    },
  );
}

class _InstalledFixture {
  const _InstalledFixture({
    required this.installer,
    required this.userDatabase,
    required this.pack,
    required this.sqliteSha256,
  });

  final DataPackInstaller installer;
  final user_db.UserDatabase userDatabase;
  final File pack;
  final String sqliteSha256;
}

Future<_InstalledFixture> _installedFixture(String prefix) async {
  final directory = await Directory.systemTemp.createTemp(
    'easysubway-datapack-$prefix',
  );
  addTearDown(() => directory.delete(recursive: true));
  final userDatabase = user_db.UserDatabase.memory();
  addTearDown(userDatabase.close);
  final catalogDirectory = Directory('${directory.path}/catalog');
  final sqliteBytes = await _validCatalogSqliteBytes(directory);
  final compressedBytes = gzip.encode(sqliteBytes);
  final installer = DataPackInstaller(
    catalogDirectory: catalogDirectory,
    userDatabase: userDatabase,
  );
  final result = await installer.install(
    pack: _pack(
      version: '18',
      sha256: sha256.convert(compressedBytes).toString(),
      sqliteSha256: sha256.convert(sqliteBytes).toString(),
      sizeBytes: compressedBytes.length,
    ),
    compressedBytes: compressedBytes,
  );
  expect(result.status, DataPackInstallStatus.installed);
  return _InstalledFixture(
    installer: installer,
    userDatabase: userDatabase,
    pack: File('${catalogDirectory.path}/capital-v18.sqlite'),
    sqliteSha256: sha256.convert(sqliteBytes).toString(),
  );
}

DataPackManifestEntry _pack({
  required String version,
  required String sha256,
  required String sqliteSha256,
  required int? sizeBytes,
  String schemaVersion = '1',
  List<String> requiredTables = const [
    'catalog_metadata',
    'stations',
    'station_lines',
  ],
  Map<String, int> minimumTableRows = const {'stations': 2},
}) {
  return DataPackManifestEntry(
    id: 'capital',
    version: version,
    url: Uri.parse('capital-v$version.sqlite.gz'),
    compressedSha256: sha256,
    sqliteSha256: sqliteSha256,
    sizeBytes: sizeBytes,
    artifactKind: DataPackArtifactKind.fixture,
    signature: const DataPackSignature(
      algorithm: 'sha256-pack-manifest-v1',
      value: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    ),
    sourceInventory: [
      DataPackSourceInventoryEntry(
        id: 'fixture-capital-catalog',
        owner: '테스트',
        url: Uri.parse('https://example.invalid/fixture'),
        license: 'fixture-only',
        licenseStatus: 'fixture-only',
        redistributionAllowed: false,
        updateFrequency: 'manual',
        updatedAt: '2026-06-19T00:00:00.000Z',
        fields: ['stations'],
      ),
    ],
    regionalQualityMetrics: const RegionalQualityMetrics(
      stationCount: 2,
      facilityCoverageRatio: 0.5,
      edgeCount: 2,
      unknownAccessibilityRatio: 0,
    ),
    representativeRouteRegressions: const [],
    representativeRouteRegressionSignature: const DataPackSignature(
      algorithm: 'sha256-route-regression-v1',
      value: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
    ),
    schemaVersion: schemaVersion,
    requiredTables: requiredTables,
    minimumTableRows: minimumTableRows,
  );
}

Future<List<int>> _validCatalogSqliteBytes(Directory directory) async {
  final file = File('${directory.path}/fixture.sqlite');
  final database = CatalogDatabase.file(file);
  await database.seedBaselineIfEmpty();
  await database.close();
  return file.readAsBytes();
}

Future<List<int>> _legacySchema1CatalogSqliteBytes(
  Directory directory, {
  int userVersion = 1,
}) async {
  final file = File('${directory.path}/legacy-v1.sqlite');
  final database = sqlite.sqlite3.open(file.path);
  try {
    database.execute('PRAGMA user_version = $userVersion');
    database.execute('''
      CREATE TABLE catalog_metadata (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        updated_at INTEGER
      )
    ''');
    database.execute('''
      CREATE TABLE stations (
        id TEXT PRIMARY KEY,
        name_ko TEXT NOT NULL,
        name_en TEXT NOT NULL DEFAULT '',
        latitude REAL NOT NULL DEFAULT 0,
        longitude REAL NOT NULL DEFAULT 0,
        region TEXT NOT NULL DEFAULT 'capital',
        updated_at INTEGER
      )
    ''');
    database.execute('''
      CREATE TABLE station_lines (
        station_id TEXT NOT NULL,
        line_id TEXT NOT NULL,
        line_sequence INTEGER NOT NULL DEFAULT 0,
        station_number TEXT NOT NULL DEFAULT '',
        PRIMARY KEY (station_id, line_id)
      )
    ''');
    database.execute("""
      INSERT INTO catalog_metadata (key, value, updated_at)
      VALUES ('schemaVersion', '1', 1781827200)
    """);
    database.execute("""
      INSERT INTO stations (id, name_ko, name_en, latitude, longitude, region, updated_at)
      VALUES
        ('station-sangnoksu', '상록수', 'Sangnoksu', 37.3028, 126.8664, 'capital', 1781827200),
        ('station-sadang', '사당', 'Sadang', 37.4766, 126.9816, 'capital', 1781827200)
    """);
  } finally {
    database.close();
  }
  return file.readAsBytes();
}

Future<List<int>> _validRealtimeMappingCatalogSqliteBytes(
  Directory directory,
) async {
  final file = File('${directory.path}/fixture-v2.sqlite');
  final database = CatalogDatabase.file(file);
  await database.seedBaselineIfEmpty();
  await database.customStatement(
    "UPDATE catalog_metadata SET value = '2' WHERE key = 'schemaVersion'",
  );
  await database.customStatement("""
    INSERT INTO realtime_provider_line_mappings (
      provider_id,
      provider_line_id,
      line_id,
      source_id,
      supports_arrivals,
      supports_train_positions,
      mapping_confidence
    ) VALUES (
      'seoul-topis',
      '1004',
      'seoul-4',
      'seoul-topis-realtime-station-arrival',
      1,
      1,
      'OFFICIAL'
    )
    """);
  await database.customStatement("""
    INSERT INTO realtime_provider_station_mappings (
      provider_id,
      provider_line_id,
      provider_station_id,
      station_id,
      line_id,
      source_id,
      query_name,
      supports_arrivals,
      supports_train_positions,
      mapping_confidence
    ) VALUES (
      'seoul-topis',
      '1004',
      '1004000448',
      'station-sangnoksu',
      'seoul-4',
      'seoul-topis-realtime-station-arrival',
      '상록수',
      1,
      1,
      'OFFICIAL'
    )
    """);
  await database.close();
  return file.readAsBytes();
}

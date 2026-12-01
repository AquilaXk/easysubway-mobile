import 'package:drift/drift.dart';

import 'catalog_database.dart';

extension CanonicalStationIdQuery on CatalogDatabase {
  Future<String?> findCanonicalStationId(String stationId) async {
    final direct = await customSelect(
      'SELECT id AS station_id FROM stations WHERE id = ? LIMIT 1',
      variables: [Variable.withString(stationId)],
      readsFrom: {stations},
    ).get();
    if (direct.isNotEmpty) {
      return direct.single.read<String>('station_id');
    }
    if (!stationId.startsWith('station-')) {
      return null;
    }
    final aliasRows = await customSelect(
      '''
      SELECT sa.station_id
      FROM station_aliases sa
      JOIN stations s ON s.id = sa.station_id
      WHERE sa.alias = ?
      LIMIT 2
      ''',
      variables: [Variable.withString(stationId)],
      readsFrom: {stations, stationAliases},
    ).get();
    return aliasRows.length == 1
        ? aliasRows.single.read<String>('station_id')
        : null;
  }

  Future<Set<String>> findCanonicalStationIds(
    Iterable<String> stationIds,
  ) async {
    final distinctIds = <String>{
      for (final id in stationIds)
        if (id.isNotEmpty) id,
    }.toList(growable: false);
    if (distinctIds.isEmpty) {
      return const <String>{};
    }

    const chunkSize = 500;
    final resolved = <String>{};
    final directMatches = <String>{};

    for (var start = 0; start < distinctIds.length; start += chunkSize) {
      final chunk = distinctIds.sublist(
        start,
        start + chunkSize > distinctIds.length
            ? distinctIds.length
            : start + chunkSize,
      );
      final placeholders = List.filled(chunk.length, '?').join(',');
      final rows = await customSelect(
        'SELECT id AS station_id FROM stations WHERE id IN ($placeholders)',
        variables: [for (final id in chunk) Variable.withString(id)],
        readsFrom: {stations},
      ).get();
      for (final row in rows) {
        final id = row.read<String>('station_id');
        directMatches.add(id);
        resolved.add(id);
      }
    }

    final aliasCandidates = [
      for (final id in distinctIds)
        if (!directMatches.contains(id) && id.startsWith('station-')) id,
    ];
    if (aliasCandidates.isEmpty) {
      return resolved;
    }

    final targetsByAlias = <String, Set<String>>{};
    for (var start = 0; start < aliasCandidates.length; start += chunkSize) {
      final chunk = aliasCandidates.sublist(
        start,
        start + chunkSize > aliasCandidates.length
            ? aliasCandidates.length
            : start + chunkSize,
      );
      final placeholders = List.filled(chunk.length, '?').join(',');
      final aliasRows = await customSelect(
        '''
        SELECT sa.alias, sa.station_id
        FROM station_aliases sa
        JOIN stations s ON s.id = sa.station_id
        WHERE sa.alias IN ($placeholders)
        ''',
        variables: [for (final alias in chunk) Variable.withString(alias)],
        readsFrom: {stations, stationAliases},
      ).get();
      for (final row in aliasRows) {
        final alias = row.read<String>('alias');
        final targetId = row.read<String>('station_id');
        targetsByAlias.putIfAbsent(alias, () => <String>{}).add(targetId);
      }
    }
    for (final targets in targetsByAlias.values) {
      if (targets.length == 1) {
        resolved.add(targets.single);
      }
    }
    return resolved;
  }

  Future<String> resolveCanonicalStationId(String stationId) async {
    return await findCanonicalStationId(stationId) ?? stationId;
  }
}

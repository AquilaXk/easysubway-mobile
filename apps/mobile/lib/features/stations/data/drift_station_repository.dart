import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../../core/database/catalog/canonical_station_id.dart';
import '../../../core/database/catalog/catalog_database.dart';
import '../../../core/perf/easy_subway_perf.dart';
import '../../network_map/domain/network_map_models.dart';
import '../domain/station_line.dart';
import '../domain/station_models.dart';
import '../domain/station_repositories.dart';
import 'station_search_index.dart';

class DriftStationRepository
    implements
        StationSearchRepository,
        StationSearchCache,
        StationLineFilterRepository,
        NetworkMapRepository {
  DriftStationRepository({required this.database});

  /// 짧은 검색어가 전 역을 펼치면 목록·배지 빌드가 메인 스레드를 막는다.
  static const _maxSearchResults = 40;

  final CatalogDatabase database;
  Future<List<_LocalStationSummary>>? _stationSummaryCache;
  Future<StationSearchIndex>? _searchIndexFuture;
  Map<String, _LocalStationSummary>? _stationByIdCache;
  final Map<String, bool> _tableExistsCache = <String, bool>{};

  void invalidateStationSummaryCache() {
    _stationSummaryCache = null;
    _searchIndexFuture = null;
    _stationByIdCache = null;
    _tableExistsCache.clear();
  }

  @override
  Future<void> warmSearchCache() async {
    await _ensureSearchIndex();
  }

  @override
  Future<List<StationSearchResult>> searchStations(
    String query, {
    String? region,
  }) {
    return _rankSearchStations(query, region: region);
  }

  /// [region]/[lineId]는 상한 적용 전에 거른다. 완전일치(rank 0)는 상한에
  /// 잘리지 않게 해 동명·정확 질의 누락을 막는다.
  ///
  /// 초성·이름 prefix는 정렬 term 인덱스로 후보를 좁히고, 포함(substring)
  /// 매칭은 기존과 동일한 선형 fallback으로 의미를 보존한다.
  Future<List<StationSearchResult>> _rankSearchStations(
    String query, {
    String? region,
    String? lineId,
  }) {
    return easySubwayPerfTimeAsync('station_search.rank', () async {
      final trimmedQuery = query.trim();
      if (trimmedQuery.isEmpty) {
        return const [];
      }

      final normalizedQuery = _normalize(trimmedQuery);
      if (normalizedQuery.isEmpty) {
        return const [];
      }
      final regionFilter = region?.trim() ?? '';
      final lineFilter = lineId?.trim() ?? '';

      final stations = await _listStationSummaries();
      final index = await _ensureSearchIndex(stations);
      final byId = _stationByIdCache ??= {
        for (final station in stations) station.id: station,
      };

      final candidateIds = <String>{};
      if (_isHangulJamoOnly(normalizedQuery)) {
        index.collectChosungPrefixInto(
          _chosungKey(normalizedQuery),
          candidateIds,
        );
      } else {
        index.collectNamePrefixInto(normalizedQuery, candidateIds);
        final queryBloom = computeSearchBloom64(normalizedQuery);
        // substring(rank 2) 보존: prefix에 없는 역만 2-gram Bloom 서명 대조 후 포함 여부를 검사한다.
        for (final station in stations) {
          if (candidateIds.contains(station.id)) {
            continue;
          }
          if (regionFilter.isNotEmpty &&
              !stationBelongsToRegion(station.region, regionFilter)) {
            continue;
          }
          if (lineFilter.isNotEmpty &&
              !station.lines.any((line) => line.id == lineFilter)) {
            continue;
          }
          // 64-bit 2-gram Bloom 필터로 불일치 역을 즉시 기각
          if ((station.bloom64 & queryBloom) != queryBloom) {
            continue;
          }
          if (station.hasNormalizedContains(normalizedQuery)) {
            candidateIds.add(station.id);
          }
        }
      }

      final ranked = <({_LocalStationSummary station, int rank})>[];
      for (final stationId in candidateIds) {
        final station = byId[stationId];
        if (station == null) {
          continue;
        }
        if (regionFilter.isNotEmpty &&
            !stationBelongsToRegion(station.region, regionFilter)) {
          continue;
        }
        if (lineFilter.isNotEmpty &&
            !station.lines.any((line) => line.id == lineFilter)) {
          continue;
        }
        final rank = station.matchRank(normalizedQuery);
        if (rank == null) {
          continue;
        }
        ranked.add((station: station, rank: rank));
      }
      ranked.sort((a, b) {
        final byRank = a.rank.compareTo(b.rank);
        if (byRank != 0) {
          return byRank;
        }
        return a.station.nameKo.compareTo(b.station.nameKo);
      });
      var exactCount = 0;
      while (exactCount < ranked.length && ranked[exactCount].rank == 0) {
        exactCount++;
      }
      final limit = math.min(
        ranked.length,
        math.max(_maxSearchResults, exactCount),
      );
      return [
        for (var i = 0; i < limit; i++) ranked[i].station.toSearchResult(),
      ];
    });
  }

  Future<StationSearchIndex> _ensureSearchIndex([
    List<_LocalStationSummary>? preloaded,
  ]) async {
    final existing = _searchIndexFuture;
    if (existing != null) {
      try {
        return await existing;
      } catch (error, stackTrace) {
        // 실패한 Future는 영구 캐시하지 않고 재시도한다.
        easySubwayPerfLog(
          'station_search_index warm retry after failure: $error\n$stackTrace',
        );
        if (identical(_searchIndexFuture, existing)) {
          _searchIndexFuture = null;
        }
      }
    }

    final future = _buildSearchIndex(preloaded);
    _searchIndexFuture = future;
    try {
      return await future;
    } catch (error, stackTrace) {
      if (identical(_searchIndexFuture, future)) {
        _searchIndexFuture = null;
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  Future<StationSearchIndex> _buildSearchIndex(
    List<_LocalStationSummary>? preloaded,
  ) async {
    final stations = preloaded ?? await _listStationSummaries();
    for (final station in stations) {
      station.primeSearchTerms();
    }
    return easySubwayPerfTimeSync('station_search_index.build', () {
      return StationSearchIndex.build([
        for (final station in stations) station.toIndexRow(),
      ]);
    });
  }

  @override
  Future<List<StationSearchResult>> searchStationsOnLine(
    String query,
    String lineId, {
    String? region,
  }) {
    return _rankSearchStations(query, region: region, lineId: lineId);
  }

  @override
  Future<List<SubwayLineOption>> listLines() async {
    final rows = await database.customSelect('''
          SELECT id, name_ko, color
          FROM lines
          ORDER BY name_ko
          ''').get();

    return rows
        .map(
          (row) => SubwayLineOption(
            id: row.read<String>('id'),
            name: row.read<String>('name_ko'),
            color: row.read<String>('color'),
            region: _lineRegion(row.read<String>('name_ko')),
            lineCode: _lineCode(row.read<String>('name_ko')),
            active: true,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<StationSearchResult>> searchNearbyStations(
    CurrentLocation location, {
    int radiusMeters = 2000,
    int limit = 10,
  }) async {
    if (limit <= 0 || radiusMeters <= 0) {
      return const [];
    }

    final latDelta = radiusMeters / 111000.0;
    final latRad = _degreesToRadians(location.latitude);
    final cosLat = math.cos(latRad).abs();
    final lonDelta = cosLat > 0.01
        ? radiusMeters / (111000.0 * cosLat)
        : radiusMeters / 50000.0;
    final minLat = location.latitude - latDelta;
    final maxLat = location.latitude + latDelta;
    final minLon = location.longitude - lonDelta;
    final maxLon = location.longitude + lonDelta;

    final stations = await _listStationSummaries();
    final nearby =
        stations
            .map((station) {
              final latitude = station.latitude;
              final longitude = station.longitude;
              if (latitude == null || longitude == null) {
                return null;
              }
              if (latitude < minLat ||
                  latitude > maxLat ||
                  longitude < minLon ||
                  longitude > maxLon) {
                return null;
              }
              final distanceMeters = _distanceMeters(
                fromLatitude: location.latitude,
                fromLongitude: location.longitude,
                toLatitude: latitude,
                toLongitude: longitude,
              );
              if (distanceMeters > radiusMeters) {
                return null;
              }
              return MapEntry(station, distanceMeters);
            })
            .whereType<MapEntry<_LocalStationSummary, int>>()
            .toList()
          ..sort((a, b) => a.value.compareTo(b.value));

    return nearby
        .take(limit)
        .map((entry) => entry.key.toSearchResult(distanceMeters: entry.value))
        .toList(growable: false);
  }

  @override
  Future<StationDetail> getStationDetail(String stationId) async {
    final summary = await _getStationSummary(stationId);
    if (summary == null) {
      throw const StationSearchException('역 정보를 불러오지 못했어요.');
    }

    return StationDetail(
      id: summary.id,
      nameKo: summary.nameKo,
      nameEn: summary.nameEn,
      nameSub: summary.nameSub,
      region: summary.region,
      latitude: summary.latitude,
      longitude: summary.longitude,
      dataQualityLevel: summary.dataQualityLevel,
      dataSourceType: summary.dataSourceType,
      lastVerifiedAt: summary.lastVerifiedAt,
      lines: List.unmodifiable(summary.lines),
      confirmedAbsentFacilityTypes: await _confirmedAbsentFacilityTypes(
        summary.id,
      ),
      contacts: await _stationContacts(summary.id),
    );
  }

  Future<List<StationContact>> _stationContacts(String stationId) async {
    if (!await _hasTable('station_contacts')) {
      return const [];
    }
    final rows = await database
        .customSelect(
          '''
          SELECT
            sc.line_id,
            COALESCE(l.name_ko, '') AS line_name,
            sc.phone
          FROM station_contacts sc
          LEFT JOIN lines l ON l.id = sc.line_id
          LEFT JOIN station_lines sl
            ON sl.station_id = sc.station_id
           AND sl.line_id = sc.line_id
          WHERE sc.station_id = ?
            AND TRIM(sc.phone) <> ''
          ORDER BY sl.line_sequence IS NULL, sl.line_sequence, sc.line_id
          ''',
          variables: [Variable.withString(stationId)],
        )
        .get();
    return List.unmodifiable(
      rows.map(
        (row) => StationContact(
          lineId: row.read<String>('line_id').trim(),
          lineName: row.read<String>('line_name').trim(),
          phone: row.read<String>('phone').trim(),
        ),
      ),
    );
  }

  Future<bool> _hasTable(String tableName) async {
    final cached = _tableExistsCache[tableName];
    if (cached != null) {
      return cached;
    }
    final rows = await database
        .customSelect(
          '''
          SELECT 1
          FROM sqlite_master
          WHERE type = 'table' AND name = ?
          LIMIT 1
          ''',
          variables: [Variable.withString(tableName)],
        )
        .get();
    final exists = rows.isNotEmpty;
    _tableExistsCache[tableName] = exists;
    return exists;
  }

  /// 노선 하나라도 증거가 없거나 있다고 하면 그 유형은 역 단위로 없음이 아니다.
  Future<Set<String>> _confirmedAbsentFacilityTypes(String stationId) async {
    final rows = await database
        .customSelect(
          '''
          SELECT e.facility_type
          FROM station_lines sl
          JOIN station_facility_evidence e
            ON e.station_id = sl.station_id
           AND e.line_id = sl.line_id
           AND e.evidence_kind = 'NOT_EXISTS'
          WHERE sl.station_id = ?
          GROUP BY e.facility_type
          HAVING COUNT(*) = (
            SELECT COUNT(*) FROM station_lines WHERE station_id = ?
          )
          ''',
          variables: [
            Variable.withString(stationId),
            Variable.withString(stationId),
          ],
        )
        .get();
    return Set.unmodifiable(
      rows.map((row) => row.read<String>('facility_type')),
    );
  }

  @override
  Future<List<StationExitInfo>> listStationExits(String stationId) async {
    stationId = await database.resolveCanonicalStationId(stationId);
    final stationVariable = Variable.withString(stationId);
    final rows = await database
        .customSelect(
          '''
          WITH latest_exit_quality AS (
            SELECT
              q.target_id,
              q.quality_level,
              q.checked_at,
              ROW_NUMBER() OVER (
                PARTITION BY q.target_id
                ORDER BY q.checked_at IS NULL, q.checked_at DESC, q.id DESC
              ) AS rn
            FROM data_quality_records q
            JOIN station_exits se ON se.id = q.target_id
            WHERE se.station_id = ?
              AND UPPER(q.target_type) = 'STATION_EXIT'
          ),
          connected_elevator_exits AS (
            SELECT DISTINCT f.exit_id
            FROM facilities f
            JOIN station_exits se ON se.id = f.exit_id
            WHERE se.station_id = ?
              AND UPPER(f.type) = 'ELEVATOR'
              AND UPPER(COALESCE(f.installation_status, '')) <> 'NOT_INSTALLED'
              AND UPPER(COALESCE(f.status, '')) <> 'NOT_INSTALLED'
          )
          SELECT
            e.id,
            e.station_id,
            e.exit_number,
            e.description,
            e.latitude,
            e.longitude,
            e.data_source_type,
            CAST(e.last_verified_at AS INTEGER) AS exit_last_verified_at,
            q.quality_level AS field_quality_level,
            q.checked_at AS field_checked_at_value,
            CASE
              WHEN e.has_elevator_connection = 1 OR ce.exit_id IS NOT NULL
              THEN 1
              ELSE 0
            END AS has_elevator_connection
          FROM station_exits e
          LEFT JOIN latest_exit_quality q
            ON q.target_id = e.id AND q.rn = 1
          LEFT JOIN connected_elevator_exits ce
            ON ce.exit_id = e.id
          WHERE e.station_id = ?
          ORDER BY CAST(e.exit_number AS INTEGER), e.exit_number
          ''',
          variables: [stationVariable, stationVariable, stationVariable],
        )
        .get();

    return rows
        .map((row) {
          final exitNumber = row.read<String>('exit_number');
          final fieldQualityLevel = row.read<String?>('field_quality_level');
          final fieldCheckedAt = row.read<int?>('field_checked_at_value');
          return StationExitInfo(
            id: row.read<String>('id'),
            stationId: row.read<String>('station_id'),
            exitNumber: exitNumber,
            name: '$exitNumber번 출구',
            description: row.read<String?>('description') ?? '',
            latitude: row.read<double?>('latitude'),
            longitude: row.read<double?>('longitude'),
            hasElevatorConnection:
                row.read<int>('has_elevator_connection') == 1,
            hasStairOnlyPath: StairOnlyPathStatus.unknown,
            dataConfidence: _fieldValidationConfidence(
              fieldQualityLevel,
              fieldCheckedAt,
            ),
            dataSourceType: row.read<String>('data_source_type'),
            fieldValidationStatus: _fieldValidationStatus(
              fieldQualityLevel,
              fieldCheckedAt,
            ),
            lastVerifiedAt: _dateLabelFromEpoch(
              row.read<int?>('exit_last_verified_at'),
            ),
          );
        })
        .toList(growable: false);
  }

  @override
  Future<List<StationFacilityInfo>> listStationFacilities(
    String stationId,
  ) async {
    stationId = await database.resolveCanonicalStationId(stationId);
    final stationVariable = Variable.withString(stationId);
    final rows = await database
        .customSelect(
          '''
          WITH latest_facility_quality AS (
            SELECT
              q.target_id,
              q.quality_level,
              q.checked_at,
              ROW_NUMBER() OVER (
                PARTITION BY q.target_id
                ORDER BY q.checked_at IS NULL, q.checked_at DESC, q.id DESC
              ) AS rn
            FROM data_quality_records q
            JOIN facilities sf ON sf.id = q.target_id
            WHERE sf.station_id = ?
              AND UPPER(q.target_type) = 'FACILITY'
          )
          SELECT
            f.id,
            f.station_id,
            f.exit_id,
            f.type,
            f.name,
            f.status,
            f.floor_from,
            f.floor_to,
            f.description,
            s.data_source_type,
            CAST(s.last_verified_at AS INTEGER) AS last_verified_at_value,
            q.quality_level AS field_quality_level,
            q.checked_at AS field_checked_at_value
          FROM facilities f
          JOIN stations s ON s.id = f.station_id
          LEFT JOIN latest_facility_quality q
            ON q.target_id = f.id AND q.rn = 1
          WHERE f.station_id = ?
            AND UPPER(COALESCE(f.installation_status, '')) <> 'NOT_INSTALLED'
            AND UPPER(COALESCE(f.status, '')) <> 'NOT_INSTALLED'
          ORDER BY f.type, f.name
          ''',
          variables: [stationVariable, stationVariable],
        )
        .get();

    return rows
        .map((row) {
          final fieldQualityLevel = row.read<String?>('field_quality_level');
          final fieldCheckedAt = row.read<int?>('field_checked_at_value');
          return StationFacilityInfo(
            id: row.read<String>('id'),
            stationId: row.read<String>('station_id'),
            exitId: row.read<String?>('exit_id') ?? '',
            type: row.read<String?>('type') ?? '',
            name: row.read<String?>('name') ?? '',
            floorFrom: row.read<String?>('floor_from') ?? '',
            floorTo: row.read<String?>('floor_to') ?? '',
            description: row.read<String?>('description') ?? '',
            status: row.read<String?>('status') ?? '',
            dataConfidence: _fieldValidationConfidence(
              fieldQualityLevel,
              fieldCheckedAt,
            ),
            dataSourceType: row.read<String?>('data_source_type') ?? '',
            lastUpdatedAt: _dateLabelFromEpoch(
              fieldCheckedAt ?? row.read<int?>('last_verified_at_value'),
            ),
            fieldValidationStatus: _fieldValidationStatus(
              fieldQualityLevel,
              fieldCheckedAt,
            ),
          );
        })
        .toList(growable: false);
  }

  @override
  Future<NetworkMapData> getNetworkMap({String? region, String? lineId}) async {
    final selectedRegion = await _selectedNetworkMapRegion(region);
    final lineRows = await database
        .customSelect(
          '''
          SELECT DISTINCT l.id, l.name_ko, l.color, COALESCE(rmp.region, s.region, '') AS region
          FROM lines l
          JOIN station_lines sl ON sl.line_id = l.id
          JOIN stations s ON s.id = sl.station_id
          JOIN route_map_positions rmp
            ON rmp.station_id = sl.station_id
           AND rmp.line_id = sl.line_id
          WHERE COALESCE(rmp.region, s.region, '') = ?
          ORDER BY l.name_ko
          ''',
          variables: [Variable.withString(selectedRegion)],
        )
        .get();
    final lines = lineRows
        .map(
          (row) => NetworkMapLine(
            id: row.read<String>('id'),
            name: row.read<String>('name_ko'),
            color: row.read<String>('color'),
            region: row.read<String>('region'),
          ),
        )
        .toList(growable: false);
    final requestedLineId = lineId?.trim();
    final hasLineFilter = requestedLineId != null && requestedLineId.isNotEmpty;
    final selectedLineIds = hasLineFilter
        ? {
            for (final line in lines)
              if (line.id == requestedLineId) line.id,
          }
        : {for (final line in lines) line.id};

    final stations = <NetworkMapStation>[];
    final stationLineMemberships = <NetworkMapStationLineMembership>[];
    if (!hasLineFilter || selectedLineIds.isNotEmpty) {
      final stationRows = await database
          .customSelect(
            '''
            SELECT
              s.id,
              s.name_ko,
              s.name_en,
              s.region,
              sl.line_id,
              sl.station_code,
              sl.line_sequence,
              rmp.x,
              rmp.y,
              rmp.label_dx,
              rmp.label_dy,
              rmp.label_polygon,
              rmp.up_path,
              rmp.down_path,
              rmp.source_id
            FROM route_map_positions rmp
            JOIN station_lines sl
              ON sl.station_id = rmp.station_id
             AND sl.line_id = rmp.line_id
            JOIN stations s ON s.id = rmp.station_id
            WHERE rmp.region = ?${hasLineFilter ? ' AND sl.line_id = ?' : ''}
            ORDER BY sl.line_id, sl.line_sequence
            ''',
            variables: [
              Variable.withString(selectedRegion),
              if (hasLineFilter) Variable.withString(requestedLineId),
            ],
          )
          .get();
      for (final row in stationRows) {
        final stationId = row.read<String>('id');
        final rowLineId = row.read<String>('line_id');
        if (!hasLineFilter) {
          stationLineMemberships.add(
            NetworkMapStationLineMembership(
              stationId: stationId,
              lineId: rowLineId,
            ),
          );
          if (!selectedLineIds.contains(rowLineId)) {
            continue;
          }
        }
        final labelPolygon = row.read<String>('label_polygon');
        stations.add(
          NetworkMapStation(
            id: stationId,
            nameKo: row.read<String>('name_ko'),
            nameEn: row.read<String>('name_en'),
            region: row.read<String>('region'),
            lineId: rowLineId,
            stationCode: row.read<String>('station_code'),
            sequence: row.read<int>('line_sequence'),
            position: NetworkMapPosition(
              x: (row.data['x'] as num).round(),
              y: (row.data['y'] as num).round(),
              labelDx: row.read<int>('label_dx'),
              labelDy: row.read<int>('label_dy'),
              labelPolygon: labelPolygon,
              upPath: row.read<String>('up_path'),
              downPath: row.read<String>('down_path'),
              sourceId: row.read<String>('source_id'),
              parsedLabelPolygon: parseRouteMapLabelPolygonData(labelPolygon),
            ),
          ),
        );
      }
    }
    if (hasLineFilter) {
      stationLineMemberships.addAll(
        await _networkMapStationLineMemberships(selectedRegion),
      );
    }
    return NetworkMapData(
      regions: await _networkMapRegions(),
      selectedRegion: selectedRegion,
      lines: lines,
      stations: List<NetworkMapStation>.unmodifiable(stations),
      edges: await _networkMapRideEdges(
        stations: stations,
        selectedLineIds: selectedLineIds,
        filterLineId: hasLineFilter ? requestedLineId : null,
      ),
      positionSources: await _networkMapPositionSources(selectedRegion),
      stationLineMemberships:
          List<NetworkMapStationLineMembership>.unmodifiable(
            stationLineMemberships,
          ),
      lineTracks: await _networkMapLineTracks(
        selectedRegion,
        selectedLineIds,
        filterLineId: hasLineFilter ? requestedLineId : null,
      ),
    );
  }

  Future<List<NetworkMapStationLineMembership>>
  _networkMapStationLineMemberships(String region) async {
    final rows = await database
        .customSelect(
          '''
          SELECT rmp.station_id AS id, sl.line_id
          FROM route_map_positions rmp
          JOIN station_lines sl
            ON sl.station_id = rmp.station_id
           AND sl.line_id = rmp.line_id
          WHERE rmp.region = ?
          ORDER BY sl.line_id, sl.line_sequence
          ''',
          variables: [Variable.withString(region)],
        )
        .get();
    return [
      for (final row in rows)
        NetworkMapStationLineMembership(
          stationId: row.read<String>('id'),
          lineId: row.read<String>('line_id'),
        ),
    ];
  }

  /// route_map_line_tracks에서 노선별 track path를 track_index 순으로 로드한다(#1638).
  /// 선택 노선 필터를 반영하고, 구팩(테이블 없음)은 빈 목록을 반환한다.
  Future<List<NetworkMapLineTrack>> _networkMapLineTracks(
    String region,
    Set<String> selectedLineIds, {
    String? filterLineId,
  }) async {
    if (selectedLineIds.isEmpty) {
      return const [];
    }
    final hasLineFilter = filterLineId != null && filterLineId.isNotEmpty;
    final rows = await database
        .customSelect(
          '''
          SELECT line_id, path
          FROM route_map_line_tracks
          WHERE region = ?${hasLineFilter ? ' AND line_id = ?' : ''}
          ORDER BY line_id, track_index
          ''',
          variables: [
            Variable.withString(region),
            if (hasLineFilter) Variable.withString(filterLineId),
          ],
        )
        .get();
    final pathsByLine = <String, List<String>>{};
    for (final row in rows) {
      final lineId = row.read<String>('line_id');
      if (!selectedLineIds.contains(lineId)) {
        continue;
      }
      pathsByLine
          .putIfAbsent(lineId, () => <String>[])
          .add(row.read<String>('path'));
    }
    return [
      for (final entry in pathsByLine.entries)
        NetworkMapLineTrack(lineId: entry.key, paths: entry.value),
    ];
  }

  Future<String> _selectedNetworkMapRegion(String? requestedRegion) async {
    final trimmedRegion = requestedRegion?.trim();
    if (trimmedRegion != null && trimmedRegion.isNotEmpty) {
      return _storedNetworkMapRegion(trimmedRegion);
    }
    final rows = await database.customSelect('''
      SELECT DISTINCT region
      FROM route_map_positions
      WHERE region <> ''
      ORDER BY CASE region WHEN '전국' THEN 0 WHEN '수도권' THEN 1 ELSE 2 END, region
      LIMIT 1
      ''').get();
    if (rows.isEmpty) {
      return '수도권';
    }
    return rows.single.read<String>('region');
  }

  Future<List<NetworkMapRegion>> _networkMapRegions() async {
    final rows = await database.customSelect('''
      SELECT DISTINCT region
      FROM route_map_positions
      WHERE region <> ''
      ORDER BY CASE region WHEN '전국' THEN 0 WHEN '수도권' THEN 1 ELSE 2 END, region
      ''').get();
    return rows
        .map((row) => NetworkMapRegion(name: row.read<String>('region')))
        .toList(growable: false);
  }

  Future<List<NetworkMapPositionSource>> _networkMapPositionSources(
    String region,
  ) async {
    final rows = await database
        .customSelect(
          '''
          SELECT source_id, source_name, license_status
          FROM route_map_positions
          WHERE region = ?
          GROUP BY source_id, source_name, license_status
          ORDER BY source_id
          ''',
          variables: [Variable.withString(region)],
        )
        .get();
    return rows
        .map(
          (row) => NetworkMapPositionSource(
            id: row.read<String>('source_id'),
            name: row.read<String>('source_name'),
            licenseStatus: row.read<String>('license_status'),
          ),
        )
        .toList(growable: false);
  }

  /// 패널 앞·뒤 역은 `line_sequence` 체인/좌표 휴리스틱이 아니라
  /// 카탈로그 `network_edges` LOCAL SUBWAY RIDE만 쓴다.
  Future<List<NetworkMapEdge>> _networkMapRideEdges({
    required List<NetworkMapStation> stations,
    required Set<String> selectedLineIds,
    String? filterLineId,
  }) async {
    if (stations.isEmpty || selectedLineIds.isEmpty) {
      return const [];
    }
    final hasLineFilter = filterLineId != null && filterLineId.isNotEmpty;
    final stationKeys = {
      for (final station in stations) _mapStationKey(station),
    };
    final rows = <QueryRow>[];
    if (hasLineFilter) {
      final filteredFromNodes = [
        for (final key in stationKeys)
          if (_lineIdFromNetworkNode(key) == filterLineId) key,
      ];
      if (filteredFromNodes.isEmpty) {
        return const [];
      }
      const chunkSize = 500;
      for (
        var start = 0;
        start < filteredFromNodes.length;
        start += chunkSize
      ) {
        final chunk = filteredFromNodes.sublist(
          start,
          math.min(start + chunkSize, filteredFromNodes.length),
        );
        final placeholders = List.filled(chunk.length, '?').join(',');
        final chunkRows = await database
            .customSelect(
              '''
          SELECT
            id,
            from_node_id,
            to_node_id,
            accessibility_status,
            reliability_score
          FROM network_edges
          WHERE from_node_id IN ($placeholders)
            AND edge_type = 'RIDE'
            AND UPPER(COALESCE(service_class, 'SUBWAY')) = 'SUBWAY'
            AND UPPER(COALESCE(NULLIF(service_pattern, ''), 'LOCAL')) = 'LOCAL'
          ''',
              variables: [
                for (final nodeId in chunk) Variable.withString(nodeId),
              ],
            )
            .get();
        rows.addAll(chunkRows);
      }
    } else {
      rows.addAll(
        await database.customSelect('''
          SELECT
            id,
            from_node_id,
            to_node_id,
            accessibility_status,
            reliability_score
          FROM network_edges
          WHERE edge_type = 'RIDE'
            AND UPPER(COALESCE(service_class, 'SUBWAY')) = 'SUBWAY'
            AND UPPER(COALESCE(NULLIF(service_pattern, ''), 'LOCAL')) = 'LOCAL'
          ''').get(),
      );
    }
    final edges = <NetworkMapEdge>[];
    for (final row in rows) {
      final fromNodeId = row.read<String>('from_node_id');
      final toNodeId = row.read<String>('to_node_id');
      final fromLineId = _lineIdFromNetworkNode(fromNodeId);
      final toLineId = _lineIdFromNetworkNode(toNodeId);
      if (fromLineId == null ||
          toLineId == null ||
          fromLineId != toLineId ||
          !selectedLineIds.contains(fromLineId)) {
        continue;
      }
      if (!stationKeys.contains(fromNodeId) ||
          !stationKeys.contains(toNodeId)) {
        continue;
      }
      edges.add(
        NetworkMapEdge(
          id: row.read<String>('id'),
          lineId: fromLineId,
          fromStationId: fromNodeId,
          toStationId: toNodeId,
          accessibilityStatus:
              row.read<String?>('accessibility_status') ?? 'UNKNOWN',
          reliabilityScore: row.read<int?>('reliability_score') ?? 100,
        ),
      );
    }
    return edges;
  }

  Future<_LocalStationSummary?> _getStationSummary(String stationId) async {
    final summaries = await _listStationSummaries(stationId: stationId);
    return summaries.isEmpty ? null : summaries.single;
  }

  Future<List<_LocalStationSummary>> _listStationSummaries({
    String? stationId,
  }) async {
    if (stationId == null) {
      return _stationSummaryCache ??= _readStationSummaries();
    }

    stationId = await database.resolveCanonicalStationId(stationId);
    final cached = _stationSummaryCache;
    if (cached != null) {
      final cachedStations = await cached;
      final byId = _stationByIdCache ??= {
        for (final summary in cachedStations) summary.id: summary,
      };
      final match = byId[stationId];
      return match == null ? const [] : [match];
    }

    return _readStationSummaries(stationId: stationId);
  }

  Future<List<_LocalStationSummary>> _readStationSummaries({
    String? stationId,
  }) async {
    final stationFilter = stationId == null ? '' : 'WHERE s.id = ?';
    final rows = await database
        .customSelect(
          '''
          SELECT
            s.id,
            s.name_ko,
            s.name_en,
            s.name_sub,
            s.region,
            s.latitude,
            s.longitude,
            s.data_quality_level,
            s.data_source_type,
            CAST(s.last_verified_at AS INTEGER) AS last_verified_at_value,
            l.id AS line_id,
            l.name_ko AS line_name,
            l.color AS line_color,
            sl.station_code
          FROM stations s
          LEFT JOIN station_lines sl ON sl.station_id = s.id
          LEFT JOIN lines l ON l.id = sl.line_id
          $stationFilter
          ORDER BY s.name_ko, sl.line_sequence
          ''',
          variables: [if (stationId != null) Variable.withString(stationId)],
        )
        .get();

    final summaries = <String, _LocalStationSummary>{};
    for (final row in rows) {
      final stationId = row.read<String>('id');
      final summary = summaries.putIfAbsent(
        stationId,
        () => _LocalStationSummary(
          id: stationId,
          nameKo: row.read<String>('name_ko'),
          nameEn: row.read<String?>('name_en') ?? '',
          nameSub: row.read<String?>('name_sub') ?? '',
          region: row.read<String>('region'),
          latitude: row.read<double?>('latitude'),
          longitude: row.read<double?>('longitude'),
          dataQualityLevel: row.read<String>('data_quality_level'),
          dataSourceType: row.read<String?>('data_source_type') ?? '',
          lastVerifiedAt: _dateLabelFromEpoch(
            row.read<int?>('last_verified_at_value'),
          ),
          lines: [],
        ),
      );

      final lineId = row.read<String?>('line_id');
      if (lineId != null) {
        summary.lines.add(
          StationSearchLine(
            id: lineId,
            name: row.read<String>('line_name'),
            color: row.read<String>('line_color'),
            stationCode: row.read<String>('station_code'),
          ),
        );
      }
    }

    return summaries.values.toList(growable: false);
  }
}

String _mapStationKey(NetworkMapStation station) =>
    '${station.id}:${station.lineId}';

String? _lineIdFromNetworkNode(String nodeId) {
  final separator = nodeId.indexOf(':');
  if (separator <= 0 || separator >= nodeId.length - 1) {
    return null;
  }
  return nodeId.substring(separator + 1);
}

class _LocalStationSummary {
  _LocalStationSummary({
    required this.id,
    required this.nameKo,
    required this.nameEn,
    required this.nameSub,
    required this.region,
    required this.latitude,
    required this.longitude,
    required this.dataQualityLevel,
    required this.dataSourceType,
    required this.lastVerifiedAt,
    required this.lines,
  });

  final String id;
  final String nameKo;
  final String nameEn;
  final String nameSub;
  final String region;
  final double? latitude;
  final double? longitude;
  final String dataQualityLevel;
  final String dataSourceType;
  final String lastVerifiedAt;
  final List<StationSearchLine> lines;

  List<String>? _normalizedTermsCache;
  List<String>? _chosungTermsCache;
  int? _bloom64Cache;

  /// 검색은 역 이름만 본다(한글명·영문명·부역명).
  List<String> get _normalizedTerms {
    return _normalizedTermsCache ??= [
      nameKo,
      '$nameKo역',
      nameEn,
      if (nameSub.isNotEmpty) nameSub,
    ].map(_normalize).where((term) => term.isNotEmpty).toList(growable: false);
  }

  /// 정규화 term의 초성 키. 키입력마다 `_chosungKey`를 다시 돌리지 않는다.
  List<String> get _chosungTerms {
    return _chosungTermsCache ??= _normalizedTerms
        .map(_chosungKey)
        .where((key) => key.isNotEmpty)
        .toList(growable: false);
  }

  /// 64-bit 2-gram Bloom 서명 캐시.
  int get bloom64 {
    if (_bloom64Cache != null) return _bloom64Cache!;
    var mask = 0;
    for (final term in _normalizedTerms) {
      mask |= computeSearchBloom64(term);
    }
    return _bloom64Cache = mask;
  }

  void primeSearchTerms() {
    _normalizedTerms;
    _chosungTerms;
    bloom64;
  }

  StationSearchIndexStationRow toIndexRow() {
    final korean = <String>[
      _normalize(nameKo),
      _normalize('$nameKo역'),
    ].where((term) => term.isNotEmpty).toList(growable: false);
    final english = <String>[
      _normalize(nameEn),
    ].where((term) => term.isNotEmpty).toList(growable: false);
    final subname = <String>[
      if (nameSub.isNotEmpty) _normalize(nameSub),
    ].where((term) => term.isNotEmpty).toList(growable: false);
    return StationSearchIndexStationRow(
      stationId: id,
      koreanTerms: korean,
      englishTerms: english,
      subnameTerms: subname,
      chosungTerms: _chosungTerms,
    );
  }

  /// substring fallback용. chosung·rank 계산 없이 정규화 term 포함만 본다.
  bool hasNormalizedContains(String normalizedQuery) {
    if (normalizedQuery.isEmpty) {
      return false;
    }
    for (final term in _normalizedTerms) {
      if (term.contains(normalizedQuery)) {
        return true;
      }
    }
    return false;
  }

  bool matches(String query) {
    final normalizedQuery = _normalize(query);
    if (normalizedQuery.isEmpty) {
      return false;
    }
    return matchRank(normalizedQuery) != null;
  }

  /// 낮을수록 우선. 0=완전일치, 1=접두, 2=포함. 미매칭은 null.
  /// 초성 질의(`ㅅ`, `ㅅㅂ`)는 역명 초성 접두/완전일치로 매칭한다.
  int? matchRank(String normalizedQuery) {
    var best = 3;
    var matched = false;
    for (final term in _normalizedTerms) {
      if (term == normalizedQuery) {
        return 0;
      }
      if (term.startsWith(normalizedQuery)) {
        matched = true;
        if (best > 1) {
          best = 1;
        }
      } else if (term.contains(normalizedQuery)) {
        matched = true;
        if (best > 2) {
          best = 2;
        }
      }
    }
    if (matched) {
      return best;
    }
    final queryChosung = _chosungKey(normalizedQuery);
    if (queryChosung.isEmpty || !_isHangulJamoOnly(normalizedQuery)) {
      return null;
    }
    for (final termChosung in _chosungTerms) {
      if (termChosung == queryChosung) {
        return 0;
      }
      if (termChosung.startsWith(queryChosung)) {
        matched = true;
        if (best > 1) {
          best = 1;
        }
      }
    }
    return matched ? best : null;
  }

  StationSearchResult toSearchResult({int? distanceMeters}) {
    return StationSearchResult(
      id: id,
      nameKo: nameKo,
      nameEn: nameEn,
      nameSub: nameSub,
      region: region,
      dataQualityLevel: dataQualityLevel,
      dataSourceType: dataSourceType,
      lastVerifiedAt: lastVerifiedAt,
      distanceMeters: distanceMeters,
      lines: List.unmodifiable(lines),
    );
  }
}

final _whitespacePattern = RegExp(r'\s+');

/// 음절 초성 인덱스(0–18) → 호환 자모.
const _hangulChoseongCompat = <String>[
  'ㄱ',
  'ㄲ',
  'ㄴ',
  'ㄷ',
  'ㄸ',
  'ㄹ',
  'ㅁ',
  'ㅂ',
  'ㅃ',
  'ㅅ',
  'ㅆ',
  'ㅇ',
  'ㅈ',
  'ㅉ',
  'ㅊ',
  'ㅋ',
  'ㅌ',
  'ㅍ',
  'ㅎ',
];

String _normalize(String value) {
  return value.toLowerCase().replaceAll(_whitespacePattern, '').trim();
}

bool _isHangulJamoRune(int rune) {
  return (rune >= 0x3131 && rune <= 0x318E) ||
      (rune >= 0x1100 && rune <= 0x11FF) ||
      (rune >= 0xA960 && rune <= 0xA97F) ||
      (rune >= 0xD7B0 && rune <= 0xD7FF);
}

bool _isHangulJamoOnly(String value) {
  if (value.isEmpty) {
    return false;
  }
  return value.runes.every(_isHangulJamoRune);
}

/// 음절·자모를 호환 초성 문자열로 펼친다. 영문 등은 건너뛴다.
String _chosungKey(String value) {
  final buffer = StringBuffer();
  for (final rune in value.runes) {
    if (rune >= 0xAC00 && rune <= 0xD7A3) {
      buffer.write(_hangulChoseongCompat[(rune - 0xAC00) ~/ 588]);
      continue;
    }
    // 호환 자모 초성만 유지(중·종성은 초성 질의에 쓰지 않음).
    if (rune >= 0x3131 && rune <= 0x314E) {
      buffer.write(String.fromCharCode(rune));
      continue;
    }
    // 현대 초성 jamo (U+1100–U+1112)
    if (rune >= 0x1100 && rune <= 0x1112) {
      buffer.write(_hangulChoseongCompat[rune - 0x1100]);
    }
  }
  return buffer.toString();
}

String _lineSearchName(String lineName) {
  return lineName.replaceAll('수도권 ', '').replaceAll('광역 ', '').trim();
}

final _numberedLinePattern = RegExp(r'(\d+)\s*호선');

String _lineCode(String lineName) {
  final numberedLine = _numberedLinePattern.firstMatch(lineName);
  if (numberedLine != null) {
    return numberedLine.group(1) ?? '';
  }
  return _lineSearchName(lineName).replaceAll('선', '');
}

String _lineRegion(String lineName) {
  for (final region in const ['수도권', '부산', '대구', '대전', '광주']) {
    if (lineName.startsWith(region)) {
      return region;
    }
  }
  return '수도권';
}

String _dateLabelFromEpoch(int? value) {
  if (value == null) {
    return '';
  }
  final utc = switch (value.abs()) {
    < 10000000000 => DateTime.fromMillisecondsSinceEpoch(
      value * 1000,
      isUtc: true,
    ),
    > 100000000000000 => DateTime.fromMicrosecondsSinceEpoch(
      value,
      isUtc: true,
    ),
    _ => DateTime.fromMillisecondsSinceEpoch(value, isUtc: true),
  };
  return _dateLabel(utc);
}

String _dateLabel(DateTime value) {
  final utc = value.toUtc();
  return '${utc.year.toString().padLeft(4, '0')}-'
      '${utc.month.toString().padLeft(2, '0')}-'
      '${utc.day.toString().padLeft(2, '0')}';
}

String _fieldValidationStatus(String? qualityLevel, int? checkedAt) {
  final normalizedLevel = qualityLevel?.trim().toUpperCase();
  return switch (normalizedLevel) {
    'FIELD_VERIFIED' when checkedAt != null => 'VERIFIED',
    'FIELD_STALE' => 'STALE',
    'FIELD_UNKNOWN' => 'UNKNOWN',
    _ => 'UNKNOWN',
  };
}

String _fieldValidationConfidence(String? qualityLevel, int? checkedAt) {
  final normalizedLevel = qualityLevel?.trim().toUpperCase();
  return switch (normalizedLevel) {
    'FIELD_VERIFIED' when checkedAt != null => 'HIGH',
    'FIELD_STALE' || 'FIELD_UNKNOWN' => 'LOW',
    _ => 'LOW',
  };
}

int _distanceMeters({
  required double fromLatitude,
  required double fromLongitude,
  required double toLatitude,
  required double toLongitude,
}) {
  const earthRadiusMeters = 6371000.0;
  final fromLatRad = _degreesToRadians(fromLatitude);
  final toLatRad = _degreesToRadians(toLatitude);
  final deltaLat = _degreesToRadians(toLatitude - fromLatitude);
  final deltaLon = _degreesToRadians(toLongitude - fromLongitude);

  final haversine =
      math.sin(deltaLat / 2) * math.sin(deltaLat / 2) +
      math.cos(fromLatRad) *
          math.cos(toLatRad) *
          math.sin(deltaLon / 2) *
          math.sin(deltaLon / 2);
  return (earthRadiusMeters *
          2 *
          math.atan2(math.sqrt(haversine), math.sqrt(1 - haversine)))
      .round();
}

double _degreesToRadians(double degrees) {
  return degrees * math.pi / 180;
}

String _storedNetworkMapRegion(String region) {
  return switch (region) {
    '부산' => '부산권',
    '광주' => '광주권',
    '대구' => '대구권',
    '대전' => '대전권',
    _ => region,
  };
}

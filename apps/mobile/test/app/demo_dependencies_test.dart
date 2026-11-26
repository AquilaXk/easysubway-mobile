import 'package:easysubway_mobile/app/demo_dependencies.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('demo 즐겨찾기 역 repository는 고정 fixture와 no-op 변경 계약을 유지한다', () async {
    const repository = DemoFavoriteStationRepository();

    final stations = await repository.listFavoriteStations();
    expect(stations, hasLength(1));
    final station = stations.single;
    expect(station.userId, 'demo-user');
    expect(station.stationId, 'station-seoul');
    expect(station.nameKo, '서울역');
    expect(station.nameEn, 'Seoul Station');
    expect(station.region, '수도권');
    expect(station.dataQualityLevel, 'LEVEL_1');
    expect(station.dataSourceType, 'OFFICIAL_FILE');
    expect(station.lastVerifiedAt, '2026-06-13');
    expect(station.addedAt, '2026-06-13T10:00:00');
    expect(station.lines, hasLength(1));
    expect(station.lines.single.id, 'seoul-1');
    expect(station.lines.single.name, '수도권 1호선');
    expect(station.lines.single.color, '#0052A4');
    expect(station.lines.single.stationCode, '133');

    expect(
      (await repository.saveFavoriteStation('ignored')).stationId,
      'station-seoul',
    );
    await repository.removeFavoriteStation('station-seoul');
    expect(await repository.listFavoriteStations(), hasLength(1));
  });

  test('demo 즐겨찾기 시설 repository는 고정 fixture와 no-op 변경 계약을 유지한다', () async {
    const repository = DemoFavoriteFacilityRepository();

    final facilities = await repository.listFavoriteFacilities();
    expect(facilities, hasLength(1));
    final facility = facilities.single;
    expect(facility.userId, 'demo-user');
    expect(facility.facilityId, 'facility-seoul-elevator-3');
    expect(facility.stationId, 'station-seoul');
    expect(facility.stationNameKo, '서울역');
    expect(facility.stationNameEn, 'Seoul Station');
    expect(facility.exitId, 'exit-seoul-3');
    expect(facility.type, 'ELEVATOR');
    expect(facility.name, '3번 출구 엘리베이터');
    expect(facility.floorFrom, '1F');
    expect(facility.floorTo, 'B1');
    expect(facility.description, '3번 출구 앞');
    expect(facility.status, 'NEEDS_CHECK');
    expect(facility.dataConfidence, 'HIGH');
    expect(facility.dataSourceType, 'OFFICIAL_FILE');
    expect(facility.fieldValidationStatus, 'UNKNOWN');
    expect(facility.lastUpdatedAt, '2026-06-12');
    expect(facility.addedAt, '2026-06-14T10:00:00');

    expect(
      (await repository.saveFavoriteFacility('ignored')).facilityId,
      'facility-seoul-elevator-3',
    );
    await repository.removeFavoriteFacility('facility-seoul-elevator-3');
    expect(await repository.listFavoriteFacilities(), hasLength(1));
  });

  test('demo 즐겨찾기 경로 repository는 고정 fixture와 no-op 변경 계약을 유지한다', () async {
    const repository = DemoFavoriteRouteRepository();

    final routes = await repository.listFavoriteRoutes();
    expect(routes, hasLength(1));
    final route = routes.single;
    expect(route.userId, 'demo-user');
    expect(route.favoriteRouteId, 'route-1');
    expect(route.routeSearchId, 'route-1');
    expect(route.originStationId, 'station-seoul');
    expect(route.originStationName, '서울역');
    expect(route.destinationStationId, 'station-gangnam');
    expect(route.destinationStationName, '강남');
    expect(route.mobilityType, 'SENIOR');
    expect(route.status, 'FOUND');
    expect(route.lineId, 'seoul-1');
    expect(route.lineName, '수도권 1호선');
    expect(route.score, 92);
    expect(route.routeCreatedAt, '2026-06-13T09:00:00');
    expect(route.addedAt, '2026-06-14T10:00:00');

    await repository.removeFavoriteRoute('route-1');
    expect(await repository.listFavoriteRoutes(), hasLength(1));
  });

  test('demo 검색 기록은 최신순과 중복 제거 및 삭제 계약을 유지한다', () async {
    final repository = DemoSearchHistoryRepository();

    expect(await repository.listRecentQueries(), ['서울역', '강남']);
    await repository.recordSearch(' 강남 ', region: '수도권');
    expect(await repository.listRecentQueries(), ['강남', '서울역']);
    await repository.recordSearch('  ');
    expect(await repository.listRecentQueries(), ['강남', '서울역']);
    await repository.recordSearch('잠실', region: '수도권');
    expect(await repository.listRecentQueries(), ['잠실', '강남', '서울역']);
    await repository.removeSearch(' 강남 ', region: '수도권');
    expect(await repository.listRecentQueries(), ['잠실', '서울역']);
    await repository.clearSearches();
    expect(await repository.listRecentQueries(), isEmpty);
  });
}

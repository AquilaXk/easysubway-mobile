import 'dart:ui' show Tristate;

import 'package:easysubway_mobile/core/external/kakao_map_launcher.dart';
import 'package:easysubway_mobile/features/journey/presentation/journey_search_screen.dart';
import 'package:easysubway_mobile/features/network_map/data/network_map_owner_labels_cache.dart';
import 'package:easysubway_mobile/features/network_map/data/network_map_owner_nodes_cache.dart';
import 'package:easysubway_mobile/features/network_map/domain/network_map_models.dart';
import 'package:easysubway_mobile/features/network_map/presentation/network_map_chrome_controls.dart';
import 'package:easysubway_mobile/features/route_draft/domain/route_draft.dart';
import 'package:easysubway_mobile/features/stations/application/station_detail_controller.dart';
import 'package:easysubway_mobile/features/stations/domain/station_line.dart';
import 'package:easysubway_mobile/features/stations/domain/station_models.dart';
import 'package:easysubway_mobile/features/stations/domain/station_repositories.dart';
import 'package:easysubway_mobile/features/stations/presentation/station_detail_body.dart';
import 'package:easysubway_mobile/features/stations/presentation/station_timetable_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/core_screen_sweep_fixtures.dart';
import '../../support/core_screen_sweep_screens.dart';
import '../../support/full_tap_target_guideline.dart';
import '../../support/ios_text_scale.dart';
import '../../support/journey_result_fixture.dart';

class _TestTimetableRepository implements StationTimetableRepository {
  @override
  Future<StationTimetable> loadStationTimetable({
    required String stationId,
    required String lineId,
    required StationTimetableDayType dayType,
    required DateTime referenceDate,
  }) async {
    return StationTimetable(
      stationId: stationId,
      lineId: lineId,
      dayType: dayType,
      directions: const [
        StationTimetableDirection(
          name: '인천공항2터미널·서울역 방면',
          departures: [
            StationTimetableDeparture(
              directionName: '인천공항2터미널·서울역 방면',
              seconds: 6 * 3600 + 10 * 60,
              destination: '인천공항2터미널',
              servicePattern: 'EXPRESS',
            ),
            StationTimetableDeparture(
              directionName: '인천공항2터미널·서울역 방면',
              seconds: 7 * 3600 + 25 * 60,
              destination: '김포공항',
            ),
          ],
        ),
        StationTimetableDirection(
          name: '청량리·덕소 방면',
          departures: [
            StationTimetableDeparture(
              directionName: '청량리·덕소 방면',
              seconds: 6 * 3600 + 15 * 60,
              destination: '팔당',
            ),
          ],
        ),
      ],
    );
  }

  @override
  Future<StationTimetable> loadStationTimetableForDate({
    required String stationId,
    required String lineId,
    required DateTime date,
  }) => loadStationTimetable(
    stationId: stationId,
    lineId: lineId,
    dayType: StationTimetableDayType.weekday,
    referenceDate: date,
  );

  @override
  Future<StationTimetable> loadNextStationTimetable({
    required String stationId,
    required String lineId,
    required DateTime asOf,
    int horizonDays = 1,
  }) => loadStationTimetableForDate(
    stationId: stationId,
    lineId: lineId,
    date: asOf,
  );
}

Future<void> _pumpAt2x(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, widget) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(2.0),
          padding: const EdgeInsets.only(top: 24),
        ),
        child: widget!,
      ),
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}

void _expectMinTouchTarget(WidgetTester tester, Finder finder, String label) {
  expect(finder, findsOneWidget, reason: '$label 존재');
  final size = tester.getSize(finder);
  expect(size.width, greaterThanOrEqualTo(48.0), reason: '$label 최소 폭 48dp');
  expect(size.height, greaterThanOrEqualTo(48.0), reason: '$label 최소 높이 48dp');
}

void main() {
  testWidgets('역 시간표는 2.0x 글자 확대에서 overflow 없이 48dp 터치 영역과 Semantics를 유지한다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await _pumpAt2x(
        tester,
        StationTimetableScreen(
          stationId: 'station-gongdeok',
          stationName: '디지털미디어시티',
          lines: const [
            StationSearchLine(
              id: 'gyeongui',
              name: '경의·중앙선',
              color: '#77C4A3',
              stationCode: 'K316',
            ),
            StationSearchLine(
              id: 'arex',
              name: '공항철도',
              color: '#0090D2',
              stationCode: 'A04',
            ),
          ],
          repository: _TestTimetableRepository(),
          now: DateTime(2026, 8, 12, 6, 0),
        ),
      );

      expect(tester.takeException(), isNull);
      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('stationTimetableDay-weekday')),
        '평일 탭',
      );
      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('stationTimetableDay-saturday')),
        '토요일 탭',
      );
      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('stationTimetableDay-sundayHoliday')),
        '공휴일 탭',
      );
      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('stationTimetableDirection-인천공항2터미널·서울역 방면')),
        '방면 칩',
      );
      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('stationTimetableLine-gyeongui')),
        '노선 칩',
      );
      _expectMinTouchTarget(tester, find.bySemanticsLabel('5시'), '5시 알약 버튼');
      _expectMinTouchTarget(tester, find.bySemanticsLabel('7시'), '7시 알약 버튼');

      final weekdaySemantics = tester
          .getSemantics(find.bySemanticsLabel('평일'))
          .getSemanticsData();
      expect(weekdaySemantics.flagsCollection.isButton, isTrue);
      expect(weekdaySemantics.flagsCollection.isSelected, Tristate.isTrue);

      final sevenSemantics = tester
          .getSemantics(find.bySemanticsLabel('7시'))
          .getSemanticsData();
      expect(sevenSemantics.flagsCollection.isButton, isTrue);
      expect(sevenSemantics.flagsCollection.isSelected, Tristate.isFalse);

      await tester.tap(find.bySemanticsLabel('7시'));
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('7시'))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        Tristate.isTrue,
      );

      final firstLastRect2x = tester.getRect(
        find.byKey(const Key('stationTimetableFilter-첫·막차')),
      );
      final expressRect2x = tester.getRect(
        find.byKey(const Key('stationTimetableFilter-급행')),
      );
      expect(firstLastRect2x.center.dy, closeTo(expressRect2x.center.dy, 1.0));
      expect(expressRect2x.left, greaterThan(firstLastRect2x.right));
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('역 시간표 1.0x에서는 요일 탭과 필터 칩이 한 줄에 가로로 놓인다', (tester) async {
    tester.view.physicalSize = const Size(412, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: StationTimetableScreen(
          stationId: 'station-gangnam',
          stationName: '강남',
          lines: const [
            StationSearchLine(
              id: 'seoul-2',
              name: '2호선',
              color: '#00A84D',
              stationCode: '222',
            ),
          ],
          repository: _TestTimetableRepository(),
          now: DateTime(2026, 8, 12, 6, 0),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final weekdayRect = tester.getRect(
      find.byKey(const Key('stationTimetableDay-weekday')),
    );
    final firstLastRect = tester.getRect(
      find.byKey(const Key('stationTimetableFilter-첫·막차')),
    );
    final expressRect = tester.getRect(
      find.byKey(const Key('stationTimetableFilter-급행')),
    );
    expect(firstLastRect.center.dy, closeTo(weekdayRect.center.dy, 4.0));
    expect(expressRect.center.dy, closeTo(firstLastRect.center.dy, 1.0));
    expect(expressRect.left, greaterThan(firstLastRect.right));
  });

  testWidgets('경로 탐색 화면은 2.0x 글자 확대 360dp 폭에서 overflow 없이 48dp 터치 영역을 지킨다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await _pumpAt2x(
        tester,
        JourneySearchScreen(
          repository: FixtureJourneyRepository(),
          attestor: const FixtureIntegrityAttestor(),
          draft: RouteDraft(
            origin: const RouteDraftStation(
              id: fixtureOriginStationId,
              nameKo: '강남',
            ),
            destination: const RouteDraftStation(
              id: fixtureDestinationStationId,
              nameKo: '양재',
            ),
            lastModifiedAt: DateTime.utc(2026, 8, 12),
          ),
          mobilityType: 'STANDARD',
          onShellBackToHome: () {},
          journeyNow: () => DateTime.utc(2026, 8, 12),
        ),
      );
      expect(tester.takeException(), isNull);

      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('walking-pace-slow')),
        '느린 걸음 칩',
      );
      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('journey-departure-bar-time')),
        '출발 시각 버튼',
      );
      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('journey-departure-bar-next')),
        '다음열차 버튼',
      );

      await tester.tap(find.byKey(const Key('journey-search-submit-button')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      _expectMinTouchTarget(
        tester,
        find.byKey(const Key('journey-last-train-tab')),
        '막차 탭',
      );
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('역 상세 하단 액션바는 2.0x 글자 확대 360dp 폭에서 overflow 없이 48dp 터치 영역을 지킨다', (
    tester,
  ) async {
    await _pumpAt2x(
      tester,
      Scaffold(
        body: StationDetailBody(
          state: const StationDetailState(
            status: StationDetailStatus.success,
            detail: StationDetail(
              id: 'station-seoul',
              nameKo: '서울역',
              nameEn: 'Seoul Station',
              region: '수도권',
              dataQualityLevel: 'LEVEL_1',
              lastVerifiedAt: '2026-09-27',
              latitude: 37.5547,
              longitude: 126.9707,
              lines: [
                StationSearchLine(
                  id: 'seoul-1',
                  name: '수도권 1호선',
                  color: '#0052A4',
                  stationCode: '133',
                ),
              ],
            ),
            exits: [],
            facilities: [],
          ),
          onRetryRealtime: () {},
          onOpenFacilityReport: (_) async {},
          mapLauncher: const UrlLauncherKakaoMapLauncher(),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    _expectMinTouchTarget(
      tester,
      find.byKey(const Key('stationDetailSetOriginButton')),
      '출발 버튼',
    );
    _expectMinTouchTarget(
      tester,
      find.byKey(const Key('stationDetailSetDestinationButton')),
      '도착 버튼',
    );
    _expectMinTouchTarget(
      tester,
      find.byKey(const Key('stationTimetableButton')),
      '전체 시간표 버튼',
    );
    _expectMinTouchTarget(
      tester,
      find.byKey(const Key('stationDetailBottomFirstLastButton')),
      '첫차·막차 버튼',
    );
  });

  testWidgets('노선도 검색창은 idle·검색 모드 모두 2.0x 글자 확대에서 overflow나 잘림이 없다', (
    tester,
  ) async {
    await _pumpAt2x(
      tester,
      Scaffold(
        body: NetworkMapTopBar(
          regions: const [NetworkMapRegion(name: '수도권')],
          selectedRegion: '수도권',
          onMenuTap: () {},
          onSearchTap: () {},
          onRegionSelected: (_) {},
          routeDraftListenable: ValueNotifier<int>(0),
          routeDraft: () => const RouteDraft.empty(),
          isWaypointRowVisible: () => false,
          onClearDraft: () {},
          onOpenWaypointSlot: () {},
          onClearOrigin: () {},
          onClearDestination: () {},
          onClearWaypoint: () {},
          onReorderDraft: (_, _) {},
          roleColorForSlot: (_) => Colors.black,
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    _expectMinTouchTarget(
      tester,
      find.byKey(const Key('networkMapRegionDropdown')),
      '지역 드롭다운',
    );
    _expectMinTouchTarget(
      tester,
      find.byKey(const Key('stationSearchButton')),
      '노선도 검색 진입 버튼',
    );
    _expectMinTouchTarget(
      tester,
      find.byKey(const Key('networkMapMenuButton')),
      '메뉴 버튼',
    );

    final hintFinder = find.text('지하철역 검색');
    expect(hintFinder, findsOneWidget);
    final hintParagraph = tester.renderObject<RenderParagraph>(hintFinder);
    expect(hintParagraph.didExceedMaxLines, isFalse);
    final buttonBoxHeight = tester
        .getSize(find.byKey(const Key('heroStationSearchButton')))
        .height;
    expect(
      hintParagraph.textSize.height,
      lessThanOrEqualTo(buttonBoxHeight + 0.01),
    );

    await _pumpAt2x(
      tester,
      Scaffold(
        body: NetworkMapChrome(
          topBar: NetworkMapTopBar(
            regions: const [NetworkMapRegion(name: '수도권')],
            selectedRegion: '수도권',
            onMenuTap: () {},
            onSearchTap: () {},
            searchMode: true,
            onSearchBack: () {},
            onRegionSelected: (_) {},
            routeDraftListenable: ValueNotifier<int>(0),
            routeDraft: () => const RouteDraft.empty(),
            isWaypointRowVisible: () => false,
            onClearDraft: () {},
            onOpenWaypointSlot: () {},
            onClearOrigin: () {},
            onClearDestination: () {},
            onClearWaypoint: () {},
            onReorderDraft: (_, _) {},
            roleColorForSlot: (_) => Colors.black,
          ),
          disruptionBanner: null,
          searchMode: true,
          searchBody: const SizedBox(
            key: Key('auditSearchBody'),
            child: Text('검색 결과 영역'),
          ),
          nearbyPanelVisible: false,
          nearbyPanelExpanded: false,
          nearbyPanel: const SizedBox(),
          nearbyLookupMessage: null,
          onCurrentLocationTap: () {},
          child: const SizedBox(),
        ),
      ),
    );
    expect(tester.takeException(), isNull);

    final searchBarBottom = tester
        .getBottomLeft(
          find.descendant(
            of: find.byKey(const Key('networkMapTopBar')),
            matching: find.byKey(const Key('networkMapTopBarDivider')),
          ),
        )
        .dy;
    final searchBodyTop = tester
        .getTopLeft(find.byKey(const Key('auditSearchBody')))
        .dy;
    expect(searchBodyTop, greaterThanOrEqualTo(searchBarBottom - 0.5));
  });

  group('핵심 6화면 실기 규격 큰 글자 스모크 회귀', () {
    const coreScreenNames = <String>[
      '홈(노선도)',
      '좌측 메뉴',
      '역 검색',
      '역 상세(출구 지도 안내)',
      '경로 결과·상세',
      '알림함',
    ];
    final coreScreens = [
      for (final name in coreScreenNames)
        sweepScreens.singleWhere((entry) => entry.name == name),
    ];

    setUp(() {
      primeNetworkMapOwnerLabelsCacheForTest(const {});
      primeNetworkMapOwnerNodesCacheForTest(const {});
    });
    tearDown(() {
      resetNetworkMapOwnerLabelsCacheForTest();
      resetNetworkMapOwnerNodesCacheForTest();
    });

    for (final profile in [
      (
        label: 'Android Pixel 7 2.0x',
        platform: TargetPlatform.android,
        physicalSize: const Size(1080, 2400),
        dpr: 2.625,
        padding: const FakeViewPadding(top: 63, bottom: 126),
        textScale: 2.0,
        guideline: androidTapTargetGuideline,
        fullGuideline: const FullTapTargetGuideline(androidMinTapTarget),
      ),
      (
        label: 'iOS iPhone 17 Pro AX5 3.12x',
        platform: TargetPlatform.iOS,
        physicalSize: const Size(1206, 2622),
        dpr: 3.0,
        padding: const FakeViewPadding(top: 177, bottom: 102),
        textScale: iosAx5TextScale,
        guideline: iOSTapTargetGuideline,
        fullGuideline: const FullTapTargetGuideline(iosMinTapTarget),
      ),
    ]) {
      for (final screen in coreScreens) {
        testWidgets(
          '${profile.label} - ${screen.name}는 탭 영역·라벨·overflow 기준을 통과한다',
          variant: TargetPlatformVariant.only(profile.platform),
          (tester) async {
            final semantics = tester.ensureSemantics();
            tester.view.devicePixelRatio = profile.dpr;
            tester.view.physicalSize = profile.physicalSize;
            tester.view.padding = profile.padding;
            tester.platformDispatcher.textScaleFactorTestValue =
                profile.textScale;
            addTearDown(() {
              tester.view.reset();
              tester.platformDispatcher.clearTextScaleFactorTestValue();
            });

            try {
              final navigatorKey = GlobalKey<NavigatorState>();
              const theme = SweepTheme.standard;
              await tester.pumpWidget(
                buildSweepApp(
                  navigatorKey: navigatorKey,
                  onboardingState: screen.onboardingState(theme),
                  stationResults: screen.stationResults,
                  inboxLoad: screen.inboxLoad,
                  realtimeRepository: SweepRealtimeRepository(),
                  onboardingStore: screen.onboardingStore,
                  dataPackUpdateStateRepository:
                      screen.dataPackUpdateStateRepository,
                ),
              );
              await tester.pumpAndSettle();
              await screen.open(
                SweepScreenContext(
                  tester: tester,
                  navigatorKey: navigatorKey,
                  theme: theme,
                  onDevice: true,
                ),
              );
              if (screen.name == '역 상세(출구 지도 안내)') {
                await scrollStationDetailTo(tester, screen.shown);
              }
              expect(screen.shown, findsOneWidget);
              if (screen.name == '경로 결과·상세') {
                final nextBox = tester.renderObject<RenderBox>(
                  find.byKey(const Key('journey-departure-bar-next')),
                );
                expect(
                  nextBox.size.height,
                  greaterThanOrEqualTo(
                    profile.platform == TargetPlatform.iOS ? 44.0 : 48.0,
                  ),
                );
              }
              await expectLater(tester, meetsGuideline(profile.guideline));
              await expectLater(tester, meetsGuideline(profile.fullGuideline));
              await expectLater(
                tester,
                meetsGuideline(labeledTapTargetGuideline),
              );
              expect(tester.takeException(), isNull);
            } finally {
              semantics.dispose();
            }
          },
        );
      }
    }
  });
}

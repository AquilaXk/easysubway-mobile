import 'dart:async';

import 'package:easysubway_mobile/accessible_design.dart';
import 'package:easysubway_mobile/app/accessibility_theme.dart';
import 'package:easysubway_mobile/app/easy_subway_family_app_bar.dart';
import 'package:easysubway_mobile/core/ui/app_svg_icon.dart';
import 'package:easysubway_mobile/features/favorites/favorite_facility.dart';
import 'package:easysubway_mobile/features/favorites/presentation/favorite_home_screen.dart';
import 'package:easysubway_mobile/features/onboarding/onboarding.dart';
import 'package:easysubway_mobile/mobile_error_reporter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

ThemeData _testAppBarBaseTheme() => ThemeData(
  appBarTheme: AppBarTheme(
    backgroundColor: EasySubwayAccessibleColors.primary,
    foregroundColor: EasySubwayAccessibleColors.onPrimary,
    iconTheme: const IconThemeData(
      color: EasySubwayAccessibleColors.onPrimary,
      size: 26,
    ),
    actionsIconTheme: const IconThemeData(
      color: EasySubwayAccessibleColors.onPrimary,
      size: 26,
    ),
    titleTextStyle: const TextStyle(
      color: EasySubwayAccessibleColors.onPrimary,
      fontSize: 21,
      fontWeight: EasySubwayFontWeight.emphasis,
      letterSpacing: -0.3,
    ),
  ),
);

void main() {
  testWidgets(
    'FavoriteHomeScreen empty state는 지하철역 검색하러 가기 CTA를 렌더링하고 탭 시 onSearchStation을 호출한다',
    (tester) async {
      var searchStationCalled = false;
      await tester.pumpWidget(
        MaterialApp(
          home: FavoriteHomeScreen(
            favoriteRepository: null,
            favoriteFacilityRepository: null,
            favoriteRouteRepository: null,
            onOpenStationDetail: (_) async {},
            onOpenFacilityReport: (_) async {},
            onOpenFavoriteRoute: (_) async {},
            onSearchStation: () => searchStationCalled = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('즐겨찾기한 항목이 없습니다.'), findsOneWidget);
      final buttonFinder = find.byKey(
        const Key('favoriteHomeSearchStationButton'),
      );
      expect(buttonFinder, findsOneWidget);
      expect(find.text('지하철역 검색하러 가기'), findsOneWidget);

      await tester.tap(buttonFinder);
      await tester.pump();

      expect(searchStationCalled, isTrue);
    },
  );

  testWidgets(
    'EasySubwayFamilyAppBar와 FavoriteHomeScreen AppBar는 고대비 모드에서 appBarTheme 색을 따르고 일반 모드에서는 primary/onPrimary를 유지한다',
    (tester) async {
      Widget wrapWithScope(Widget home, {required bool highContrast}) =>
          MaterialApp(
            theme: _testAppBarBaseTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(highContrast: highContrast),
              child: OnboardingPreferenceScope(
                preferences: OnboardingViewPreferences(
                  largeTextEnabled: false,
                  highContrastEnabled: highContrast,
                  simpleViewEnabled: false,
                ),
                child: child!,
              ),
            ),
            home: home,
          );

      // 1. EasySubwayFamilyAppBar — 고대비 모드
      await tester.pumpWidget(
        wrapWithScope(
          const Scaffold(appBar: EasySubwayFamilyAppBar(title: Text('테스트 화면'))),
          highContrast: true,
        ),
      );
      final hcFamilyBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(hcFamilyBar.backgroundColor, Colors.white);
      expect(
        hcFamilyBar.foregroundColor,
        EasySubwayAccessibleColors.highContrastText,
      );
      expect(
        hcFamilyBar.iconTheme?.color,
        EasySubwayAccessibleColors.highContrastText,
      );
      expect(
        hcFamilyBar.actionsIconTheme?.color,
        EasySubwayAccessibleColors.highContrastText,
      );
      expect(
        hcFamilyBar.titleTextStyle?.color,
        EasySubwayAccessibleColors.highContrastText,
      );
      final hcFamilyBackIcon = tester.widget<AppSvgIcon>(
        find.descendant(
          of: find.byKey(const Key('easySubwayFamilyAppBarBack')),
          matching: find.byType(AppSvgIcon),
        ),
      );
      expect(
        hcFamilyBackIcon.color,
        EasySubwayAccessibleColors.highContrastText,
      );

      // 2. EasySubwayFamilyAppBar — 일반 모드
      await tester.pumpWidget(
        wrapWithScope(
          const Scaffold(appBar: EasySubwayFamilyAppBar(title: Text('테스트 화면'))),
          highContrast: false,
        ),
      );
      final normalFamilyBar = tester.widget<AppBar>(find.byType(AppBar));
      expect(
        normalFamilyBar.backgroundColor,
        EasySubwayAccessibleColors.primary,
      );
      expect(
        normalFamilyBar.foregroundColor,
        EasySubwayAccessibleColors.onPrimary,
      );

      // 3. FavoriteHomeScreen AppBar — 고대비 모드
      await tester.pumpWidget(
        wrapWithScope(
          FavoriteHomeScreen(
            favoriteRepository: null,
            favoriteFacilityRepository: null,
            favoriteRouteRepository: null,
            onOpenStationDetail: (_) async {},
            onOpenFacilityReport: (_) async {},
            onOpenFavoriteRoute: (_) async {},
          ),
          highContrast: true,
        ),
      );
      await tester.pumpAndSettle();

      final hcFavBar = tester.widget<AppBar>(
        find.byKey(const Key('favoriteHomeAppBar')),
      );
      expect(hcFavBar.backgroundColor, Colors.white);
      expect(
        hcFavBar.foregroundColor,
        EasySubwayAccessibleColors.highContrastText,
      );
      expect(
        hcFavBar.iconTheme?.color,
        EasySubwayAccessibleColors.highContrastText,
      );
      expect(
        hcFavBar.actionsIconTheme?.color,
        EasySubwayAccessibleColors.highContrastText,
      );
      expect(
        hcFavBar.titleTextStyle?.color,
        EasySubwayAccessibleColors.highContrastText,
      );
      final hcFavTitle = tester.widget<Text>(find.text('즐겨찾기'));
      expect(
        hcFavTitle.style?.color,
        EasySubwayAccessibleColors.highContrastText,
      );
      final hcFavBackIcon = tester.widget<AppSvgIcon>(
        find.descendant(
          of: find.byKey(const Key('favoriteHomeBackButton')),
          matching: find.byType(AppSvgIcon),
        ),
      );
      expect(hcFavBackIcon.color, EasySubwayAccessibleColors.highContrastText);

      // 4. FavoriteHomeScreen AppBar — 일반 모드
      await tester.pumpWidget(
        wrapWithScope(
          FavoriteHomeScreen(
            favoriteRepository: null,
            favoriteFacilityRepository: null,
            favoriteRouteRepository: null,
            onOpenStationDetail: (_) async {},
            onOpenFacilityReport: (_) async {},
            onOpenFavoriteRoute: (_) async {},
          ),
          highContrast: false,
        ),
      );
      await tester.pumpAndSettle();

      final normalFavBar = tester.widget<AppBar>(
        find.byKey(const Key('favoriteHomeAppBar')),
      );
      expect(normalFavBar.backgroundColor, EasySubwayAccessibleColors.primary);
      expect(
        normalFavBar.foregroundColor,
        EasySubwayAccessibleColors.onPrimary,
      );
      final normalFavTitle = tester.widget<Text>(find.text('즐겨찾기'));
      expect(normalFavTitle.style?.color, EasySubwayAccessibleColors.onPrimary);
      final favTheme = Theme.of(
        tester.element(find.byKey(const Key('favoriteHomeAppBar'))),
      );
      expect(
        normalFavTitle.style?.fontFamily,
        (favTheme.appBarTheme.titleTextStyle ?? favTheme.textTheme.titleLarge)
            ?.fontFamily,
      );
    },
  );

  testWidgets(
    'FavoriteHomeScreen 시설 즐겨찾기 행은 개별 시맨틱 라벨·48dp 삭제 버튼을 제공하고 2.0x에서도 overflow 없다',
    (tester) async {
      final repo = _FakeFavoriteFacilityRepository([
        const FavoriteFacility(
          userId: 'u1',
          facilityId: 'fac-1',
          stationId: 'station-seoul',
          stationNameKo: '서울',
          stationNameEn: 'Seoul',
          exitId: 'exit-1',
          type: 'ELEVATOR',
          name: '1번 출구 엘리베이터',
          floorFrom: '1F',
          floorTo: 'B1',
          description: '1번 출구 앞',
          status: 'OPERATIONAL',
          dataConfidence: 'HIGH',
          lastUpdatedAt: '2026-09-01',
          addedAt: '2026-09-01T10:00:00',
        ),
        const FavoriteFacility(
          userId: 'u1',
          facilityId: 'fac-2',
          stationId: 'station-gangnam',
          stationNameKo: '강남',
          stationNameEn: 'Gangnam',
          exitId: 'exit-2',
          type: 'WHEELCHAIR_LIFT',
          name: '2번 출구 리프트',
          floorFrom: 'B1',
          floorTo: 'B2',
          description: '대합실 연결',
          status: 'OPERATIONAL',
          dataConfidence: 'HIGH',
          lastUpdatedAt: '2026-09-01',
          addedAt: '2026-09-01T10:05:00',
        ),
      ]);

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
            child: FavoriteHomeScreen(
              favoriteRepository: null,
              favoriteFacilityRepository: repo,
              favoriteRouteRepository: null,
              onOpenStationDetail: (_) async {},
              onOpenFacilityReport: (_) async {},
              onOpenFavoriteRoute: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final remove1 = find.byKey(
        const Key('favoriteFacilityRemoveButton-fac-1'),
      );
      final remove2 = find.byKey(
        const Key('favoriteFacilityRemoveButton-fac-2'),
      );
      final report1 = find.byKey(
        const Key('favoriteFacilityReportButton-fac-1'),
      );
      expect(remove1, findsOneWidget);
      expect(remove2, findsOneWidget);
      expect(tester.getSize(remove1).width, greaterThanOrEqualTo(48));
      expect(tester.getSize(remove1).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(report1).height, greaterThanOrEqualTo(48));

      await tester.tap(remove1);
      await tester.pumpAndSettle();

      expect(repo.removedIds, ['fac-1']);
      expect(remove1, findsNothing);
      expect(remove2, findsOneWidget);
    },
  );

  testWidgets(
    'FavoriteHomeScreen 시설 행은 320dp 1.5x에서도 액션 행을 내려 긴 시설명이 좁게 깨지지 않고 중복 삭제를 막는다',
    (tester) async {
      final removeGate = Completer<void>();
      final repo = _SlowFavoriteFacilityRepository([
        const FavoriteFacility(
          userId: 'u1',
          facilityId: 'fac-long',
          stationId: 'station-ddp',
          stationNameKo: '동대문역사문화공원',
          stationNameEn: 'DDP',
          exitId: 'exit-3',
          type: 'WHEELCHAIR_LIFT',
          name: '교통약자용 3번 출구 휠체어리프트',
          floorFrom: '1F',
          floorTo: 'B2',
          description: '',
          status: 'OPERATIONAL',
          dataConfidence: 'HIGH',
          lastUpdatedAt: '2026-09-01',
          addedAt: '2026-09-01T10:00:00',
        ),
      ], removeGate);

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(320, 760);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              textScaler: TextScaler.linear(1.5),
              highContrast: true,
            ),
            child: FavoriteHomeScreen(
              favoriteRepository: null,
              favoriteFacilityRepository: repo,
              favoriteRouteRepository: null,
              onOpenStationDetail: (_) async {},
              onOpenFacilityReport: (_) async {},
              onOpenFavoriteRoute: (_) async {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final nameRect = tester.getRect(find.text('교통약자용 3번 출구 휠체어리프트'));
      final removeFinder = find.byKey(
        const Key('favoriteFacilityRemoveButton-fac-long'),
      );
      final removeRect = tester.getRect(removeFinder);
      expect(nameRect.width, greaterThan(150));
      expect(removeRect.top, greaterThanOrEqualTo(nameRect.bottom));

      await tester.tap(removeFinder);
      await tester.pump();
      await tester.tap(removeFinder);
      await tester.pump();
      expect(repo.removeCalls, 1);

      removeGate.complete();
      await tester.pumpAndSettle();
      expect(removeFinder, findsNothing);
    },
  );

  testWidgets('FavoriteHomeScreen 시설 삭제가 실패하면 오류를 보고하고 화면 이탈 후 완료도 안전하게 처리한다', (
    tester,
  ) async {
    final throwingRepo = _ThrowingFavoriteFacilityRepository([
      const FavoriteFacility(
        userId: 'u1',
        facilityId: 'fac-err',
        stationId: 'station-gangnam',
        stationNameKo: '강남',
        stationNameEn: 'Gangnam',
        exitId: 'exit-1',
        type: 'ELEVATOR',
        name: '1번 출구 엘리베이터',
        floorFrom: 'B1',
        floorTo: '1F',
        description: '',
        status: 'OPERATIONAL',
        dataConfidence: 'HIGH',
        lastUpdatedAt: '2026-09-01',
        addedAt: '2026-09-01T10:00:00',
      ),
    ]);
    final reported = <FlutterErrorDetails>[];

    await tester.pumpWidget(
      MaterialApp(
        home: FavoriteHomeScreen(
          favoriteRepository: null,
          favoriteFacilityRepository: throwingRepo,
          favoriteRouteRepository: null,
          onOpenStationDetail: (_) async {},
          onOpenFacilityReport: (_) async {},
          onOpenFavoriteRoute: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await runWithMobileErrorReporter(
      (details) => reported.add(details),
      () async {
        await tester.tap(
          find.byKey(const Key('favoriteFacilityRemoveButton-fac-err')),
        );
        await tester.pumpAndSettle();
      },
    );

    expect(reported, hasLength(1));
    expect(reported.single.context.toString(), contains('즐겨찾기 시설 삭제'));

    final pendingGate = Completer<void>();
    final slowRepo = _SlowFavoriteFacilityRepository([
      const FavoriteFacility(
        userId: 'u1',
        facilityId: 'fac-dispose',
        stationId: 'station-gangnam',
        stationNameKo: '강남',
        stationNameEn: 'Gangnam',
        exitId: 'exit-2',
        type: 'ELEVATOR',
        name: '2번 출구 엘리베이터',
        floorFrom: 'B1',
        floorTo: '1F',
        description: '',
        status: 'OPERATIONAL',
        dataConfidence: 'HIGH',
        lastUpdatedAt: '2026-09-01',
        addedAt: '2026-09-01T10:00:00',
      ),
    ], pendingGate);

    await tester.pumpWidget(
      MaterialApp(
        home: FavoriteHomeScreen(
          key: const ValueKey('dispose-during-remove'),
          favoriteRepository: null,
          favoriteFacilityRepository: slowRepo,
          favoriteRouteRepository: null,
          onOpenStationDetail: (_) async {},
          onOpenFacilityReport: (_) async {},
          onOpenFavoriteRoute: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('favoriteFacilityRemoveButton-fac-dispose')),
    );
    await tester.pump();
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    pendingGate.complete();
    await tester.pumpAndSettle();
    expect(slowRepo.removeCalls, 1);
  });
}

class _ThrowingFavoriteFacilityRepository
    extends _FakeFavoriteFacilityRepository {
  _ThrowingFavoriteFacilityRepository(super.items);

  @override
  Future<void> removeFavoriteFacility(String facilityId) async {
    throw StateError('remove failed');
  }
}

class _SlowFavoriteFacilityRepository extends _FakeFavoriteFacilityRepository {
  _SlowFavoriteFacilityRepository(super.items, this.removeGate);

  final Completer<void> removeGate;
  int removeCalls = 0;

  @override
  Future<void> removeFavoriteFacility(String facilityId) async {
    removeCalls++;
    await removeGate.future;
    await super.removeFavoriteFacility(facilityId);
  }
}

class _FakeFavoriteFacilityRepository implements FavoriteFacilityRepository {
  _FakeFavoriteFacilityRepository(this._items);

  final List<FavoriteFacility> _items;
  final List<String> removedIds = <String>[];

  @override
  Future<List<FavoriteFacility>> listFavoriteFacilities() async =>
      List<FavoriteFacility>.unmodifiable(_items);

  @override
  Future<void> removeFavoriteFacility(String facilityId) async {
    removedIds.add(facilityId);
    _items.removeWhere((item) => item.facilityId == facilityId);
  }

  @override
  Future<FavoriteFacility> saveFavoriteFacility(String facilityId) {
    throw UnimplementedError();
  }
}

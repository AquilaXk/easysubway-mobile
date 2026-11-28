import 'package:easysubway_mobile/accessible_design.dart';
import 'package:easysubway_mobile/app/accessibility_theme.dart';
import 'package:easysubway_mobile/app/easy_subway_family_app_bar.dart';
import 'package:easysubway_mobile/core/ui/app_svg_icon.dart';
import 'package:easysubway_mobile/features/favorites/presentation/favorite_home_screen.dart';
import 'package:easysubway_mobile/features/onboarding/onboarding.dart';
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
}

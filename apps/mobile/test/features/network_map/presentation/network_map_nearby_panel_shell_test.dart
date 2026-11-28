import 'dart:io';

import 'package:easysubway_mobile/accessible_design.dart';
import 'package:easysubway_mobile/features/network_map/presentation/nearby_data_source_toggle.dart';
import 'package:easysubway_mobile/features/network_map/presentation/network_map_nearby_panel_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(NetworkMapNearbyPanelShell shell) => MaterialApp(
  home: Scaffold(body: SizedBox(width: 420, height: 720, child: shell)),
);

void main() {
  testWidgets('collapsed shell은 border·tabs·close·body를 보존하고 토글은 머리 줄에 없다', (
    tester,
  ) async {
    var closeCount = 0;
    await tester.pumpWidget(
      _host(
        NetworkMapNearbyPanelShell(
          expanded: false,
          lineTabs: const [
            SizedBox(key: Key('lineTab1'), width: 48, height: 48),
          ],
          onClose: () => closeCount += 1,
          body: const SizedBox(key: Key('nearbyBody'), height: 132),
          surfaceColor: EasySubwayAccessibleColors.surfaceDefault,
          borderColor: EasySubwayAccessibleColors.borderSubtle,
          contentPrimaryColor: EasySubwayAccessibleColors.contentPrimary,
        ),
      ),
    );

    final panel = find.byKey(const Key('networkMapNearbyStationPanel'));
    expect(panel, findsOneWidget);
    expect(
      find.byKey(const Key('networkMapNearbyStationPanelExpanded')),
      findsNothing,
    );
    final safeArea = tester.widget<SafeArea>(
      find.descendant(of: panel, matching: find.byType(SafeArea)).first,
    );
    expect(safeArea.top, isFalse);
    expect(safeArea.bottom, isTrue);
    final decoration =
        tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: panel,
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    expect(
      decoration.border,
      const Border(
        top: BorderSide(color: EasySubwayAccessibleColors.borderSubtle),
      ),
    );
    expect(find.byKey(const Key('lineTab1')), findsOneWidget);
    expect(find.byKey(const Key('nearbyBody')), findsOneWidget);
    expect(find.byType(NearbyDataSourceToggle), findsNothing);

    await tester.tap(find.byKey(const Key('networkMapNearbyPanelCloseButton')));
    expect(closeCount, 1);
  });

  testWidgets('expanded shell은 top safe-area와 detail placement를 보존한다', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        NetworkMapNearbyPanelShell(
          expanded: true,
          lineTabs: const [
            SizedBox(key: Key('lineTab1'), width: 48, height: 48),
            SizedBox(key: Key('lineTab2'), width: 48, height: 48),
          ],
          onClose: () {},
          body: const SizedBox(key: Key('nearbyBody'), height: 132),
          surfaceColor: EasySubwayAccessibleColors.surfaceDefault,
          borderColor: EasySubwayAccessibleColors.borderSubtle,
          contentPrimaryColor: EasySubwayAccessibleColors.contentPrimary,
          expandedDetail: const SizedBox(key: Key('nearbyDetail')),
        ),
      ),
    );

    final expanded = find.byKey(
      const Key('networkMapNearbyStationPanelExpanded'),
    );
    expect(expanded, findsOneWidget);
    final safeArea = tester.widget<SafeArea>(
      find.descendant(of: expanded, matching: find.byType(SafeArea)).first,
    );
    expect(safeArea.top, isTrue);
    expect(safeArea.bottom, isTrue);
    final decoration =
        tester
                .widget<DecoratedBox>(
                  find
                      .descendant(
                        of: expanded,
                        matching: find.byType(DecoratedBox),
                      )
                      .first,
                )
                .decoration
            as BoxDecoration;
    expect(decoration.border, isNull);
    expect(find.byKey(const Key('lineTab1')), findsOneWidget);
    expect(find.byKey(const Key('lineTab2')), findsOneWidget);
    expect(find.byKey(const Key('nearbyBody')), findsOneWidget);
    expect(find.byKey(const Key('nearbyDetail')), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byKey(const Key('nearbyDetail')),
        matching: find.byType(Expanded),
      ),
      findsOneWidget,
    );
  });

  test('root는 public nearby panel shell을 사용하고 private shell이 없다', () {
    final root = File('lib/app/network_map_screen.dart').readAsStringSync();
    expect(
      root,
      contains(
        "import '../features/network_map/presentation/network_map_nearby_panel_shell.dart';",
      ),
    );
    expect(root, contains('NetworkMapNearbyPanelShell('));
    expect(root, isNot(contains('class _NetworkMapNearbyStationPanel')));
  });

  testWidgets(
    '390x844 포트레이트 2.0x에서 미확장 shell 높이는 화면 높이의 45% 이하로 상한되어 본문이 스크롤된다',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: NetworkMapNearbyPanelShell(
                  expanded: false,
                  lineTabs: const [
                    SizedBox(key: Key('lineTab1'), width: 48, height: 48),
                  ],
                  onClose: () {},
                  body: const SizedBox(key: Key('tallNearbyBody'), height: 520),
                  surfaceColor: EasySubwayAccessibleColors.surfaceDefault,
                  borderColor: EasySubwayAccessibleColors.borderSubtle,
                  contentPrimaryColor:
                      EasySubwayAccessibleColors.contentPrimary,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final panelSize = tester.getSize(
        find.byKey(const Key('networkMapNearbyStationPanel')),
      );
      expect(panelSize.height, lessThanOrEqualTo(844 * 0.45 + 0.01));
      expect(
        find.descendant(
          of: find.byKey(const Key('networkMapNearbyStationPanel')),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is SingleChildScrollView &&
                widget.scrollDirection == Axis.vertical,
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}

import 'package:easysubway_mobile/accessible_design.dart';
import 'package:easysubway_mobile/core/ui/app_svg_icon.dart';
import 'package:easysubway_mobile/design_tokens.dart';
import 'package:easysubway_mobile/features/network_map/presentation/station_fan_menu_policy.dart';
import 'package:easysubway_mobile/features/network_map/presentation/station_popover_menu.dart';
import 'package:easysubway_mobile/features/route_draft/domain/route_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter_test/flutter_test.dart';

class _Calls {
  final actions = <RouteDraftSlot>[];
  var closes = 0;
  var realtime = 0;
  var timetable = 0;
}

Future<_Calls> _pump(
  WidgetTester tester, {
  double width = 232,
  double? maxHeight,
  double textScale = 1,
  bool highContrast = false,
  Set<RouteDraftSlot> selected = const {},
  Set<RouteDraftSlot> disabled = const {},
  String? stationName = '충무로역',
  bool withStationActions = true,
}) async {
  final calls = _Calls();
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(412, 800),
          textScaler: TextScaler.linear(textScale),
          highContrast: highContrast,
        ),
        child: Scaffold(
          body: Center(
            child: StationPopoverMenu(
              width: width,
              maxHeight: maxHeight,
              stationName: stationName,
              selectedSlots: selected,
              disabledSlots: disabled,
              onAction: calls.actions.add,
              onClose: () => calls.closes += 1,
              onRealtime: withStationActions ? () => calls.realtime += 1 : null,
              onTimetable: withStationActions
                  ? () => calls.timetable += 1
                  : null,
            ),
          ),
        ),
      ),
    ),
  );
  return calls;
}

void main() {
  testWidgets('윗줄은 출발·경유·도착, 아랫줄은 실시간·전체 시간표다', (tester) async {
    await _pump(tester);

    for (final label in ['출발', '경유', '도착', '실시간', '전체 시간표']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('닫기'), findsNothing);
    final top = tester.getCenter(find.text('출발')).dy;
    final bottom = tester.getCenter(find.text('실시간')).dy;
    expect(bottom, greaterThan(top));
  });

  testWidgets('출발·경유·도착 칸에 역할별 Tabler 아이콘과 색을 입히고 가로 한 줄로 배치한다', (
    tester,
  ) async {
    await _pump(tester);

    Color pinColor(String label) => tester
        .widget<AppSvgIcon>(
          find.descendant(
            of: find.ancestor(
              of: find.text(label),
              matching: find.byType(InkWell),
            ),
            matching: find.byType(AppSvgIcon),
          ),
        )
        .color!;

    expect(pinColor('출발'), EasySubwayFanMenuColors.pinEdgeDeparture);
    expect(pinColor('경유'), EasySubwayAccessibleColors.statusWarningContent);
    expect(pinColor('도착'), EasySubwayFanMenuColors.pinEdgeArrival);

    final originCenter = tester.getCenter(find.text('출발'));
    final waypointCenter = tester.getCenter(find.text('경유'));
    final destinationCenter = tester.getCenter(find.text('도착'));
    expect(waypointCenter.dy, closeTo(originCenter.dy, 0.5));
    expect(waypointCenter.dy, closeTo(destinationCenter.dy, 0.5));
    expect(originCenter.dx, lessThan(waypointCenter.dx));
    expect(waypointCenter.dx, lessThan(destinationCenter.dx));
  });

  testWidgets('각 칸을 누르면 그 동작을 부른다', (tester) async {
    final calls = await _pump(tester);

    await tester.tap(find.text('출발'));
    await tester.tap(find.text('경유'));
    await tester.tap(find.text('도착'));
    await tester.tap(find.text('실시간'));
    await tester.tap(find.text('전체 시간표'));

    expect(calls.actions, [
      RouteDraftSlot.origin,
      RouteDraftSlot.waypoint,
      RouteDraftSlot.destination,
    ]);
    expect(calls.realtime, 1);
    expect(calls.timetable, 1);
  });

  testWidgets('이미 정한 칸은 해제로 쓰고, 누르면 같은 슬롯을 보낸다', (tester) async {
    final handle = tester.ensureSemantics();
    final calls = await _pump(tester, selected: {RouteDraftSlot.origin});

    expect(find.text('출발 해제'), findsOneWidget);
    expect(find.text('출발'), findsNothing);
    expect(find.bySemanticsLabel('출발역 해제'), findsOneWidget);
    await tester.tap(find.text('출발 해제'));
    expect(calls.actions, [RouteDraftSlot.origin]);
    handle.dispose();
  });

  testWidgets('정한 슬롯이 바뀌면 같은 말풍선을 다시 그려 해제로 바꾼다', (tester) async {
    await _pump(tester);
    expect(find.text('출발'), findsOneWidget);

    await _pump(tester, selected: {RouteDraftSlot.origin});

    expect(find.text('출발 해제'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('다른 칸에 이미 있는 역의 칸은 비활성이고 누르지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    final calls = await _pump(tester, disabled: {RouteDraftSlot.destination});

    await tester.tap(find.text('도착'), warnIfMissed: false);
    expect(calls.actions, isEmpty);
    expect(
      tester.getSemantics(find.text('도착')),
      isSemantics(label: '도착역으로 설정', isEnabled: false, isButton: true),
    );
    handle.dispose();
  });

  testWidgets('스크린리더는 역 이름 메뉴 안에서 다섯 버튼을 차례로 읽고 닫을 수 있다', (tester) async {
    final handle = tester.ensureSemantics();
    final calls = await _pump(tester);

    for (final label in ['출발역으로 설정', '경유지로 추가', '도착역으로 설정', '실시간', '전체 시간표']) {
      expect(find.bySemanticsLabel(label), findsOneWidget);
    }
    final group = tester.getSemantics(find.bySemanticsLabel('충무로역 메뉴'));
    expect(group, isSemantics(hasDismissAction: true, isLiveRegion: true));
    group.owner!.performAction(group.id, SemanticsAction.dismiss);
    expect(calls.closes, 1);
    handle.dispose();
  });

  testWidgets('대상 역이 바뀌면 말풍선 liveRegion 라벨이 새 역 메뉴로 바뀐다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, stationName: '충무로역');
    expect(
      tester.getSemantics(find.bySemanticsLabel('충무로역 메뉴')),
      isSemantics(hasDismissAction: true, isLiveRegion: true),
    );

    await _pump(tester, stationName: '서울역');
    expect(find.bySemanticsLabel('충무로역 메뉴'), findsNothing);
    expect(
      tester.getSemantics(find.bySemanticsLabel('서울역 메뉴')),
      isSemantics(hasDismissAction: true, isLiveRegion: true),
    );
    handle.dispose();
  });

  testWidgets('역 동작이 없으면 아랫줄을 그리지 않고 상단 헤더에 역 이름을 둔다', (tester) async {
    await _pump(tester, withStationActions: false, stationName: '강남역');

    expect(find.text('실시간'), findsNothing);
    expect(find.text('전체 시간표'), findsNothing);
    expect(find.text('출발'), findsOneWidget);
    expect(find.text('강남역'), findsOneWidget);
    expect(
      tester.getCenter(find.text('강남역')).dy,
      lessThan(tester.getCenter(find.text('출발')).dy),
    );
  });

  testWidgets('역 이름이 없거나 실시간/시간표 중 하나만 넘겨도 정상 렌더된다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StationPopoverMenu(
              width: 232,
              stationName: null,
              selectedSlots: const {},
              disabledSlots: const {},
              onAction: (_) {},
              onClose: () {},
              onRealtime: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('실시간'), findsOneWidget);
    expect(find.text('전체 시간표'), findsNothing);
    expect(find.text('출발'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('팝오버 바깥 여백 탭은 닫고, 카드 내부·비활성 칸 탭은 닫히지 않는다', (tester) async {
    final handle = tester.ensureSemantics();
    final calls = await _pump(
      tester,
      withStationActions: false,
      disabled: const {RouteDraftSlot.destination},
    );
    final rect = tester.getRect(find.byType(StationPopoverMenu));

    // 컴팩트 팝오버는 150dp 빈 상단 여백 없이 실제 카드+꼬리 높이에 맞춰 타이트하게 감싼다.
    expect(rect.height, lessThan(115));

    // 카드 안쪽 역 이름 헤더 탭은 닫히지 않는다.
    await tester.tap(find.text('충무로역'));
    expect(calls.closes, 0);
    expect(calls.actions, isEmpty);

    // 경유 타일을 탭하면 경유가 선택된다.
    await tester.tap(find.text('경유'));
    expect(calls.actions, [RouteDraftSlot.waypoint]);

    // 비활성 도착 타일을 탭하면 무시되고 닫히지도 않는다.
    await tester.tap(find.text('도착'), warnIfMissed: false);
    expect(calls.actions, [RouteDraftSlot.waypoint]);
    expect(calls.closes, 0);

    // 스크린리더 tap 액션으로 출발역 설정을 실행한다.
    final originNode = tester.getSemantics(find.bySemanticsLabel('출발역으로 설정'));
    originNode.owner!.performAction(originNode.id, SemanticsAction.tap);
    expect(calls.actions, [RouteDraftSlot.waypoint, RouteDraftSlot.origin]);

    // 말풍선 꼬리 옆 바깥 여백 탭은 닫기를 부른다.
    await tester.tapAt(rect.bottomLeft + const Offset(8, -2));
    expect(calls.closes, 1);
    handle.dispose();
  });

  testWidgets('좁은 폭에서도 버튼 높이 48dp를 축소하지 않고 꼬리 끝이 아래 가운데다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, width: 200);

    final size = tester.getSize(find.byType(StationPopoverMenu));
    expect(size.width, 200);
    expect(size.height, greaterThanOrEqualTo(140));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    expect(kStationPopoverTailTip.dx, kStationPopoverDesignSize.width / 2);
    expect(kStationPopoverTailTip.dy, kStationPopoverDesignSize.height);
    handle.dispose();
  });

  for (final scale in [1.5, 2.0]) {
    testWidgets('글자 $scale배에서도 긴 역명과 선택 해제 라벨이 넘치지 않는다', (tester) async {
      await _pump(
        tester,
        textScale: scale,
        width: 196,
        stationName: '총신대입구(이수)역',
        selected: const {RouteDraftSlot.origin},
      );

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('2.0배 큰 글씨·좁은 세로 공간에서는 1행 가로 확장 모드로 48dp 터치 영역과 가독 크기를 지킨다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final calls = await _pump(
      tester,
      width: 300,
      maxHeight: 100,
      textScale: 2.0,
      selected: const {RouteDraftSlot.origin},
    );

    final size = tester.getSize(find.byType(StationPopoverMenu));
    expect(size.width, 300);
    expect(size.height, lessThanOrEqualTo(100));

    final originDy = tester.getCenter(find.text('출발 해제')).dy;
    final realtimeDy = tester.getCenter(find.text('실시간')).dy;
    expect(realtimeDy, closeTo(originDy, 4.0));

    await tester.tap(find.text('실시간'));
    expect(calls.realtime, 1);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('2.0배 큰 글씨·중간 높이(130dp)에서는 2단 compactStacked로 전환해 모든 버튼을 지킨다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final metrics = stationPopoverLayoutMetrics(
      maxWidth: 366,
      maxHeight: 130,
      textScale: 2.0,
      hasStationName: true,
      hasRealtime: true,
      hasTimetable: true,
    );
    expect(metrics.mode, StationPopoverLayoutMode.compactStacked);
    expect(metrics.width, lessThanOrEqualTo(252));
    expect(metrics.height, lessThanOrEqualTo(130));

    await _pump(tester, width: metrics.width, maxHeight: 130, textScale: 2.0);
    final originDy = tester.getCenter(find.text('출발')).dy;
    final realtimeDy = tester.getCenter(find.text('실시간')).dy;
    expect(realtimeDy, greaterThan(originDy + 24));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  test('하단 현위치 FAB 영역과 겹치면 말풍선을 왼쪽으로 밀고 꼬리 X만 역 앵커에 남긴다', () {
    final placement = stationPopoverPlacement(
      stationPoint: const Offset(195, 386),
      viewport: const Size(390, 844),
      clampPosition: true,
      topInset: 263,
      bottomInset: 450,
      textScale: 2.0,
      hasStationName: true,
      hasRealtime: true,
      hasTimetable: true,
    );
    expect(placement.menuWidth, 300);
    expect(placement.left + placement.menuWidth, lessThanOrEqualTo(390 - 78));
    expect(placement.arrowCenterX, isNotNull);
    expect(placement.left + placement.arrowCenterX!, closeTo(195, 0.5));
  });

  testWidgets('고대비 모드에서도 모든 버튼이 48dp 터치 영역과 명암비 기준을 충족한다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      highContrast: true,
      selected: const {RouteDraftSlot.origin},
      disabled: const {RouteDraftSlot.destination},
    );

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('버튼은 48dp 터치 영역을 가진다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });
}

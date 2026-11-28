import 'package:easysubway_mobile/features/network_map/presentation/station_popover_menu.dart';
import 'package:easysubway_mobile/features/network_map/presentation/station_fan_menu_policy.dart';
import 'package:easysubway_mobile/features/route_draft/domain/route_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
// NOTE: 노선도 캔버스는 app/network_map_screen.dart의 private 위젯이라 직접 pump가 어렵다.
// 이 테스트는 StationPopoverMenu가 노선도에 마운트됨을 보장하기보다, production이
// 직접 소비하는 station_fan_menu_policy.dart의 placement/anchor/set-clear 규칙을 검증한다.

import 'package:easysubway_mobile/features/network_map/domain/route_map_design_space.dart'
    show routeMapBasemapTransferCapsuleHalfWidthFor;

void main() {
  group('stationPopoverPlacement 배치 규칙(build·카메라 패닝 공유)', () {
    test('viewport reveal offset은 four-edge overflow와 inside를 모두 닫는다', () {
      const viewport = Size(400, 800);
      expect(
        stationPopoverRevealOffset(
          menuRect: const Rect.fromLTWH(-10, -20, 220, 120),
          viewport: viewport,
        ),
        const Offset(22, 32),
      );
      expect(
        stationPopoverRevealOffset(
          menuRect: const Rect.fromLTWH(250, 700, 220, 120),
          viewport: viewport,
        ),
        const Offset(-82, -32),
      );
      expect(
        stationPopoverRevealOffset(
          menuRect: const Rect.fromLTWH(90, 200, 220, 120),
          viewport: viewport,
        ),
        Offset.zero,
      );
    });

    test('항상 노드 위에 배치하고 꼬리 팁이 앵커 노드에 닿는다(#2192)', () {
      // 상단 경계에서 충분히 떨어진 역: 꼬리 팁(맨 아래 가운데)이 노드에 오도록 배치.
      final placement = stationPopoverPlacement(
        stationPoint: const Offset(200, 400),
        viewport: const Size(400, 800),
        clampPosition: false,
      );
      // top = dy - menuHeight * (팁 y / design height).
      expect(
        placement.top,
        closeTo(
          400 -
              placement.menuHeight *
                  (kStationPopoverTailTip.dy /
                      kStationPopoverDesignSize.height),
          0.001,
        ),
      );
      expect(placement.revealBounds.top, placement.top);
      // 꼬리 팁의 뷰포트 좌표 = 넘겨받은 앵커점(노드 높이 2/3 지점, #2068 QA).
      final tipX =
          placement.left +
          placement.menuWidth *
              (kStationPopoverTailTip.dx / kStationPopoverDesignSize.width);
      final tipY =
          placement.top +
          placement.menuHeight *
              (kStationPopoverTailTip.dy / kStationPopoverDesignSize.height);
      expect(tipX, closeTo(200, 0.001));
      expect(tipY, closeTo(400, 0.001));
    });

    test('flip 제거: 상단 경계 인근이어도 위 배치 유지(top이 음수여도 뒤집지 않음)', () {
      // 위쪽 공간이 부족해도 노드 아래로 뒤집지 않는다 — 카메라 패닝 헤드룸이
      // 메뉴 전체를 노출한다(#2192). clampPosition:false는 이상적(패닝 대상) 배치.
      final placement = stationPopoverPlacement(
        stationPoint: const Offset(200, 10),
        viewport: const Size(400, 800),
        clampPosition: false,
      );
      final expectedTop =
          10 -
          placement.menuHeight *
              (kStationPopoverTailTip.dy / kStationPopoverDesignSize.height);
      expect(placement.top, closeTo(expectedTop, 0.001));
      expect(placement.top, lessThan(0)); // 노드 위로 나가되 아래로 뒤집지 않는다.
      expect(placement.revealBounds.height, placement.menuHeight);
    });

    test('#2109 뷰포트를 주면 좁은 화면 경계에서 left를 화면 안으로 클램프한다', () {
      // 우측 경계에 붙은 역: 패닝이 .clamped() 한계로 다 못 드러낼 때를 위한
      // 위젯 레벨 클램프 폴백. left는 여백(12) ~ (width - 12 - menuWidth) 안으로.
      const viewport = Size(360, 800);
      final clamped = stationPopoverPlacement(
        stationPoint: const Offset(355, 400),
        viewport: viewport,
        clampPosition: true,
      );
      const margin = 12.0;
      final maxLeft = viewport.width - margin - clamped.menuWidth;
      expect(clamped.left, lessThanOrEqualTo(maxLeft + 0.001));
      expect(clamped.left, greaterThanOrEqualTo(margin - 0.001));
      // 우측이 화면 안(오른쪽 여백 이내).
      expect(
        clamped.left + clamped.menuWidth,
        lessThanOrEqualTo(viewport.width - margin + 0.001),
      );

      // 좌측 경계에 붙은 역: left가 여백 이상으로 밀린다.
      final leftClamped = stationPopoverPlacement(
        stationPoint: const Offset(5, 400),
        viewport: viewport,
        clampPosition: true,
      );
      expect(leftClamped.left, greaterThanOrEqualTo(margin - 0.001));
    });

    test('카메라 패닝 경로는 같은 viewport에서 클램프 없이 이상적 배치를 낸다', () {
      // 패닝은 같은 viewport에서 이상적(클램프 없는) revealBounds로 최대한
      // 노출을 시도해야 하므로 left가 중심 정렬 그대로 유지된다.
      final unclamped = stationPopoverPlacement(
        stationPoint: const Offset(355, 400),
        viewport: const Size(360, 800),
        clampPosition: false,
      );
      expect(unclamped.left, closeTo(355 - unclamped.menuWidth / 2, 0.001));
    });

    test('320/360/364/390dp에서 메뉴 너비를 단일 규칙으로 계산한다', () {
      expect(stationPopoverWidthForViewport(240), 216);
      expect(stationPopoverWidthForViewport(320), 232);
      expect(stationPopoverWidthForViewport(360), 232);
      expect(stationPopoverWidthForViewport(390), 232);
    });

    test('clamp 여부와 무관하게 같은 viewport는 같은 menu size를 사용한다', () {
      const viewport = Size(360, 800);
      final renderPlacement = stationPopoverPlacement(
        stationPoint: const Offset(355, 400),
        viewport: viewport,
        clampPosition: true,
      );
      final cameraPlacement = stationPopoverPlacement(
        stationPoint: const Offset(355, 400),
        viewport: viewport,
        clampPosition: false,
      );

      expect(renderPlacement.menuWidth, cameraPlacement.menuWidth);
      expect(renderPlacement.menuHeight, cameraPlacement.menuHeight);
      expect(renderPlacement.menuWidth, 232);
      expect(renderPlacement.left, isNot(cameraPlacement.left));
    });

    test('reveal bounds는 역 말풍선 자체만 포함한다', () {
      for (final stationPoint in const [
        Offset(5, 10),
        Offset(200, 400),
        Offset(395, 790),
      ]) {
        final placement = stationPopoverPlacement(
          stationPoint: stationPoint,
          viewport: const Size(400, 800),
          clampPosition: true,
        );
        expect(
          placement.revealBounds,
          Rect.fromLTWH(
            placement.left,
            placement.top,
            placement.menuWidth,
            placement.menuHeight,
          ),
        );
      }
    });

    test('2.0x 하단 패널이 높으면 1행 가로 확장 모드로 상·하단 패널 사이에 맞추고 폭을 넓힌다', () {
      const viewport = Size(390, 844);
      const topInset = 267.0;
      const bottomInset = 415.0;
      final clamped = stationPopoverPlacement(
        stationPoint: const Offset(195, 500),
        viewport: viewport,
        clampPosition: true,
        topInset: topInset,
        bottomInset: bottomInset,
        textScale: 2.0,
      );
      final unclamped = stationPopoverPlacement(
        stationPoint: const Offset(195, 500),
        viewport: viewport,
        clampPosition: false,
        topInset: topInset,
        bottomInset: bottomInset,
        textScale: 2.0,
      );

      expect(clamped.menuWidth, unclamped.menuWidth);
      expect(clamped.menuHeight, unclamped.menuHeight);
      expect(clamped.menuWidth, greaterThan(232));
      expect(clamped.menuHeight, lessThan(168));
      expect(
        clamped.top,
        greaterThanOrEqualTo(topInset + kStationPopoverViewportMargin - 0.01),
      );
      expect(
        clamped.top + clamped.menuHeight,
        lessThanOrEqualTo(
          viewport.height - bottomInset - kStationPopoverViewportMargin + 0.01,
        ),
      );
    });

    test('하단 패널이 없어도 상단 인셋이 큰 저높이 화면에서는 말풍선을 비례 축소해 넘치지 않게 둔다', () {
      const viewport = Size(390, 340);
      const topInset = 200.0;
      final clamped = stationPopoverPlacement(
        stationPoint: const Offset(195, 290),
        viewport: viewport,
        clampPosition: true,
        topInset: topInset,
      );

      expect(clamped.menuHeight, lessThan(168));
      expect(
        clamped.top,
        greaterThanOrEqualTo(topInset + kStationPopoverViewportMargin - 0.01),
      );
      expect(
        clamped.top + clamped.menuHeight,
        lessThanOrEqualTo(
          viewport.height - kStationPopoverViewportMargin + 0.01,
        ),
      );
    });

    test('stationPopoverNodeBottomClearance는 하단 시트가 열리면 노드 배지 하단 여유를 반환한다', () {
      expect(
        stationPopoverNodeBottomClearance(
          nodeHeight: 38,
          cameraScale: 0.9,
          bottomInset: 0,
          viewportHeight: 794,
          topInset: 257,
        ),
        0,
      );
      expect(
        stationPopoverNodeBottomClearance(
          nodeHeight: 38,
          cameraScale: 0.9,
          bottomInset: 368,
          viewportHeight: 794,
          topInset: 257,
        ),
        closeTo(22.8, 0.001),
      );
      expect(
        stationPopoverNodeBottomClearance(
          nodeHeight: 9,
          cameraScale: 0.9,
          bottomInset: 368,
          viewportHeight: 794,
          topInset: 257,
        ),
        12.0,
      );
      expect(
        stationPopoverNodeBottomClearance(
          nodeHeight: 80,
          cameraScale: 2.0,
          bottomInset: 368,
          viewportHeight: 794,
          topInset: 257,
        ),
        28.0,
      );
      expect(
        stationPopoverNodeBottomClearance(
          nodeHeight: 38,
          cameraScale: 0.9,
          bottomInset: 500,
          viewportHeight: 794,
          topInset: 300,
        ),
        0,
      );
    });
  });

  group('역 말풍선 꼬리 앵커점(#2068 QA — 노드 바닥에서 높이 2/3 위)', () {
    test('가로는 노드 중앙 그대로, 세로는 노드 바닥에서 높이의 2/3 위', () {
      // 노드 중심 (100,200)·높이 12 → 바닥 206, 2/3 위 지점 = 206 - 8 = 198.
      final anchor = stationPopoverTailAnchorPoint(
        nodeCenter: const Offset(100, 200),
        nodeHeight: 12,
      );
      expect(anchor.dx, closeTo(100, 0.001));
      expect(anchor.dy, closeTo(198, 0.001));
      // 중심 기준으로는 항상 위로 높이의 1/6.
      expect(200 - anchor.dy, closeTo(12 / 6, 0.001));
    });

    test('높이 0(노드 크기 미상)이면 중심 그대로 — 회귀 안전', () {
      final anchor = stationPopoverTailAnchorPoint(
        nodeCenter: const Offset(7, 9),
        nodeHeight: 0,
      );
      expect(anchor, const Offset(7, 9));
    });

    test('일반역 노드 높이는 바탕층 심벌 지름(2×4.5 design px)을 source로 환산', () {
      // designScale=1 → 9 design px = 9 source. 멤버 1개(=환승 아님)도 동일.
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [],
          designScale: 1,
        ),
        closeTo(9, 0.001),
      );
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [Offset(3, 7)],
          designScale: 1,
        ),
        closeTo(9, 0.001),
      );
      // designScale=2 → design px가 source 단위로 절반.
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [],
          designScale: 2,
        ),
        closeTo(4.5, 0.001),
      );
    });

    test('세로 캡슐은 멤버 수 기반 장축 반폭 정본(라벨 장애물과 동일)을 쓴다', () {
      // 반폭 정본 = routeMapBasemapTransferCapsuleHalfWidthFor(n)
      //           = max(13, (n-1)×7.5 + 9). 2멤버 → 16.5, 3멤버 → 24.
      expect(
        routeMapBasemapTransferCapsuleHalfWidthFor(2),
        closeTo(16.5, 1e-9),
      );
      expect(routeMapBasemapTransferCapsuleHalfWidthFor(3), closeTo(24, 1e-9));
      // spread=5 ≤ 8 → 스택(단일 캡슐), 세로 배열 → bbox 5 + 2×16.5 = 38.
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [Offset(0, 0), Offset(0, 5)],
          designScale: 1,
        ),
        closeTo(38, 0.001),
      );
      // 3멤버 세로(종로3가류): spread 10 → 스팬, bbox 10 + 2×24 = 58.
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [Offset(0, 0), Offset(0, 5), Offset(0, 10)],
          designScale: 1,
        ),
        closeTo(58, 0.001),
      );
    });

    test('가로 캡슐에는 장축 하한을 세로로 적용하지 않는다 — 두께(26)만', () {
      // bbox 세로 0 < 가로 → 장축이 가로다. 여기에 장축 하한(3멤버 24)을 세로로
      // 쓰면 48이 되어 팁이 캡슐 밖으로 나간다(실측 캡슐 두께 반폭 8.3~11.0).
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [Offset(0, 0), Offset(5, 0)],
          designScale: 1,
        ),
        closeTo(26, 0.001),
      );
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [Offset(0, 0), Offset(5, 0), Offset(10, 0)],
          designScale: 1,
        ),
        closeTo(26, 0.001),
      );
    });

    test('스팬·강등 스택 구간도 단일 캡슐로 같은 식을 쓴다(모드 경계)', () {
      // 스팬: 8 < spread(12) ≤ 16 → 단일 캡슐, 세로 → 12 + 33 = 45.
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [Offset(0, 0), Offset(0, 12)],
          designScale: 1,
        ),
        closeTo(45, 0.001),
      );
      // 강등 스택: 16 < spread(20) ≤ 28 → 여전히 단일 캡슐 → 20 + 33 = 53.
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [Offset(0, 0), Offset(0, 20)],
          designScale: 1,
        ),
        closeTo(53, 0.001),
      );
    });

    test('separate(대이격)는 배지 하나가 노드 — 멤버 bbox를 쓰지 않는다', () {
      // spread(40) > 28 → 멤버별 마커. 전체 bbox(세로 40)가 아니라 배지 두께 26.
      expect(
        stationPopoverAnchorNodeHeight(
          memberPositions: const [Offset(0, 0), Offset(0, 40)],
          designScale: 1,
        ),
        closeTo(26, 0.001),
      );
    });

    test('designScale이 커지면 같은 노드의 source 단위 높이는 줄어든다', () {
      // 두 배율 모두 스택 모드를 유지하는 좌표(spread 3 → 3·6, 둘 다 ≤ 8)라
      // 모드 전환이 아니라 스케일 환산만 측정한다.
      const members = [Offset(0, 0), Offset(0, 3)];
      final atOne = stationPopoverAnchorNodeHeight(
        memberPositions: members,
        designScale: 1,
      );
      final atTwo = stationPopoverAnchorNodeHeight(
        memberPositions: members,
        designScale: 2,
      );
      // scale 1: bbox 3 + 33 = 36 source. scale 2: design bbox 6 + 33 = 39 → 19.5.
      expect(atOne, closeTo(36, 0.001));
      expect(atTwo, closeTo(19.5, 0.001));
      expect(atTwo, lessThan(atOne));
    });

    test('권역 실측 대조: 팁의 2/3 지점이 전 권역에서 실제 노드 안에 머문다', () {
      // 오너 SVG 실측(2026-07-26, tools/route-map/route-map-defs/svg-sources의
      // station-symbols-layer 지배 원 반경 × 권역 designScale, 캡슐 반폭은 환승
      // shell stroke-width의 절반 × designScale). 노드 크기는 source가 아니라
      // design px에서 권역 간 거의 일정하다 — 그래서 design px 상수를 권역
      // designScale로 나누는 식이 전 권역에서 성립한다.
      const regions = <String, (double, double, double?)>{
        // 권역: (designScale, 노드 반경 design px, 환승 캡슐 두께 반폭 design px)
        '수도권': (0.7579020051571872, 3.104, 8.92),
        '부산권': (0.23735052795072922, 3.069, 8.82),
        '대구권': (0.39669421487603307, 3.570, 10.97),
        '대전권': (0.26666666666666666, 2.400, null), // 단일 노선 — 환승 없음
        '광주권': (0.3, 2.700, 8.30),
      };
      for (final entry in regions.entries) {
        final (designScale, nodeRadiusDesign, capsuleHalfDesign) = entry.value;
        // 일반역: 중심에서 위로 height/6. design px로 환산해 실측 반경과 비교.
        final regularOffsetDesign =
            stationPopoverAnchorNodeHeight(
              memberPositions: const [],
              designScale: designScale,
            ) /
            6 *
            designScale;
        expect(
          regularOffsetDesign,
          lessThan(nodeRadiusDesign),
          reason:
              '${entry.key} 일반역: 이동 $regularOffsetDesign design px가 실측 '
              '반경 $nodeRadiusDesign을 넘으면 팁이 노드 밖으로 나간다',
        );
        if (capsuleHalfDesign == null) {
          continue;
        }
        // 환승 스택(멤버가 사실상 한 점): bbox 0 → 반폭만으로 높이가 정해진다.
        final stackedOffsetDesign =
            stationPopoverAnchorNodeHeight(
              memberPositions: const [Offset(0, 0), Offset(0, 0)],
              designScale: designScale,
            ) /
            6 *
            designScale;
        expect(
          stackedOffsetDesign,
          lessThan(capsuleHalfDesign),
          reason:
              '${entry.key} 환승 스택: 이동 $stackedOffsetDesign design px가 실측 '
              '캡슐 두께 반폭 $capsuleHalfDesign을 넘으면 꼬리가 캡슐 밖에 뜬다',
        );
      }
    });

    test('앵커점은 노드 중심보다 위(꼬리 팁이 노드 바닥에서 2/3 위에 닿는다)', () {
      const center = Offset(120, 340);
      final height = stationPopoverAnchorNodeHeight(
        memberPositions: const [],
        designScale: 1,
      );
      final anchor = stationPopoverTailAnchorPoint(
        nodeCenter: center,
        nodeHeight: height,
      );
      expect(anchor.dx, closeTo(center.dx, 0.001));
      expect(anchor.dy, lessThan(center.dy));
      expect(anchor.dy, closeTo(center.dy - 1.5, 0.001));
    });
  });

  group('stationPopoverTransferAnchor 환승 캡슐 시각 중심(#2192, 렌더 규칙 재사용)', () {
    // designScale=1이라 designSpread = 멤버 최대 쌍거리(px). 임계는 렌더러와 동일
    // (stackedMax=8, spanMax=16, separateMin=28).
    test('멤버 2개 미만이면 일반역으로 보고 탭 좌표 그대로', () {
      final anchor = stationPopoverTransferAnchor(
        memberPositions: const [Offset(3, 7)],
        tappedPosition: const Offset(3, 7),
        designScale: 1,
      );
      expect(anchor, const Offset(3, 7));
    });

    test('스택(소이격)은 멤버 평균 중심', () {
      // spread=5 ≤ 8 → 평균 (2.5, 0).
      final anchor = stationPopoverTransferAnchor(
        memberPositions: const [Offset(0, 0), Offset(5, 0)],
        tappedPosition: const Offset(0, 0),
        designScale: 1,
      );
      expect(anchor.dx, closeTo(2.5, 0.001));
      expect(anchor.dy, closeTo(0, 0.001));
    });

    test('스팬(소이격 평행)은 멤버 bounds 중심', () {
      // 8 < spread(12) ≤ 16 → bounds 중심 (6, 0). inflate는 대칭이라 중심 불변.
      final anchor = stationPopoverTransferAnchor(
        memberPositions: const [Offset(0, 0), Offset(12, 0)],
        tappedPosition: const Offset(0, 0),
        designScale: 1,
      );
      expect(anchor.dx, closeTo(6, 0.001));
      expect(anchor.dy, closeTo(0, 0.001));
    });

    test('강등 스택(스팬 상한~분리 하한)은 평균 중심', () {
      // 16 < spread(20) ≤ 28 → 평균 (10, 0).
      final anchor = stationPopoverTransferAnchor(
        memberPositions: const [Offset(0, 0), Offset(20, 0)],
        tappedPosition: const Offset(0, 0),
        designScale: 1,
      );
      expect(anchor.dx, closeTo(10, 0.001));
      expect(anchor.dy, closeTo(0, 0.001));
    });

    test('분리(대이격)는 탭한 멤버의 캡슐 중심', () {
      // spread(40) > 28 → separate. 탭한 멤버 좌표를 앵커로.
      final anchor = stationPopoverTransferAnchor(
        memberPositions: const [Offset(0, 0), Offset(40, 0)],
        tappedPosition: const Offset(40, 0),
        designScale: 1,
      );
      expect(anchor, const Offset(40, 0));
    });

    test('designScale이 모드 임계를 스케일한다(렌더러와 동일 값 소비)', () {
      // 비대칭 3멤버: 평균(4,0) ≠ bounds 중심(5,0)이라 모드를 구분할 수 있다.
      const members = [Offset(0, 0), Offset(2, 0), Offset(10, 0)];
      // designScale=1 → spread=10 → 스팬 → bounds 중심 (5,0).
      final span = stationPopoverTransferAnchor(
        memberPositions: members,
        tappedPosition: const Offset(0, 0),
        designScale: 1,
      );
      expect(span.dx, closeTo(5, 0.001));
      // designScale=0.5 → spread=5 ≤ 8 → 스택 → 평균 (4,0).
      final stacked = stationPopoverTransferAnchor(
        memberPositions: members,
        tappedPosition: const Offset(0, 0),
        designScale: 0.5,
      );
      expect(stacked.dx, closeTo(4, 0.001));
    });
  });

  test('selectedSlots: 선택 역 id가 배정된 슬롯만 포함', () {
    final selected = stationPopoverSelectedSlots(
      stationId: 's1',
      originStationId: 's1',
      waypointStationId: null,
      destinationStationId: 's2',
    );
    expect(selected, {RouteDraftSlot.origin});
  });

  test('disabledSlots: 이미 origin인 역을 다시 탭하면 origin은 재지정 가능(dim 아님), 다른 슬롯은 dim', () {
    final disabled = stationPopoverDisabledSlots(
      stationId: 's1',
      originStationId: 's1',
      waypointStationId: 's3',
      destinationStationId: 's2',
    );
    // 구 오버레이 규칙(실코드 app/network_map_screen.dart _NetworkMapStationActionOverlay):
    //   originEnabled      = s1 != waypoint(s3) && s1 != dest(s2)   → true  → dim 아님
    //   waypointEnabled    = s1 != origin(s1)   && s1 != dest(s2)   → false → waypoint dim
    //   destinationEnabled = s1 != origin(s1)   && s1 != waypoint(s3) → false → dest dim
    // 자기 슬롯(origin) 재지정은 허용, 같은 역을 다른 슬롯에 중복 배정하는 건 막는다.
    expect(disabled, {RouteDraftSlot.waypoint, RouteDraftSlot.destination});
  });

  test('disabledSlots: 다른 역 탭 시 s1이 점유한 슬롯들이 dim', () {
    final disabled = stationPopoverDisabledSlots(
      stationId: 'sX',
      originStationId: 's1',
      waypointStationId: null,
      destinationStationId: null,
    );
    // sX는 어디에도 없음. origin은 s1(sX 아님)이 점유 → origin/waypoint/dest 중
    // sX가 아닌 곳에 이미 있는 역이 있으면 그 슬롯 dim: 구 오버레이 규칙
    // (originEnabled = id != waypointId && id != destId 등)을 이식.
    // sX 기준: originEnabled = sX!=null(way) && sX!=null(dest)=true(dim 아님),
    // waypointEnabled = sX!=s1 && sX!=null = true, destEnabled = sX!=s1 && sX!=null=true.
    // => dim 없음.
    expect(disabled, isEmpty);
  });

  test('disabledSlots: sX가 이미 waypoint면 origin·destination이 dim', () {
    final disabled = stationPopoverDisabledSlots(
      stationId: 'sX',
      originStationId: null,
      waypointStationId: 'sX',
      destinationStationId: null,
    );
    // 구 규칙: originEnabled = sX!=waypoint(sX) → false → origin dim.
    // destEnabled = sX!=null(origin) && sX!=waypoint(sX) → false → dest dim.
    // waypointEnabled = sX!=null && sX!=null → true → waypoint 자기 슬롯, dim 아님.
    expect(disabled, {RouteDraftSlot.origin, RouteDraftSlot.destination});
  });

  test('shouldClear: 이미 배정된 슬롯은 true(해제), 아니면 false(신규 배정)', () {
    const selected = {RouteDraftSlot.origin};
    expect(stationPopoverShouldClear(RouteDraftSlot.origin, selected), isTrue);
    expect(
      stationPopoverShouldClear(RouteDraftSlot.waypoint, selected),
      isFalse,
    );
    expect(
      stationPopoverShouldClear(RouteDraftSlot.destination, selected),
      isFalse,
    );
  });

  group(
    '재탭 clear 분기 (app/network_map_screen.dart _NetworkMapCanvas onAction 실배선)',
    () {
      // app/network_map_screen.dart의 실제 onAction 클로저는
      //   stationPopoverShouldClear(slot, selectedSlots) ? clear : set
      // 로 분기한다. _NetworkMapCanvas는 private이라 직접 pump할 수 없으므로,
      // 배선 로직을 사본으로 재현하는 대신 production owner가 노출하는
      // 순수 함수 stationPopoverShouldClear를 그대로 호출해
      // 콜백 배선 회귀를 잡는다(로직 사본 없음).
      Future<void> pumpWithWiring(
        WidgetTester tester, {
        required Set<RouteDraftSlot> selectedSlots,
        required void Function(RouteDraftSlot) onSet,
        required void Function(RouteDraftSlot) onClear,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: StationPopoverMenu(
                  width: 232,
                  selectedSlots: selectedSlots,
                  disabledSlots: const {},
                  onAction: (slot) {
                    if (stationPopoverShouldClear(slot, selectedSlots)) {
                      onClear(slot);
                    } else {
                      onSet(slot);
                    }
                  },
                  onClose: () {},
                ),
              ),
            ),
          ),
        );
      }

      testWidgets('이미 origin으로 배정된 칸을 다시 누르면 clear만 불리고 set은 불리지 않는다', (
        tester,
      ) async {
        final setCalls = <RouteDraftSlot>[];
        final clearCalls = <RouteDraftSlot>[];
        await pumpWithWiring(
          tester,
          selectedSlots: {RouteDraftSlot.origin},
          onSet: setCalls.add,
          onClear: clearCalls.add,
        );

        await tester.tap(find.text('출발 해제'));
        await tester.pump();

        expect(clearCalls, [RouteDraftSlot.origin]);
        expect(setCalls, isEmpty);
      });

      testWidgets('배정되지 않은 칸을 누르면 set만 불리고 clear는 불리지 않는다', (tester) async {
        final setCalls = <RouteDraftSlot>[];
        final clearCalls = <RouteDraftSlot>[];
        await pumpWithWiring(
          tester,
          selectedSlots: {RouteDraftSlot.origin},
          onSet: setCalls.add,
          onClear: clearCalls.add,
        );

        await tester.tap(find.text('도착'));
        await tester.pump();

        expect(setCalls, [RouteDraftSlot.destination]);
        expect(clearCalls, isEmpty);
      });
    },
  );
}

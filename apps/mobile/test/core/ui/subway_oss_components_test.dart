import 'dart:io' show Directory, File;
import 'dart:ui' as ui;

import 'package:easysubway_mobile/accessible_design.dart';
import 'package:easysubway_mobile/core/ui/app_svg_icon.dart';
import 'package:easysubway_mobile/core/ui/subway_badge.dart';
import 'package:easysubway_mobile/core/ui/subway_segmented_tabs.dart';
import 'package:easysubway_mobile/core/ui/subway_tile_group.dart';
import 'package:easysubway_mobile/features/facility_report/domain/facility_report_type.dart';
import 'package:easysubway_mobile/features/facility_report/presentation/facility_report_type_options.dart';
import 'package:easysubway_mobile/features/journey/presentation/result/journey_result_view_model.dart';
import 'package:easysubway_mobile/features/journey/presentation/result/journey_result_widgets.dart';
import 'package:easysubway_mobile/features/journey/presentation/result/journey_timeline.dart';
import 'package:easysubway_mobile/features/mobility_profile/mobility_preset_labels.dart';
import 'package:easysubway_mobile/features/mobility_profile/mobility_profile_policy.dart';
import 'package:easysubway_mobile/features/network_map/presentation/nearby_direction_title.dart';
import 'package:easysubway_mobile/features/network_map/presentation/nearby_timetable_panel.dart';
import 'package:easysubway_mobile/features/stations/application/station_detail_controller.dart';
import 'package:easysubway_mobile/features/stations/domain/station_models.dart';
import 'package:easysubway_mobile/generated/journey_v3/journey_v3_contract.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/korean_test_font.dart';

void main() {
  testWidgets('AppSvgIcon.tabler가 vendored Tabler SVG를 렌더한다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              AppSvgIcon.tabler('wheelchair'),
              AppSvgIcon.tabler('walk'),
              AppSvgIcon.tabler('train'),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(SvgPicture), findsNWidgets(3));
  });

  testWidgets('SubwayBadge 변형이 라벨과 Tabler 아이콘을 함께 표시한다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SubwayBadge.good(label: '계단 없는 경로', iconName: 'wheelchair'),
              SubwayBadge.primary(label: '추천'),
              SubwayBadge.warn(label: '점검'),
              SubwayBadge.danger(label: '고장'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('계단 없는 경로'), findsOneWidget);
    expect(find.text('추천'), findsOneWidget);
    expect(find.byType(SvgPicture), findsOneWidget);
  });

  testWidgets('SubwayTileGroup과 SubwayTile은 최소 터치 높이와 탭 콜백을 지킨다', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SubwayTileGroup(
            header: '경로 안내',
            children: [
              SubwayTile(
                leadingIconName: 'clock',
                title: '출발 시각 선택',
                subtitle: '지금 또는 예약 시각',
                onTap: () => tapped = true,
              ),
            ],
          ),
        ),
      ),
    );
    expect(
      tester.getSize(find.byType(SubwayTile)).height,
      greaterThanOrEqualTo(52),
    );
    await tester.tap(find.text('출발 시각 선택'));
    expect(tapped, isTrue);
  });

  testWidgets('SubwaySegmentedTabs는 Semantics selected와 2.0배 줄바꿈을 유지한다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var current = 'standard';
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
          child: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: SubwaySegmentedTabs<String>(
                minHeight: 60,
                options: const [
                  SubwaySegmentOption(
                    value: 'slow',
                    label: '느린 걸음',
                    iconName: 'accessible',
                    itemKey: Key('seg-slow'),
                  ),
                  SubwaySegmentOption(
                    value: 'standard',
                    label: '표준 걸음',
                    iconName: 'walk',
                    itemKey: Key('seg-standard'),
                  ),
                ],
                selectedValue: current,
                onChanged: (value) => setState(() => current = value),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      tester
          .getSemantics(find.byKey(const Key('seg-standard')))
          .flagsCollection
          .isSelected,
      ui.Tristate.isTrue,
    );
    await tester.tap(find.byKey(const Key('seg-slow')));
    await tester.pump();
    expect(current, 'slow');
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets(
    'SubwaySegmentedTabs는 minHeight 40을 받아도 1.0x 가로·2.0x 세로 스택 모두 48dp 이상 높이를 유지한다',
    (tester) async {
      Widget buildTabs({
        required double width,
        required double textScale,
        bool highContrast = false,
      }) {
        return MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              textScaler: TextScaler.linear(textScale),
              highContrast: highContrast,
            ),
            child: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: SubwaySegmentedTabs<int>(
                    minHeight: 40,
                    options: const [
                      SubwaySegmentOption<int>(
                        value: 0,
                        label: '기차 시각',
                        itemKey: Key('seg-0'),
                      ),
                      SubwaySegmentOption<int>(
                        value: 1,
                        label: '운임요금',
                        itemKey: Key('seg-1'),
                      ),
                    ],
                    selectedValue: 0,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
      }

      // 1.0x 가로 Row
      await tester.pumpWidget(buildTabs(width: 390, textScale: 1.0));
      expect(
        tester.getSize(find.byKey(const Key('seg-0'))).height,
        greaterThanOrEqualTo(48.0),
      );
      expect(
        tester.getSize(find.byKey(const Key('seg-1'))).height,
        greaterThanOrEqualTo(48.0),
      );

      // 2.0x 좁은 폭 세로 스택
      await tester.pumpWidget(buildTabs(width: 240, textScale: 2.0));
      expect(
        tester.getSize(find.byKey(const Key('seg-0'))).height,
        greaterThanOrEqualTo(48.0),
      );
      expect(
        tester.getSize(find.byKey(const Key('seg-1'))).height,
        greaterThanOrEqualTo(48.0),
      );

      // 고대비 모드에서 외곽 보더가 highContrastText 1.5dp로 강화된다.
      await tester.pumpWidget(
        buildTabs(width: 390, textScale: 1.0, highContrast: true),
      );
      final outerDecoration =
          tester
                  .widget<DecoratedBox>(find.byType(DecoratedBox).first)
                  .decoration
              as ShapeDecoration;
      final outerShape = outerDecoration.shape as RoundedRectangleBorder;
      expect(
        outerShape.side.color,
        EasySubwayAccessibleColors.highContrastText,
      );
      expect(outerShape.side.width, 1.5);
    },
  );

  testWidgets('JourneySegmentBar 도보 구간은 60초 이상이면 도보 아이콘 배지를 표시한다', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 11, 27, 5, 0);
    final vm = JourneyResultViewModel.fromJourney(
      Journey(
        journeyId: 'j-walk',
        status: JourneyStatus.found,
        planSource: JourneyPlanSource.serverTimetableRaptor,
        plannedDepartureTime: now,
        plannedArrivalTime: now.add(const Duration(minutes: 15)),
        realtimeDepartureTime: null,
        realtimeArrivalTime: null,
        durationSeconds: 900,
        transferCount: 0,
        walkingDistanceMeters: 200,
        fare: const JourneyFare(
          status: JourneyFareStatus.available,
          adultCardWon: 1400,
          sourceSnapshotIds: [],
        ),
        timeSource: JourneyTimeSource.timetable,
        accessibility: const JourneyAccessibility(
          result: JourneyAccessibilityResult.verified,
          stairFree: true,
          reasonCodes: [],
        ),
        legs: [
          const JourneyEntryLeg(
            fromStationId: 'st-sadang',
            durationSeconds: 180,
          ),
          JourneyRideLeg(
            lineId: '2',
            tripId: 't-2',
            directionStationId: 'st-gangnam',
            fromStationId: 'st-sadang',
            toStationId: 'st-gangnam',
            plannedDepartureTime: now.add(const Duration(minutes: 3)),
            plannedArrivalTime: now.add(const Duration(minutes: 13)),
            realtimeDepartureTime: null,
            realtimeArrivalTime: null,
            servicePattern: JourneyServicePattern.local,
            stops: [
              JourneyRideStop(
                stationId: 'st-sadang',
                plannedArrivalTime: null,
                plannedDepartureTime: now.add(const Duration(minutes: 3)),
                realtimeArrivalTime: null,
                realtimeDepartureTime: null,
              ),
              JourneyRideStop(
                stationId: 'st-gangnam',
                plannedArrivalTime: now.add(const Duration(minutes: 13)),
                plannedDepartureTime: null,
                realtimeArrivalTime: null,
                realtimeDepartureTime: null,
              ),
            ],
          ),
          const JourneyExitLeg(
            fromStationId: 'st-gangnam',
            durationSeconds: 120,
          ),
        ],
      ),
      stationName: (id) => id == 'st-sadang' ? '사당' : '강남',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: JourneySegmentBar(
              semanticsLabel: vm.segmentsSemanticsLabel,
              segments: vm.segments,
            ),
          ),
        ),
      ),
    );
    expect(find.byType(SvgPicture), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'JourneySegmentBar는 2.0배 390dp 폭에서 도보 배지와 탑승 막대가 한 줄 수평선상에 정렬된다',
    (tester) async {
      await tester.runAsync(loadKoreanTestFont);
      final now = DateTime.utc(2026, 11, 27, 0, 0);
      final vm = JourneyResultViewModel.fromJourney(
        Journey(
          journeyId: 'j-align-2x',
          status: JourneyStatus.found,
          planSource: JourneyPlanSource.serverTimetableRaptor,
          plannedDepartureTime: now,
          plannedArrivalTime: now.add(const Duration(minutes: 35)),
          realtimeDepartureTime: null,
          realtimeArrivalTime: null,
          durationSeconds: 2100,
          transferCount: 1,
          walkingDistanceMeters: 300,
          fare: const JourneyFare(
            status: JourneyFareStatus.available,
            adultCardWon: 1400,
            sourceSnapshotIds: [],
          ),
          timeSource: JourneyTimeSource.timetable,
          accessibility: const JourneyAccessibility(
            result: JourneyAccessibilityResult.verified,
            stairFree: true,
            reasonCodes: [],
          ),
          legs: [
            const JourneyEntryLeg(
              fromStationId: 'st-gangnam',
              durationSeconds: 120,
            ),
            JourneyRideLeg(
              lineId: '2',
              tripId: 't-2',
              directionStationId: 'st-gyodae',
              fromStationId: 'st-gangnam',
              toStationId: 'st-gyodae',
              plannedDepartureTime: now.add(const Duration(minutes: 3)),
              plannedArrivalTime: now.add(const Duration(minutes: 15)),
              realtimeDepartureTime: null,
              realtimeArrivalTime: null,
              servicePattern: JourneyServicePattern.local,
              stops: [
                JourneyRideStop(
                  stationId: 'st-gangnam',
                  plannedArrivalTime: null,
                  plannedDepartureTime: now.add(const Duration(minutes: 3)),
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
                JourneyRideStop(
                  stationId: 'st-gyodae',
                  plannedArrivalTime: now.add(const Duration(minutes: 15)),
                  plannedDepartureTime: null,
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
              ],
            ),
            const JourneyTransferLeg(
              fromStationId: 'st-gyodae',
              toStationId: 'st-gyodae',
              durationSeconds: 180,
            ),
            JourneyRideLeg(
              lineId: '3',
              tripId: 't-3',
              directionStationId: 'st-yangjae',
              fromStationId: 'st-gyodae',
              toStationId: 'st-yangjae',
              plannedDepartureTime: now.add(const Duration(minutes: 26)),
              plannedArrivalTime: now.add(const Duration(minutes: 34)),
              realtimeDepartureTime: null,
              realtimeArrivalTime: null,
              servicePattern: JourneyServicePattern.local,
              stops: [
                JourneyRideStop(
                  stationId: 'st-gyodae',
                  plannedArrivalTime: null,
                  plannedDepartureTime: now.add(const Duration(minutes: 26)),
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
                JourneyRideStop(
                  stationId: 'st-yangjae',
                  plannedArrivalTime: now.add(const Duration(minutes: 34)),
                  plannedDepartureTime: null,
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
              ],
            ),
            const JourneyExitLeg(
              fromStationId: 'st-yangjae',
              durationSeconds: 60,
            ),
          ],
        ),
        stationName: (id) => switch (id) {
          'st-gangnam' => '강남',
          'st-gyodae' => '교대',
          _ => '양재',
        },
      );
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: koreanTestFontFamily),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(32),
                child: JourneySegmentBar(
                  semanticsLabel: vm.segmentsSemanticsLabel,
                  segments: vm.segments,
                ),
              ),
            ),
          ),
        ),
      );
      final walks = find.byWidgetPredicate(
        (w) => w is AppSvgIcon && w.assetPath.endsWith('/walk.svg'),
      );
      expect(walks, findsNWidgets(3));
      final firstWalkCenterY = tester.getCenter(walks.at(0)).dy;
      final lastWalkCenterY = tester.getCenter(walks.at(2)).dy;
      expect(lastWalkCenterY, closeTo(firstWalkCenterY, 2.0));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'JourneySegmentBar는 한글 폰트 2.0배 390dp 폭에서 두 자리 분(12분+10분) 5개 세그먼트가 한 줄에 들어온다',
    (tester) async {
      await tester.runAsync(loadKoreanTestFont);
      final now = DateTime.utc(2026, 11, 27, 0, 0);
      final vm = JourneyResultViewModel.fromJourney(
        Journey(
          journeyId: 'j-align-2x-two-digits',
          status: JourneyStatus.found,
          planSource: JourneyPlanSource.serverTimetableRaptor,
          plannedDepartureTime: now,
          plannedArrivalTime: now.add(const Duration(minutes: 35)),
          realtimeDepartureTime: null,
          realtimeArrivalTime: null,
          durationSeconds: 2100,
          transferCount: 1,
          walkingDistanceMeters: 300,
          fare: const JourneyFare(
            status: JourneyFareStatus.available,
            adultCardWon: 1400,
            sourceSnapshotIds: [],
          ),
          timeSource: JourneyTimeSource.timetable,
          accessibility: const JourneyAccessibility(
            result: JourneyAccessibilityResult.verified,
            stairFree: true,
            reasonCodes: [],
          ),
          legs: [
            const JourneyEntryLeg(
              fromStationId: 'st-gangnam',
              durationSeconds: 120,
            ),
            JourneyRideLeg(
              lineId: '2',
              tripId: 't-2',
              directionStationId: 'st-gyodae',
              fromStationId: 'st-gangnam',
              toStationId: 'st-gyodae',
              plannedDepartureTime: now.add(const Duration(minutes: 3)),
              plannedArrivalTime: now.add(const Duration(minutes: 15)),
              realtimeDepartureTime: null,
              realtimeArrivalTime: null,
              servicePattern: JourneyServicePattern.local,
              stops: [
                JourneyRideStop(
                  stationId: 'st-gangnam',
                  plannedArrivalTime: null,
                  plannedDepartureTime: now.add(const Duration(minutes: 3)),
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
                JourneyRideStop(
                  stationId: 'st-gyodae',
                  plannedArrivalTime: now.add(const Duration(minutes: 15)),
                  plannedDepartureTime: null,
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
              ],
            ),
            const JourneyTransferLeg(
              fromStationId: 'st-gyodae',
              toStationId: 'st-gyodae',
              durationSeconds: 180,
            ),
            JourneyRideLeg(
              lineId: '3',
              tripId: 't-3',
              directionStationId: 'st-yangjae',
              fromStationId: 'st-gyodae',
              toStationId: 'st-yangjae',
              plannedDepartureTime: now.add(const Duration(minutes: 21)),
              plannedArrivalTime: now.add(const Duration(minutes: 31)),
              realtimeDepartureTime: null,
              realtimeArrivalTime: null,
              servicePattern: JourneyServicePattern.local,
              stops: [
                JourneyRideStop(
                  stationId: 'st-gyodae',
                  plannedArrivalTime: null,
                  plannedDepartureTime: now.add(const Duration(minutes: 21)),
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
                JourneyRideStop(
                  stationId: 'st-yangjae',
                  plannedArrivalTime: now.add(const Duration(minutes: 31)),
                  plannedDepartureTime: null,
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
              ],
            ),
            const JourneyExitLeg(
              fromStationId: 'st-yangjae',
              durationSeconds: 120,
            ),
          ],
        ),
        stationName: (id) => switch (id) {
          'st-gangnam' => '강남',
          'st-gyodae' => '교대',
          _ => '양재',
        },
      );
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: koreanTestFontFamily),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(32),
                child: JourneySegmentBar(
                  semanticsLabel: vm.segmentsSemanticsLabel,
                  segments: vm.segments,
                ),
              ),
            ),
          ),
        ),
      );
      final walks = find.byWidgetPredicate(
        (w) => w is AppSvgIcon && w.assetPath.endsWith('/walk.svg'),
      );
      expect(walks, findsNWidgets(3));
      final firstWalkCenterY = tester.getCenter(walks.at(0)).dy;
      final midWalkCenterY = tester.getCenter(walks.at(1)).dy;
      final lastWalkCenterY = tester.getCenter(walks.at(2)).dy;
      expect(midWalkCenterY, closeTo(firstWalkCenterY, 2.0));
      expect(lastWalkCenterY, closeTo(firstWalkCenterY, 2.0));
      expect(find.text('12분'), findsOneWidget);
      expect(find.text('10분'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'JourneySegmentBar는 한글 폰트 2.0배 390dp 폭에서 넓은 두 자리 분(28분+24분) 5개 세그먼트도 한 줄에 들어온다',
    (tester) async {
      await tester.runAsync(loadKoreanTestFont);
      final now = DateTime.utc(2026, 11, 27, 0, 0);
      final vm = JourneyResultViewModel.fromJourney(
        Journey(
          journeyId: 'j-align-2x-wide-digits',
          status: JourneyStatus.found,
          planSource: JourneyPlanSource.serverTimetableRaptor,
          plannedDepartureTime: now,
          plannedArrivalTime: now.add(const Duration(minutes: 62)),
          realtimeDepartureTime: null,
          realtimeArrivalTime: null,
          durationSeconds: 3720,
          transferCount: 1,
          walkingDistanceMeters: 300,
          fare: const JourneyFare(
            status: JourneyFareStatus.available,
            adultCardWon: 1600,
            sourceSnapshotIds: [],
          ),
          timeSource: JourneyTimeSource.timetable,
          accessibility: const JourneyAccessibility(
            result: JourneyAccessibilityResult.verified,
            stairFree: true,
            reasonCodes: [],
          ),
          legs: [
            const JourneyEntryLeg(
              fromStationId: 'st-gangnam',
              durationSeconds: 120,
            ),
            JourneyRideLeg(
              lineId: '2',
              tripId: 't-2',
              directionStationId: 'st-gyodae',
              fromStationId: 'st-gangnam',
              toStationId: 'st-gyodae',
              plannedDepartureTime: now.add(const Duration(minutes: 3)),
              plannedArrivalTime: now.add(const Duration(minutes: 31)),
              realtimeDepartureTime: null,
              realtimeArrivalTime: null,
              servicePattern: JourneyServicePattern.local,
              stops: [
                JourneyRideStop(
                  stationId: 'st-gangnam',
                  plannedArrivalTime: null,
                  plannedDepartureTime: now.add(const Duration(minutes: 3)),
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
                JourneyRideStop(
                  stationId: 'st-gyodae',
                  plannedArrivalTime: now.add(const Duration(minutes: 31)),
                  plannedDepartureTime: null,
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
              ],
            ),
            const JourneyTransferLeg(
              fromStationId: 'st-gyodae',
              toStationId: 'st-gyodae',
              durationSeconds: 180,
            ),
            JourneyRideLeg(
              lineId: '3',
              tripId: 't-3',
              directionStationId: 'st-yangjae',
              fromStationId: 'st-gyodae',
              toStationId: 'st-yangjae',
              plannedDepartureTime: now.add(const Duration(minutes: 36)),
              plannedArrivalTime: now.add(const Duration(minutes: 60)),
              realtimeDepartureTime: null,
              realtimeArrivalTime: null,
              servicePattern: JourneyServicePattern.local,
              stops: [
                JourneyRideStop(
                  stationId: 'st-gyodae',
                  plannedArrivalTime: null,
                  plannedDepartureTime: now.add(const Duration(minutes: 36)),
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
                JourneyRideStop(
                  stationId: 'st-yangjae',
                  plannedArrivalTime: now.add(const Duration(minutes: 60)),
                  plannedDepartureTime: null,
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
              ],
            ),
            const JourneyExitLeg(
              fromStationId: 'st-yangjae',
              durationSeconds: 120,
            ),
          ],
        ),
        stationName: (id) => switch (id) {
          'st-gangnam' => '신논현',
          'st-gyodae' => '교대',
          _ => '양재',
        },
      );
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: koreanTestFontFamily),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(32),
                child: JourneySegmentBar(
                  semanticsLabel: vm.segmentsSemanticsLabel,
                  segments: vm.segments,
                ),
              ),
            ),
          ),
        ),
      );
      final walks = find.byWidgetPredicate(
        (w) => w is AppSvgIcon && w.assetPath.endsWith('/walk.svg'),
      );
      expect(walks, findsNWidgets(3));
      final firstWalkCenterY = tester.getCenter(walks.at(0)).dy;
      final midWalkCenterY = tester.getCenter(walks.at(1)).dy;
      final lastWalkCenterY = tester.getCenter(walks.at(2)).dy;
      expect(midWalkCenterY, closeTo(firstWalkCenterY, 2.0));
      expect(lastWalkCenterY, closeTo(firstWalkCenterY, 2.0));
      expect(find.text('28분'), findsOneWidget);
      expect(find.text('24분'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'JourneyTimeline 정차역 토글은 2.0배 줄바꿈 시 가운뎃점을 줄 끝에 두고 꺾쇠 아이콘을 마지막 토큰 옆에 맞춘다',
    (tester) async {
      await tester.runAsync(loadKoreanTestFont);
      final now = DateTime.utc(2026, 11, 27, 0, 0);
      final vm = JourneyResultViewModel.fromJourney(
        Journey(
          journeyId: 'j-timeline-toggle-wrap',
          status: JourneyStatus.found,
          planSource: JourneyPlanSource.serverTimetableRaptor,
          plannedDepartureTime: now,
          plannedArrivalTime: now.add(const Duration(minutes: 16)),
          realtimeDepartureTime: null,
          realtimeArrivalTime: null,
          durationSeconds: 960,
          transferCount: 0,
          walkingDistanceMeters: 150,
          fare: const JourneyFare(
            status: JourneyFareStatus.available,
            adultCardWon: 1400,
            sourceSnapshotIds: [],
          ),
          timeSource: JourneyTimeSource.timetable,
          accessibility: const JourneyAccessibility(
            result: JourneyAccessibilityResult.verified,
            stairFree: true,
            reasonCodes: [],
          ),
          legs: [
            const JourneyEntryLeg(
              fromStationId: 'st-gangnam',
              durationSeconds: 120,
            ),
            JourneyRideLeg(
              lineId: '2',
              tripId: 't-2',
              directionStationId: 'st-gyodae',
              fromStationId: 'st-gangnam',
              toStationId: 'st-gyodae',
              plannedDepartureTime: now.add(const Duration(minutes: 2)),
              plannedArrivalTime: now.add(const Duration(minutes: 14)),
              realtimeDepartureTime: null,
              realtimeArrivalTime: null,
              servicePattern: JourneyServicePattern.local,
              stops: [
                JourneyRideStop(
                  stationId: 'st-gangnam',
                  plannedArrivalTime: null,
                  plannedDepartureTime: now.add(const Duration(minutes: 2)),
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
                JourneyRideStop(
                  stationId: 'st-yeoksam',
                  plannedArrivalTime: now.add(const Duration(minutes: 8)),
                  plannedDepartureTime: now.add(const Duration(minutes: 8)),
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
                JourneyRideStop(
                  stationId: 'st-gyodae',
                  plannedArrivalTime: now.add(const Duration(minutes: 14)),
                  plannedDepartureTime: null,
                  realtimeArrivalTime: null,
                  realtimeDepartureTime: null,
                ),
              ],
            ),
            const JourneyExitLeg(
              fromStationId: 'st-gyodae',
              durationSeconds: 120,
            ),
          ],
        ),
        stationName: (id) => switch (id) {
          'st-gangnam' => '강남',
          'st-yeoksam' => '역삼',
          _ => '교대',
        },
      );
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: koreanTestFontFamily),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              textScaler: TextScaler.linear(2.0),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 25),
                child: JourneyTimeline(
                  nodes: vm.timeline,
                  isRideExpanded: (_) => true,
                  onToggleRide: (_) {},
                  boardingExtras: (_) => const SizedBox.shrink(),
                  alightingExtras: (_) => const SizedBox.shrink(),
                  transferExtras: (_) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      );

      final toggleFinder = find.byKey(const Key('journey-ride-stops-toggle-1'));
      expect(toggleFinder, findsOneWidget);
      final prefixFinder = find.descendant(
        of: toggleFinder,
        matching: find.text('2개 역 이동\u00A0·'),
      );
      final minutesFinder = find.descendant(
        of: toggleFinder,
        matching: find.text('12\u2060분'),
      );
      final chevronFinder = find.descendant(
        of: toggleFinder,
        matching: find.byWidgetPredicate(
          (w) => w is AppSvgIcon && w.assetPath.endsWith('/chevron-up.svg'),
        ),
      );
      expect(prefixFinder, findsOneWidget);
      expect(minutesFinder, findsOneWidget);
      expect(chevronFinder, findsOneWidget);
      expect(
        tester.getCenter(chevronFinder).dy,
        closeTo(tester.getCenter(minutesFinder).dy, 2.0),
      );
      expect(
        tester.getRect(chevronFinder).left,
        greaterThanOrEqualTo(tester.getRect(minutesFinder).right - 0.5),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('JourneyTimeline은 하차역 노드에 walk 아이콘을 두지 않고 도보 행에만 둔다', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 11, 27, 0, 0);
    final vm = JourneyResultViewModel.fromJourney(
      Journey(
        journeyId: 'j-timeline-icons',
        status: JourneyStatus.found,
        planSource: JourneyPlanSource.serverTimetableRaptor,
        plannedDepartureTime: now,
        plannedArrivalTime: now.add(const Duration(minutes: 20)),
        realtimeDepartureTime: null,
        realtimeArrivalTime: null,
        durationSeconds: 1200,
        transferCount: 0,
        walkingDistanceMeters: 150,
        fare: const JourneyFare(
          status: JourneyFareStatus.available,
          adultCardWon: 1400,
          sourceSnapshotIds: [],
        ),
        timeSource: JourneyTimeSource.timetable,
        accessibility: const JourneyAccessibility(
          result: JourneyAccessibilityResult.verified,
          stairFree: true,
          reasonCodes: [],
        ),
        legs: [
          const JourneyEntryLeg(
            fromStationId: 'st-gangnam',
            durationSeconds: 120,
          ),
          JourneyRideLeg(
            lineId: '2',
            tripId: 't-2',
            directionStationId: 'st-gyodae',
            fromStationId: 'st-gangnam',
            toStationId: 'st-gyodae',
            plannedDepartureTime: now.add(const Duration(minutes: 2)),
            plannedArrivalTime: now.add(const Duration(minutes: 18)),
            realtimeDepartureTime: null,
            realtimeArrivalTime: null,
            servicePattern: JourneyServicePattern.local,
            stops: [
              JourneyRideStop(
                stationId: 'st-gangnam',
                plannedArrivalTime: null,
                plannedDepartureTime: now.add(const Duration(minutes: 2)),
                realtimeArrivalTime: null,
                realtimeDepartureTime: null,
              ),
              JourneyRideStop(
                stationId: 'st-gyodae',
                plannedArrivalTime: now.add(const Duration(minutes: 18)),
                plannedDepartureTime: null,
                realtimeArrivalTime: null,
                realtimeDepartureTime: null,
              ),
            ],
          ),
          const JourneyExitLeg(
            fromStationId: 'st-gyodae',
            durationSeconds: 120,
          ),
        ],
      ),
      stationName: (id) => id == 'st-gangnam' ? '강남' : '교대',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: JourneyTimeline(
              nodes: vm.timeline,
              isRideExpanded: (_) => false,
              onToggleRide: (_) {},
              boardingExtras: (_) => const SizedBox.shrink(),
              alightingExtras: (_) => const SizedBox.shrink(),
              transferExtras: (_) => const SizedBox.shrink(),
            ),
          ),
        ),
      ),
    );

    expect(find.text('강남역 출발'), findsOneWidget);
    expect(find.text('교대역 도착'), findsOneWidget);
    final alightRow = find.byKey(const Key('journey-alight-heading-1'));
    expect(alightRow, findsOneWidget);
    // 도보 아이콘은 출발·도착 도보 행 2곳에만 있고 하차역 원에는 없다.
    expect(
      find.byWidgetPredicate(
        (w) => w is AppSvgIcon && w.assetPath.endsWith('/walk.svg'),
      ),
      findsNWidgets(2),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('NearbyTimetablePanel은 3분 초과 시간표 카운트다운에 빨강 경고색을 쓰지 않는다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTimetablePanel(
            data: const NearbyTimetablePanelData(
              directions: [
                NearbyTimetableDirectionData(
                  name: '성수',
                  departures: [
                    NearbyTimetableDepartureData(
                      directionName: '성수',
                      destination: '성수',
                      timeLabel: '13:00',
                      seconds: 13 * 3600,
                      semanticLabel: '성수 방면 성수행 13:00 출발',
                      isExpress: false,
                    ),
                  ],
                ),
              ],
            ),
            leftName: '건대입구',
            rightName: '왕십리',
            expressBadgeBuilder: () => const SizedBox.shrink(),
            now: DateTime.utc(2026, 11, 27, 0, 0),
          ),
        ),
      ),
    );
    final countdownText = tester.widget<Text>(find.text('4시간'));
    expect(countdownText.style?.color, NearbyArrivalRow.calmEtaStyle.color);
    expect(
      countdownText.style?.color,
      isNot(EasySubwayAccessibleColors.statusDestructive),
    );
  });

  test('lib/에서 참조하는 모든 Tabler SVG 자산이 정적·동적 매핑 모두 실제로 존재한다', () {
    final patterns = <RegExp>[
      RegExp(r"AppSvgIcon\.tabler\(\s*'([^']+)'"),
      RegExp(r"svgIconName:\s*'([^']+)'"),
      RegExp(r"leadingIconName:\s*'([^']+)'"),
      RegExp(r"iconName:\s*'([^']+)'"),
      RegExp(r"assets/icons/tabler/([a-z0-9-]+)\.svg"),
    ];
    final referenced = <String>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();
      for (final pattern in patterns) {
        for (final match in pattern.allMatches(content)) {
          referenced.add(match.group(1)!);
        }
      }
    }
    for (final preset in MobilityPreset.values) {
      referenced.add(mobilityPresetSvgIcon(preset));
    }
    for (final pace in WalkingPace.values) {
      referenced.add(walkingPaceSvgIcon(pace));
    }
    for (final constraint in FacilityConstraint.values) {
      referenced.add(facilityConstraintSvgIcon(constraint));
    }
    for (final option in FacilityReportTypeOption.values) {
      referenced.add(option.svgIconName);
    }
    for (final type in const [
      'ELEVATOR',
      'WHEELCHAIR_LIFT',
      'RAMP',
      'ACCESSIBLE_TOILET',
      'NURSING_ROOM',
      'CUSTOMER_CENTER',
      'STATION_OFFICE',
      'OTHER',
    ]) {
      final info = StationFacilityInfo(
        id: 'id-$type',
        stationId: 'station-1',
        exitId: '',
        type: type,
        name: type,
        floorFrom: 'B1',
        floorTo: '1F',
        description: '',
        status: 'NORMAL',
        dataConfidence: 'HIGH',
        lastUpdatedAt: '2026-11-28T00:00:00Z',
      );
      referenced.add(info.layoutSummarySvgIconName);
    }
    expect(referenced, isNotEmpty);
    final missing = <String>[];
    for (final name in referenced) {
      final svgFile = File('assets/icons/tabler/$name.svg');
      if (!svgFile.existsSync() ||
          !svgFile.readAsStringSync().contains('<svg')) {
        missing.add(name);
      }
    }
    expect(
      missing,
      isEmpty,
      reason: 'Missing vendored Tabler SVG assets: $missing',
    );
  });
}

import 'dart:async';
import 'dart:ui' show SemanticsAction, Tristate;

import 'package:easysubway_mobile/features/get_off_alarm/data/get_off_alarm_state_repository.dart';
import 'package:easysubway_mobile/features/get_off_alarm/exact_alarm_permission.dart';
import 'package:easysubway_mobile/features/get_off_alarm/get_off_alarm_controller.dart';
import 'package:easysubway_mobile/features/get_off_alarm/get_off_alarm_notifier.dart';
import 'package:easysubway_mobile/features/get_off_alarm/get_off_alarm_schedule_mode.dart';
import 'package:easysubway_mobile/features/get_off_alarm/get_off_alarm_scheduler.dart';
import 'package:easysubway_mobile/features/get_off_alarm/get_off_alarm_subscription.dart';
import 'package:easysubway_mobile/app/home_screen.dart';
import 'package:easysubway_mobile/features/journey/application/journey_search_controller.dart';
import 'package:easysubway_mobile/features/journey/domain/journey_repository.dart';
import 'package:easysubway_mobile/features/journey/domain/transfer_guide.dart';
import 'package:easysubway_mobile/features/journey/presentation/journey_search_screen.dart';
import 'package:easysubway_mobile/features/route_draft/domain/route_draft.dart';
import 'package:easysubway_mobile/features/stations/domain/station_models.dart';
import 'package:easysubway_mobile/features/stations/domain/station_repositories.dart';
import 'package:easysubway_mobile/core/ui/app_svg_icon.dart';
import 'package:easysubway_mobile/core/ui/line_mark.dart';
import 'package:easysubway_mobile/generated/journey_v3/journey_v3_contract.dart';
import 'package:easysubway_mobile/core/crashlytics/crash_report_redaction.dart';
import 'package:easysubway_mobile/core/crashlytics/crashlytics_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/journey_result_fixture.dart';
import '../../../support/korean_test_font.dart';

void main() {
  test('Home Journey station resolver는 exact ID만 이름으로 해소한다', () async {
    final resolver = journeyAlarmStationNameResolver(
      _StationRepository(_stationDetail('station-destination', '춘천')),
    );

    expect(await resolver('station-destination'), '춘천');

    final mismatched = journeyAlarmStationNameResolver(
      _StationRepository(_stationDetail('station-other', '다른 역')),
    );
    await expectLater(
      mismatched('station-destination'),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets('complete draft는 server-order 후보를 보여주고 exact ID만 선택한다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final repository = _Repository();
    final shared = <String>[];
    await _pumpScreen(
      tester,
      repository: repository,
      mobilityType: 'STANDARD',
      shareInvoker: (text, _) async => shared.add(text),
    );

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    expect(repository.sessionRequests, 1);
    expect(repository.requests, hasLength(1));
    final request = repository.requests.single;
    expect(request.originStationId, 'station-origin');
    expect(request.destinationStationId, 'station-destination');
    expect(request.departure, isA<JourneyDepartureNow>());
    expect(request.timePolicy, TimePolicy.timetableRequired);
    expect(request.walkingPace, WalkingPace.standard);
    expect(request.mobilityProfile, MobilityProfile.standard);
    expect(request.constraintMode, ConstraintMode.none);
    expect(request.maxTransfers, 3);
    expect(request.alternativeCount, 3);
    expect(find.byKey(const Key('journey-summary')), findsOneWidget);
    final second = find.byKey(const Key('journey-criterion-fewestTransfers'));
    final first = find.byKey(const Key('journey-criterion-fastest'));
    expect(first, findsOneWidget);
    expect(second, findsOneWidget);
    // 후보는 서버 순서의 가로 탭이고, 첫 후보가 기본 선택된다.
    expect(tester.getTopLeft(first).dx, lessThan(tester.getTopLeft(second).dx));
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
    expect(find.text('오전 9:00 - 오전 9:05'), findsOneWidget);
    expect(
      tester.getSemantics(first).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    expect(
      tester.getSemantics(second).flagsCollection.isSelected,
      isNot(Tristate.isTrue),
    );
    expect(tester.getSize(second).height, greaterThanOrEqualTo(48));

    final candidateSemantics = tester.getSemantics(second);
    expect(
      candidateSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );
    candidateSemantics.owner!.performAction(
      candidateSemantics.id,
      SemanticsAction.tap,
    );
    await tester.pump();
    expect(
      tester.getSemantics(second).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    expect(find.byKey(const Key('selected-journey-journey-1')), findsOneWidget);
    await tester.pump();
    expect(
      tester.getSemantics(second).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    expect(find.byKey(const Key('selected-journey-detail')), findsOneWidget);
    final entry = find.byKey(const Key('selected-journey-leg-0'));
    final ride = find.byKey(const Key('selected-journey-leg-1'));
    final transfer = find.byKey(const Key('selected-journey-leg-2'));
    final exit = find.byKey(const Key('selected-journey-leg-3'));
    expect(tester.getTopLeft(entry).dy, lessThan(tester.getTopLeft(ride).dy));
    expect(
      tester.getTopLeft(ride).dy,
      lessThan(tester.getTopLeft(transfer).dy),
    );
    expect(
      tester.getTopLeft(transfer).dy,
      lessThan(tester.getTopLeft(exit).dy),
    );
    final shareButton = find.widgetWithText(OutlinedButton, '공유');
    await tester.ensureVisible(shareButton);
    await tester.tap(shareButton);
    await tester.pump();
    expect(shared, hasLength(1));
    expect(shared.single, contains('용산역 → 춘천역'));
    expect(shared.single, contains('5분'));
    expect(shared.single, isNot(contains('카드')));
    expect(shared.single, isNot(contains('journey-1')));
    expect(shared.single, isNot(contains('query-1')));
    expect(shared.single, isNot(contains('bundle-1')));
    expect(shared.single, isNot(contains('station-origin')));
    expect(shared.single, isNot(contains('a' * 64)));

    await tester.pumpWidget(const SizedBox.shrink());
    final single = _Repository()..journeyIds = <String>['journey-only'];
    await _pumpScreen(tester, repository: single);
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journey-summary')), findsOneWidget);
    expect(find.byKey(const Key('journey-criterion-fastest')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('걷는 속도는 표준으로 시작하고 선택마다 exact pace로 다시 검색한다', (tester) async {
    final semantics = tester.ensureSemantics();
    final repository = _Repository();
    await _pumpScreen(tester, repository: repository);

    expect(find.text('느린 걸음'), findsOneWidget);
    expect(find.text('표준 걸음'), findsOneWidget);
    expect(find.text('빠른 걸음'), findsOneWidget);
    final standard = find.byKey(const Key('walking-pace-standard'));
    expect(
      tester.getSemantics(standard).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    for (final pace in <String>['slow', 'standard', 'fast']) {
      expect(
        tester.getSize(find.byKey(Key('walking-pace-$pace'))).height,
        greaterThanOrEqualTo(60),
      );
    }

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    expect(repository.requests.single.walkingPace, WalkingPace.standard);

    await tester.tap(find.byKey(const Key('walking-pace-slow')));
    await tester.pumpAndSettle();
    expect(repository.requests.last.walkingPace, WalkingPace.slow);
    expect(repository.requests.last.mobilityProfile, MobilityProfile.standard);
    expect(repository.requests.last.constraintMode, ConstraintMode.none);

    await tester.tap(find.byKey(const Key('walking-pace-fast')));
    await tester.pumpAndSettle();
    expect(repository.requests.last.walkingPace, WalkingPace.fast);
    expect(repository.requests, hasLength(3));
    semantics.dispose();
  });

  testWidgets('출발 시각 시트는 exact SCHEDULED requestedAt으로 다시 찾고 기존 알림을 먼저 끈다', (
    tester,
  ) async {
    final repository = _Repository();
    final alarm = _AlarmHarness();
    addTearDown(alarm.dispose);
    await _pumpScreen(
      tester,
      repository: repository,
      getOffAlarmController: alarm.controller,
      stationNameResolver: (stationId) async => '$stationId 이름',
    );

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journey-summary')), findsOneWidget);
    await alarm.controller.enable(
      routeId: 'scheduled-selection-alarm',
      stops: [
        GetOffAlarmStop(
          stationId: 'station-destination',
          stationName: '춘천',
          arrivalAt: DateTime.utc(2026, 8, 12),
          kind: GetOffAlarmKind.destination,
        ),
      ],
      transferAlarmEnabled: false,
    );

    final bar = find.byKey(const Key('journey-departure-bar-time'));
    expect(tester.getSize(bar).height, greaterThanOrEqualTo(48));
    expect(find.text('오늘 09:00 출발'), findsOneWidget);

    // 닫으면 아무것도 바꾸지 않는다.
    await tester.tap(bar);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(alarm.notifier.cancelAllCount, 0);
    expect(repository.requests, hasLength(1));

    await tester.tap(bar);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('journey-departure-sheet-confirm')));
    await tester.pumpAndSettle();

    expect(alarm.notifier.cancelAllCount, 1);
    expect(repository.requests, hasLength(2));
    final departure = repository.requests.last.departure;
    expect(departure, isA<JourneyDepartureScheduled>());
    expect(
      (departure as JourneyDepartureScheduled).requestedAt,
      DateTime.utc(2026, 8, 12),
    );
    expect(find.byKey(const Key('journey-summary')), findsOneWidget);

    await tester.tap(bar);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('journey-departure-sheet-now')));
    await tester.pumpAndSettle();
    expect(repository.requests.last.departure, isA<JourneyDepartureNow>());
    expect(find.text('오늘 09:00 출발'), findsOneWidget);
  });

  testWidgets('계단 회피 profile은 REQUIRE_STEP_FREE로 전송한다', (tester) async {
    final repository = _Repository();
    await _pumpScreen(tester, repository: repository, mobilityType: 'LUGGAGE');

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    expect(
      repository.requests.single.mobilityProfile,
      MobilityProfile.noStairs,
    );
    expect(
      repository.requests.single.constraintMode,
      ConstraintMode.requireStepFree,
    );

    final stepFree = _Repository();
    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpScreen(tester, repository: stepFree, mobilityType: 'WHEELCHAIR');
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    expect(stepFree.requests.single.mobilityProfile, MobilityProfile.stepFree);
    expect(
      stepFree.requests.single.constraintMode,
      ConstraintMode.requireStepFree,
    );
  });

  // #441: 서버 계단 없는 대안 결과(backend #471)를 필요한 사용자에게만 구분해 안내한다.
  // 상용 지하철 서비스는 계단회피를 사용자가 고르는 길찾기 옵션으로만 보여 준다(#441 QA).
  testWidgets('일반 이동 프로필 사용자에게는 계단 상태 안내·계단 없는 경로 표시를 하지 않는다', (tester) async {
    final repository = _Repository()
      ..journeyIds = <String>['journey-multileg', 'journey-2']
      ..stairFreeAlternative = const JourneyStairFreeAlternative(
        status: JourneyStairFreeAlternativeStatus.undetermined,
        facilityStatus: JourneyStairFreeFacilityStatus.unobserved,
      );
    await _pumpScreen(tester, repository: repository);

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('journey-criterion-fastest')), findsOneWidget);
    expect(find.byKey(const Key('journey-stair-status-notices')), findsNothing);
    expect(find.textContaining('계단'), findsNothing);
    expect(find.textContaining('엘리베이터 고장'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('계단')), findsNothing);
  });

  testWidgets('계단 없는 경로를 요청한 사용자에게는 계단 없는 경로 표시만 하고 면책 안내는 하지 않는다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final repository = _Repository()
      ..journeyIds = <String>['journey-multileg']
      ..stairFreeAlternative = const JourneyStairFreeAlternative(
        status: JourneyStairFreeAlternativeStatus.included,
        facilityStatus: JourneyStairFreeFacilityStatus.unobserved,
      );
    await _pumpScreen(
      tester,
      repository: repository,
      mobilityType: 'WHEELCHAIR',
    );

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    expect(find.textContaining('반영하지 못했어요'), findsNothing);
    expect(find.textContaining('확인되지 않았어요'), findsNothing);
    expect(find.byKey(const Key('journey-stair-status-notices')), findsNothing);
    expect(find.text('계단 없는 경로'), findsWidgets);
    semantics.dispose();
  });

  for (final (mobilityType, profile) in [
    ('LUGGAGE', MobilityProfile.noStairs),
    ('WHEELCHAIR', MobilityProfile.stepFree),
  ]) {
    testWidgets(
      '$mobilityType 계단 없는 경로 요청이 422면 사실과 일반 경로 보기를 안내하고, 누르면 계단 정보를 함께 보이는 일반 검색을 한다',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final repository = _Repository()
          ..rejectionToThrow = _accessibilityConstraintRejection()
          ..stairFreeAlternative = const JourneyStairFreeAlternative(
            status: JourneyStairFreeAlternativeStatus.undetermined,
            facilityStatus: JourneyStairFreeFacilityStatus.unobserved,
          );
        await _pumpScreen(
          tester,
          repository: repository,
          mobilityType: mobilityType,
        );

        await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
        await tester.pumpAndSettle();

        expect(repository.requests.single.mobilityProfile, profile);
        expect(
          repository.requests.single.constraintMode,
          ConstraintMode.requireStepFree,
        );
        expect(find.text('계단 없이 갈 수 있는 경로를 찾지 못했어요.'), findsOneWidget);
        expect(
          find.text('일반 경로를 볼까요? 환승할 때 계단이 있는지 함께 알려 드려요.'),
          findsOneWidget,
        );
        expect(find.textContaining('검증'), findsNothing);
        final standardRoutes = find.widgetWithText(FilledButton, '일반 경로 보기');
        expect(standardRoutes, findsOneWidget);
        expect(tester.getSize(standardRoutes).height, greaterThanOrEqualTo(48));
        expect(find.widgetWithText(FilledButton, '다시 시도'), findsNothing);

        await tester.tap(standardRoutes);
        await tester.pumpAndSettle();

        expect(repository.requests, hasLength(2));
        // NO_STAIRS는 계약상 NONE과 함께 보낼 수 없다. 두 프로필 모두 계단 없는
        // 경로를 우선 고르는 STEP_FREE + NONE으로 계단 정보를 함께 받는다.
        expect(
          repository.requests.last.mobilityProfile,
          MobilityProfile.stepFree,
        );
        expect(repository.requests.last.constraintMode, ConstraintMode.none);
        expect(
          repository.requests.last.originStationId,
          repository.requests.first.originStationId,
        );
        expect(
          repository.requests.last.destinationStationId,
          repository.requests.first.destinationStationId,
        );
        expect(find.text('계단 없이 갈 수 있는 경로를 찾지 못했어요.'), findsNothing);
        expect(
          find.byKey(const Key('journey-criterion-fastest')),
          findsOneWidget,
        );
        // 확인되지 않은 계단 정보는 면책 문구로 알리지 않는다(#443 QA).
        expect(find.textContaining('계단 정보가 없는'), findsNothing);
        expect(
          find.byKey(const Key('journey-stair-status-notices')),
          findsNothing,
        );
        semantics.dispose();
      },
    );
  }

  testWidgets('일반 경로에도 계단 없는 경로가 없으면 없다고 알린다', (tester) async {
    final repository = _Repository()
      ..rejectionToThrow = _accessibilityConstraintRejection()
      ..stairFreeAlternative = const JourneyStairFreeAlternative(
        status: JourneyStairFreeAlternativeStatus.notFound,
        facilityStatus: JourneyStairFreeFacilityStatus.applied,
      );
    await _pumpScreen(tester, repository: repository, mobilityType: 'LUGGAGE');
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '일반 경로 보기'));
    await tester.pumpAndSettle();

    expect(find.text('계단 없이 갈 수 있는 경로가 없어요'), findsOneWidget);
    expect(find.text('찾은 경로는 모두 환승할 때 계단을 지나요.'), findsOneWidget);
  });

  testWidgets('다른 후보·새 검색은 기존 Journey 알림 취소 성공 뒤에만 전환한다', (tester) async {
    final repository = _Repository();
    final alarm = _AlarmHarness();
    addTearDown(alarm.dispose);
    await _pumpScreen(
      tester,
      repository: repository,
      getOffAlarmController: alarm.controller,
      stationNameResolver: (stationId) async => '$stationId 이름',
      getOffAlarmNow: () => DateTime.utc(2026, 8, 11, 23, 55),
    );
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    final selectedCandidate = find.byKey(
      const Key('journey-criterion-fewestTransfers'),
    );
    await tester.ensureVisible(selectedCandidate);
    await tester.tap(selectedCandidate);
    await tester.pump();
    final alarmToggle = find.byKey(const Key('journey-get-off-alarm-toggle'));
    await tester.ensureVisible(alarmToggle);
    await tester.tap(alarmToggle);
    for (var index = 0; index < 4; index++) {
      await tester.pump();
    }
    await tester.runAsync(
      () => alarm.repository.saved.future.timeout(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();

    alarm.notifier.cancelErrorOnce = StateError('cancel failed');
    final otherCandidate = find.byKey(const Key('journey-criterion-fastest'));
    await tester.ensureVisible(otherCandidate);
    await tester.tap(otherCandidate);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('selected-journey-journey-1')), findsOneWidget);
    expect(find.text('기존 하차 알림을 끄지 못해 경로를 바꾸지 않았어요.'), findsOneWidget);

    final requestsBeforePace = repository.requests.length;
    alarm.notifier.cancelErrorOnce = StateError('cancel failed');
    final slowPace = find.byKey(const Key('walking-pace-slow'));
    await tester.ensureVisible(slowPace);
    await tester.tap(slowPace);
    await tester.pumpAndSettle();
    expect(repository.requests, hasLength(requestsBeforePace));
    expect(
      tester
          .getSemantics(find.byKey(const Key('walking-pace-standard')))
          .flagsCollection
          .isSelected,
      Tristate.isTrue,
    );

    final currentCandidate = find.byKey(
      const Key('journey-criterion-fewestTransfers'),
    );
    await tester.ensureVisible(currentCandidate);
    await tester.tap(currentCandidate);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('journey-alarm-transition-error')),
      findsNothing,
    );

    final requestsBefore = repository.requests.length;
    alarm.notifier.cancelErrorOnce = StateError('cancel failed');
    final searchButton = find.widgetWithText(FilledButton, '경로 찾기');
    await tester.ensureVisible(searchButton);
    await tester.tap(searchButton);
    await tester.pumpAndSettle();

    expect(repository.requests, hasLength(requestsBefore));
    expect(find.byKey(const Key('selected-journey-journey-1')), findsOneWidget);

    final nextCandidate = find.byKey(const Key('journey-criterion-fastest'));
    alarm.notifier.cancelBarrier = Completer<void>();
    await tester.ensureVisible(nextCandidate);
    await tester.tap(nextCandidate);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    alarm.notifier.cancelBarrier!.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('selected-journey-journey-2')), findsOneWidget);
    expect(alarm.repository.active, isNull);
  });

  testWidgets('세션 발급 중에는 검색 진행 상태를 보여준다', (tester) async {
    final repository = _Repository();
    final session = Completer<JourneySessionResponse>();
    repository.sessionCompleter = session;
    await _pumpScreen(tester, repository: repository);

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    session.complete(buildFixtureJourneySessionResponse());
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journey-summary')), findsOneWidget);
  });

  testWidgets('validUntil 만료는 후보·선택 상세·공유 claim을 함께 제거한다', (tester) async {
    var current = DateTime.now().toUtc();
    final repository = _Repository()..responseNow = current;
    await _pumpScreen(
      tester,
      repository: repository,
      journeyNow: () => current,
    );

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('journey-criterion-fewestTransfers')),
    );
    await tester.pump();

    expect(find.byKey(const Key('journey-summary')), findsOneWidget);
    expect(find.byKey(const Key('selected-journey-detail')), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, '공유'), findsOneWidget);

    current = current.add(const Duration(minutes: 5));
    await tester.pump(const Duration(minutes: 5));

    expect(find.byKey(const Key('journey-summary')), findsNothing);
    expect(find.byKey(const Key('selected-journey-detail')), findsNothing);
    expect(find.widgetWithText(OutlinedButton, '공유'), findsNothing);
    expect(find.widgetWithText(FilledButton, '다시 시도'), findsOneWidget);
  });

  testWidgets('resume은 forward clock correction 뒤 stale Journey claim을 제거한다', (
    tester,
  ) async {
    var current = DateTime.now().toUtc();
    final repository = _Repository()..responseNow = current;
    await _pumpScreen(
      tester,
      repository: repository,
      journeyNow: () => current,
    );

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journey-summary')), findsOneWidget);

    current = current.add(const Duration(minutes: 6));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(find.byKey(const Key('journey-summary')), findsNothing);
    expect(find.widgetWithText(FilledButton, '다시 시도'), findsOneWidget);
  });

  testWidgets('incomplete draft는 request를 만들지 않는다', (tester) async {
    final incomplete = _Repository();
    await _pumpScreen(
      tester,
      repository: incomplete,
      draft: const RouteDraft.empty(),
    );
    expect(find.text('출발역과 도착역을 다시 확인해 주세요.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(incomplete.requests, isEmpty);
  });

  testWidgets(
    'waypoint draft는 viaStationId를 포함하여 request를 전송하고 waypointLabel을 렌더링한다',
    (tester) async {
      final waypoint = _Repository();
      await _pumpScreen(
        tester,
        repository: waypoint,
        draft: _completeDraft(waypoint: _station('station-waypoint', '서울')),
      );
      expect(find.text('서울역'), findsOneWidget);
      expect(find.bySemanticsLabel('경유 서울역'), findsOneWidget);
      expect(find.text('출발역과 도착역을 다시 확인해 주세요.'), findsNothing);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );

      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();

      expect(waypoint.requests, hasLength(1));
      expect(waypoint.requests.single.viaStationId, 'station-waypoint');
      expect(waypoint.requests.single.originStationId, 'station-origin');
      expect(
        waypoint.requests.single.destinationStationId,
        'station-destination',
      );
    },
  );

  testWidgets('failure는 안전한 retry만 노출하고 명시 retry가 새 search를 실행한다', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      shareChannel,
      (_) async => throw PlatformException(code: 'share_failed'),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        shareChannel,
        null,
      ),
    );
    final repository = _Repository()..failuresRemaining = 1;
    final alarm = _AlarmHarness();
    final crashlytics = _RecordingCrashlytics();
    replaceCrashlyticsGatewayForTest(crashlytics);
    addTearDown(resetCrashlyticsGateway);
    addTearDown(alarm.dispose);
    await _pumpScreen(
      tester,
      repository: repository,
      getOffAlarmController: alarm.controller,
      stationNameResolver: (stationId) async => '$stationId 이름',
    );

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, '다시 시도'), findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
    expect(
      tester.getSize(find.widgetWithText(FilledButton, '다시 시도')).height,
      greaterThanOrEqualTo(48),
    );
    expect(tester.takeException(), isNull);
    expect(crashlytics.errors, hasLength(1));
    expect(crashlytics.fatalFlags, <bool>[false]);
    expect(crashlytics.errors.single, isA<SanitizedCrashException>());
    expect(crashlytics.payload, contains('subsystem=app-report'));
    expect(crashlytics.payload, isNot(contains('private')));
    expect(crashlytics.payload, isNot(contains('station-origin')));
    expect(crashlytics.payload, isNot(contains('station-destination')));

    await alarm.controller.enable(
      routeId: 'retry-alarm',
      stops: [
        GetOffAlarmStop(
          stationId: 'station-destination',
          stationName: '춘천',
          arrivalAt: DateTime.utc(2026, 8, 12, 0, 30),
          kind: GetOffAlarmKind.destination,
        ),
      ],
      transferAlarmEnabled: false,
    );

    await tester.tap(find.widgetWithText(FilledButton, '다시 시도'));
    await tester.pumpAndSettle();

    expect(alarm.notifier.cancelAllCount, 1);
    expect(repository.sessionRequests, 1);
    expect(repository.requests, hasLength(2));
    expect(
      repository.requests.map((request) => request.walkingPace),
      everyElement(WalkingPace.standard),
    );
    expect(find.byKey(const Key('journey-summary')), findsOneWidget);
    final candidate = find.byKey(
      const Key('journey-criterion-fewestTransfers'),
    );
    await tester.ensureVisible(candidate);
    await tester.tap(candidate);
    await tester.pump();
    final shareButton = find.widgetWithText(OutlinedButton, '공유');
    await tester.ensureVisible(shareButton);
    await tester.tap(shareButton);
    await tester.pump();
    expect(find.text('경로 요약을 공유하지 못했어요.'), findsOneWidget);
    expect(
      tester.getSemantics(candidate).flagsCollection.isSelected,
      Tristate.isTrue,
    );
  });

  testWidgets('노외 환승은 시간에 따라 3단계 배지(녹색, 주황색, 빨간색) 및 분리 요금을 렌더링한다', (
    tester,
  ) async {
    // 배지는 선택한 경로의 환승 노드에 붙는다. 환승 시간마다 한 경로씩 찾는다.
    for (final (id, key, label) in <(String, String, String)>[
      ('journey-oos-green', 'out-of-station-badge-green', '노외 환승 (여유)'),
      ('journey-oos-amber', 'out-of-station-badge-amber', '노외 환승 (주의)'),
      ('journey-oos-red', 'out-of-station-badge-red', '노외 환승 (시간 초과)'),
    ]) {
      await _searchSingleJourney(tester, id);
      expect(find.byKey(Key(key)), findsOneWidget, reason: id);
      expect(find.text(label), findsOneWidget, reason: id);
    }

    // 재승차 운임은 금액 없이 사실만 표시한다. 금액은 여정 총운임(fare)에만 있다(backend#444).
    expect(find.text('추가 요금 +1,400원'), findsNothing);
    expect(find.textContaining('추가 요금'), findsNothing);
  });

  testWidgets('재승차(farePenaltyApplies)면 환승 노드에 "재승차 운임 발생"만 표시한다', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    const notice = Key('reboarding-fare-notice');
    for (final id in <String>['journey-oos-green', 'journey-oos-amber']) {
      await _searchSingleJourney(tester, id);
      expect(find.byKey(notice), findsNothing, reason: '$id: 재승차 아님');
      expect(find.text('재승차 운임 발생'), findsNothing);
    }

    await _searchSingleJourney(tester, 'journey-oos-red');
    expect(find.byKey(notice), findsOneWidget);
    expect(find.text('재승차 운임 발생'), findsOneWidget);
    expect(find.bySemanticsLabel('재승차 운임 발생'), findsOneWidget);
    expect(find.textContaining('원'), findsNothing);
    expect(
      find.byKey(const Key('out-of-station-fare-breakdown')),
      findsNothing,
    );
    handle.dispose();
  });

  testWidgets(
    '기후동행카드 등 정기권 보유 시(hasUnlimitedTransitPass: true) 빨간색 배지 대신 우회 텍스트를 렌더링한다',
    (tester) async {
      final repository = _Repository();
      repository.journeyIds = <String>['journey-oos-red'];
      await _pumpScreen(
        tester,
        repository: repository,
        hasUnlimitedTransitPass: true,
      );

      await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('out-of-station-badge-red')), findsNothing);
      expect(
        find.byKey(const Key('out-of-station-badge-pass-override')),
        findsWidgets,
      );
      expect(find.text('노외 환승 (기후동행카드 적용)'), findsWidgets);
    },
  );

  testWidgets(
    '선택 경로 상세(selected-journey-detail)는 각 ride leg의 노선과 승하차역을 바인딩한다',
    (tester) async {
      final repository = _Repository();
      await _pumpScreen(
        tester,
        repository: repository,
        stationNameResolver: (stationId) async => switch (stationId) {
          'station-origin' => '시청역',
          'station-transfer' => '종로3가역',
          'station-destination' => '동대문역',
          _ => '$stationId 이름',
        },
      );

      await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
      await tester.pumpAndSettle();

      // 기본 선택(최단시간 journey-2)의 승차 단계는 모르는 노선 ID를 그대로 보여 준다.
      expect(find.text('line-private 시청역', findRichText: true), findsOneWidget);
      expect(find.textContaining('2호선', findRichText: true), findsNothing);

      await tester.tap(
        find.byKey(const Key('journey-criterion-fewestTransfers')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('selected-journey-detail')), findsOneWidget);
      // 승차 단계는 노선명과 승차역, 하차 단계는 하차역에 바인딩된다.
      final ride = find.byKey(const Key('selected-journey-leg-1'));
      expect(
        find.descendant(
          of: ride,
          matching: find.text('2호선 시청역', findRichText: true),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: ride,
          matching: find.text('종로3가역', findRichText: true),
        ),
        findsOneWidget,
      );
      // 출발·도착 도보와 환승은 걷는 시간 줄이다.
      expect(
        find.descendant(
          of: find.byKey(const Key('selected-journey-leg-0')),
          matching: find.text('승강장까지 도보 1분'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('selected-journey-leg-2')),
          matching: find.text('도보 1분'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('selected-journey-leg-3')),
          matching: find.text('출구까지 도보 1분'),
        ),
        findsOneWidget,
      );
      // 구간 막대의 노선 원은 공용 마크 위젯이 노선색 막대 위에 흰 면으로 그린다.
      final mark = tester.widget<LineMark>(
        find.descendant(
          of: find.byKey(const Key('journey-segment-bar')),
          matching: find.byType(LineMark),
        ),
      );
      expect(mark.label, '2');
      expect(mark.onLineColor, isTrue);
    },
  );

  testWidgets(
    '백엔드 거절 응답(JourneyRejectedFailure) 시 canonicalKoreanCopy를 노출하고 FORBIDDEN 처분이면 재시도를 차단한다',
    (tester) async {
      final repository = _Repository();
      final error = JourneyV3Error(
        contractVersion: JourneyErrorContractVersion.journeyErrorV1,
        requestId: '01K1Y000000000000000000000',
        code: JourneyErrorCode.stationNotFound,
        retryable: false,
        occurredAt: DateTime.utc(2026, 8, 12),
      );
      final disposition = JourneyErrorDispositions.lookup(
        JourneyOperation.searchJourneys,
        404,
        JourneyErrorCode.stationNotFound,
      );
      repository.rejectionToThrow = JourneyRejectedFailure(
        JourneyOperation.searchJourneys,
        statusCode: 404,
        error: error,
        disposition: disposition,
      );

      await _pumpScreen(tester, repository: repository);
      await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
      await tester.pumpAndSettle();

      // 서버의 정규화된 한국어 오류 메시지 노출 확인
      expect(find.text('선택한 역 정보를 찾을 수 없어요.'), findsOneWidget);
      // FORBIDDEN 처분이므로 '다시 시도' 버튼은 노출되지 않음
      expect(find.widgetWithText(FilledButton, '다시 시도'), findsNothing);
      // 대신 홈으로 돌아가거나 조건을 재선택하는 액션 버튼 노출
      expect(
        find.byKey(const Key('journey-failure-action-button')),
        findsOneWidget,
      );
    },
  );

  testWidgets('origin 또는 destination과 동일한 waypoint draft는 request를 차단한다', (
    tester,
  ) async {
    final repository = _Repository();
    await _pumpScreen(
      tester,
      repository: repository,
      draft: _completeDraft(waypoint: _station('station-origin', '출발역과동일')),
    );

    expect(find.text('출발역과 도착역을 다시 확인해 주세요.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(repository.requests, isEmpty);
  });

  testWidgets('출발 시각 시트의 막차는 Profile V1 LAST_CONNECTION 쿼리를 실행한다', (
    tester,
  ) async {
    final repository = _Repository();
    await _pumpScreen(tester, repository: repository);

    await tester.tap(find.byKey(const Key('journey-departure-bar-time')));
    await tester.pumpAndSettle();
    final lastTrain = find.byKey(
      const Key('journey-departure-sheet-mode-lastTrain'),
    );
    expect(tester.getSize(lastTrain).height, greaterThanOrEqualTo(48));
    await tester.tap(lastTrain);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(lastTrain).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    await tester.tap(find.byKey(const Key('journey-departure-sheet-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('오늘 막차'), findsOneWidget);
    expect(repository.profileRequests, isEmpty);

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    expect(repository.profileRequests, hasLength(1));
    final profileReq = repository.profileRequests.single;
    expect(profileReq.originStationId, 'station-origin');
    expect(profileReq.destinationStationId, 'station-destination');
    expect(profileReq.temporalQuery, isA<JourneyLastConnectionQuery>());
    final temporal = profileReq.temporalQuery as JourneyLastConnectionQuery;
    expect(temporal.serviceDate, '2026-08-12');
    expect(find.byKey(const Key('journey-summary')), findsOneWidget);
    // 막차는 서버 기준 시각이 없는 프로필 검색이라 기준 시각 줄을 그리지 않는다.
    expect(find.byKey(const Key('journey-basis-row')), findsNothing);
  });

  testWidgets('경로 입력 카드는 출발·경유·도착 점과 시간 줄을 보여 준다', (tester) async {
    final repository = _Repository();
    var swapCount = 0;
    var clearWaypointCount = 0;
    await _pumpScreen(
      tester,
      repository: repository,
      draft: _completeDraft(waypoint: _station('station-waypoint', '가평')),
      onSwapOriginDestination: () => swapCount++,
      onClearWaypoint: () => clearWaypointCount++,
    );

    for (final role in ['origin', 'waypoint', 'destination']) {
      expect(find.byKey(Key('journey-route-dot-$role')), findsOneWidget);
    }
    expect(find.text('출발'), findsNothing);
    expect(find.text('용산역'), findsOneWidget);
    expect(find.text('가평역'), findsOneWidget);
    expect(find.text('춘천역'), findsOneWidget);
    expect(find.bySemanticsLabel('출발 용산역'), findsOneWidget);
    expect(find.bySemanticsLabel('경유 가평역'), findsOneWidget);
    expect(find.bySemanticsLabel('도착 춘천역'), findsOneWidget);
    expect(find.byKey(const Key('journeyRouteSwapButton')), findsOneWidget);
    expect(find.byKey(const Key('journeyWaypointClearButton')), findsOneWidget);
    expect(find.byKey(const Key('journey-departure-bar-time')), findsOneWidget);
    expect(find.byKey(const Key('journey-departure-bar-next')), findsOneWidget);

    await tester.tap(find.byKey(const Key('journeyRouteSwapButton')));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('출발 춘천역'), findsOneWidget);
    expect(find.bySemanticsLabel('도착 용산역'), findsOneWidget);
    expect(swapCount, 1);

    await tester.tap(find.byKey(const Key('journeyWaypointClearButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journey-route-dot-waypoint')), findsNothing);
    expect(find.byKey(const Key('journeyWaypointClearButton')), findsNothing);
    expect(clearWaypointCount, 1);

    await _pumpScreen(
      tester,
      repository: repository,
      draft: _completeDraft(waypoint: _station('station-waypoint', '가평')),
      onSwapOriginDestination: () => swapCount++,
      onClearWaypoint: () => clearWaypointCount++,
    );
    expect(find.bySemanticsLabel('경유 가평역'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    expect(repository.requests, hasLength(1));

    await tester.tap(find.byKey(const Key('journeyRouteSwapButton')));
    await tester.pumpAndSettle();
    expect(swapCount, 2);
    expect(repository.requests, hasLength(2));
    expect(repository.requests.last.originStationId, 'station-destination');
    expect(repository.requests.last.destinationStationId, 'station-origin');

    await tester.tap(find.byKey(const Key('journeyWaypointClearButton')));
    await tester.pumpAndSettle();
    expect(clearWaypointCount, 2);
    expect(repository.requests, hasLength(3));
    expect(find.byKey(const Key('journey-route-dot-waypoint')), findsNothing);
  });

  testWidgets('journey search는 다중 구간 환승 경로에서 계단 없는 경로 표시, 경강선 노선명을 지원한다', (
    tester,
  ) async {
    final repository = _Repository()..journeyIds = ['journey-multileg'];
    await _pumpScreen(
      tester,
      repository: repository,
      mobilityType: 'WHEELCHAIR',
    );

    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    // 탭 라벨과 요약 표시 두 곳(#441 QA: 계단 없는 경로가 필요한 사용자에게만).
    expect(find.text('계단 없는 경로'), findsNWidgets(2));
    expect(find.textContaining('경강선', findRichText: true), findsOneWidget);
    expect(find.textContaining('2호선', findRichText: true), findsOneWidget);

    // 서버가 칸-문을 주지 않으면 탑승 위치 안내를 만들지 않는다.
    expect(find.textContaining('빠른 환승'), findsNothing);
    expect(find.textContaining('가까운 문'), findsNothing);
    expect(find.textContaining('빠른 하차'), findsNothing);
  });

  testWidgets('최소환승 탭과 방향역 ID가 없는 여정 레그가 정상 렌더링된다', (tester) async {
    final repository = _Repository()
      ..journeyIds = <String>['journey-1', 'journey-least-transfer'];
    await _pumpScreen(tester, repository: repository, mobilityType: 'STANDARD');
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    expect(find.text('최단시간'), findsOneWidget);
    expect(find.text('최소환승'), findsOneWidget);
    expect(find.textContaining('방면'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('journey-criterion-fewestTransfers')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('selected-journey-leg-1')), findsOneWidget);
    expect(find.textContaining('방면'), findsNothing);
  });

  testWidgets('(9) 경로 탭: 첫 후보를 기본 선택하고 탭을 바꾸면 상세가 바뀐다', (tester) async {
    final semantics = tester.ensureSemantics();
    final repository = _Repository()
      ..journeyIds = <String>['journey-spec', 'journey-spec-express'];
    await _pumpScreen(
      tester,
      repository: repository,
      stationNameResolver: _specStationName,
    );
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    final specTab = find.byKey(const Key('journey-criterion-fastest'));
    final expressTab = find.byKey(
      const Key('journey-criterion-fewestTransfers'),
    );
    expect(
      tester.getSemantics(specTab).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    expect(
      tester.getSemantics(expressTab).flagsCollection.isSelected,
      isNot(Tristate.isTrue),
    );
    expect(find.text('최단시간'), findsOneWidget);
    expect(find.text('최소환승'), findsOneWidget);
    expect(find.text('최저요금'), findsNothing);
    // 일반 이동 프로필이면 계단 없는 경로 표시를 하지 않는다(#441 QA).
    expect(find.text('계단 없는 경로'), findsNothing);
    final detail = find.byKey(const Key('selected-journey-detail'));
    expect(
      find.descendant(
        of: detail,
        matching: find.text('35분', findRichText: true),
      ),
      findsOneWidget,
    );
    expect(find.text('오전 9:00 - 오전 9:35'), findsOneWidget);
    expect(find.text('1,550원'), findsOneWidget);
    expect(find.text('빠른 환승: 3-2'), findsOneWidget);
    expect(find.textContaining('계단'), findsNothing);

    await tester.tap(expressTab);
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(expressTab).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    expect(
      tester.getSemantics(specTab).flagsCollection.isSelected,
      isNot(Tristate.isTrue),
    );
    expect(
      find.descendant(
        of: detail,
        matching: find.text('40분', findRichText: true),
      ),
      findsOneWidget,
    );
    expect(find.text('오전 9:01 - 오전 9:41'), findsOneWidget);
    // 운임이 없으면 운임 칸만 빠진다.
    expect(
      find.descendant(
        of: find.byKey(const Key('journey-summary')),
        matching: find.textContaining('원'),
      ),
      findsNothing,
    );
    expect(find.textContaining('계단'), findsNothing);
    expect(find.text('급행'), findsOneWidget);
    expect(find.text('중앙보훈병원역 방면'), findsOneWidget);
    expect(find.text('빠른 환승: 3-2'), findsNothing);
    semantics.dispose();
  });

  testWidgets('(10) 정차역 토글은 경유역을 펼치고 접으며, 1개 역 이동은 펼침이 없다', (tester) async {
    final semantics = tester.ensureSemantics();
    final repository = _Repository()..journeyIds = <String>['journey-spec'];
    await _pumpScreen(
      tester,
      repository: repository,
      stationNameResolver: _specStationName,
    );
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    final toggle = find.byKey(const Key('journey-ride-stops-toggle-1'));
    expect(toggle, findsOneWidget);
    expect(
      find.descendant(of: toggle, matching: find.text('5개 역 이동 · 12분')),
      findsOneWidget,
    );
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
    expect(find.text('역삼역'), findsNothing);
    var toggleSemantics = tester.getSemantics(toggle);
    expect(toggleSemantics.flagsCollection.isButton, isTrue);
    expect(toggleSemantics.flagsCollection.isExpanded, Tristate.isFalse);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    for (final (name, time) in <(String, String)>[
      ('역삼역', '09:05'),
      ('선릉역', '09:07'),
      ('삼성역', '09:09'),
      ('종합운동장역', '09:12'),
    ]) {
      expect(find.text(name), findsOneWidget);
      expect(find.text(time), findsOneWidget);
    }
    toggleSemantics = tester.getSemantics(toggle);
    expect(toggleSemantics.flagsCollection.isExpanded, Tristate.isTrue);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('역삼역'), findsNothing);
    expect(
      tester.getSemantics(toggle).flagsCollection.isExpanded,
      Tristate.isFalse,
    );

    // 둘째 탑승은 정차역이 탑승·하차역뿐이라 펼침 없이 문구만 둔다.
    expect(find.byKey(const Key('journey-ride-stops-toggle-3')), findsNothing);
    expect(find.text('1개 역 이동 · 8분'), findsOneWidget);
    semantics.dispose();
  });

  group('환승 이동 안내 단계(국토교통부 원문)', () {
    const gyodaeKey = TransferGuideKey(
      stationId: 'st-gyodae',
      fromLineId: 'line-2',
      fromPrevStationId: 'st-sports',
      toLineId: 'line-3',
      toNextStationId: 'st-yangjae',
    );
    const steps = <String>[
      '1) 방배 방면 승강장 하차',
      '2) 3호선 환승 엘리베이터 탑승',
      '3) 3호선 양재 방면 승강장으로 이동',
    ];

    Future<void> search(
      WidgetTester tester,
      _TransferGuideRepository guides,
    ) async {
      final repository = _Repository()..journeyIds = <String>['journey-spec'];
      await _pumpScreen(
        tester,
        repository: repository,
        stationNameResolver: _specStationName,
        transferGuideRepository: guides,
      );
      await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
      await tester.pumpAndSettle();
    }

    testWidgets('행이 있으면 환승 노드 아래에 접힌 토글이 생기고 펼치면 원문이 나온다', (tester) async {
      final guides = _TransferGuideRepository({gyodaeKey: steps});
      await search(tester, guides);

      expect(guides.requested, [gyodaeKey]);
      expect(find.text('도보 3분'), findsOneWidget);
      final toggle = find.byKey(const Key('journey-transfer-guide-toggle-2'));
      expect(toggle, findsOneWidget);
      for (final step in steps) {
        expect(find.text(step), findsNothing);
      }

      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      for (final step in steps) {
        expect(find.text(step), findsOneWidget);
      }
      expect(find.text('도보 3분'), findsOneWidget);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text(steps.first), findsNothing);
    });

    testWidgets('같은 여정 ID로 다른 환승이 오면 이전 검색의 문장을 붙이지 않는다', (tester) async {
      const otherKey = TransferGuideKey(
        stationId: 'st-gyodae',
        fromLineId: 'line-2',
        fromPrevStationId: 'st-sports',
        toLineId: 'line-3',
        toNextStationId: 'st-ogeum',
      );
      final guides = _TransferGuideRepository({gyodaeKey: steps});
      final repository = _Repository()..journeyIds = <String>['journey-spec'];
      await _pumpScreen(
        tester,
        repository: repository,
        stationNameResolver: _specStationName,
        transferGuideRepository: guides,
      );
      await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('journey-transfer-guide-toggle-2')),
        findsOneWidget,
      );

      // 같은 journeyId, 같은 leg 위치인데 다음 탑승의 둘째 정차역이 다르다.
      repository.specLastStop = 'st-ogeum';
      await tester.tap(find.byKey(const Key('walking-pace-slow')));
      await tester.pumpAndSettle();

      expect(guides.requested, [gyodaeKey, otherKey]);
      expect(
        find.byKey(const Key('journey-transfer-guide-toggle-2')),
        findsNothing,
      );
      expect(find.text('도보 3분'), findsOneWidget);
    });

    testWidgets('행이 없으면 현재 환승 노드만 있고 추가 문구가 없다', (tester) async {
      final guides = _TransferGuideRepository(const {});
      await search(tester, guides);

      expect(guides.requested, [gyodaeKey]);
      expect(find.text('도보 3분'), findsOneWidget);
      expect(
        find.byKey(const Key('journey-transfer-guide-toggle-2')),
        findsNothing,
      );
      expect(find.textContaining('이동 방법'), findsNothing);
      expect(find.textContaining('정보 없음'), findsNothing);
    });

    testWidgets('조회가 실패해도 환승 노드는 그대로이고 추가 문구가 없다', (tester) async {
      final crashlytics = _RecordingCrashlytics();
      replaceCrashlyticsGatewayForTest(crashlytics);
      addTearDown(resetCrashlyticsGateway);
      final guides = _TransferGuideRepository(const {})
        ..failure = StateError('x');
      await search(tester, guides);

      expect(crashlytics.errors, hasLength(1));
      expect(crashlytics.fatalFlags, <bool>[false]);

      expect(find.text('도보 3분'), findsOneWidget);
      expect(
        find.byKey(const Key('journey-transfer-guide-toggle-2')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('저장소가 없으면 조회하지 않고 현재 화면 그대로다', (tester) async {
      final repository = _Repository()..journeyIds = <String>['journey-spec'];
      await _pumpScreen(
        tester,
        repository: repository,
        stationNameResolver: _specStationName,
      );
      await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
      await tester.pumpAndSettle();

      expect(find.text('도보 3분'), findsOneWidget);
      expect(
        find.byKey(const Key('journey-transfer-guide-toggle-2')),
        findsNothing,
      );
    });

    testWidgets('스크린리더는 환승 노드, 토글, 단계 순서로 읽는다', (tester) async {
      final semantics = tester.ensureSemantics();
      final guides = _TransferGuideRepository({gyodaeKey: steps});
      await search(tester, guides);
      final toggle = find.byKey(const Key('journey-transfer-guide-toggle-2'));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();

      final labels = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      final indexes = [
        labels.indexOf('교대 환승, 도보 3분, 환승 대기 8분'),
        labels.indexOf('이동 방법 3단계'),
        for (final step in steps) labels.indexOf(step),
      ];
      expect(indexes, everyElement(greaterThanOrEqualTo(0)));
      expect(indexes, [...indexes]..sort());
      semantics.dispose();
    });
  });

  testWidgets('(11)(12) 구간 막대·탭·요약·타임라인 Semantics 라벨이 정확하다', (tester) async {
    final semantics = tester.ensureSemantics();
    final repository = _Repository()
      ..journeyIds = <String>['journey-spec', 'journey-spec-express'];
    await _pumpScreen(
      tester,
      repository: repository,
      stationNameResolver: _specStationName,
    );
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(
        '구간: 도보 2분, 2호선 강남 09:03 출발 12분, 환승 도보 3분, '
        '3호선 교대 09:26 출발 8분, 도보 1분',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('최단시간'), findsOneWidget);
    expect(find.bySemanticsLabel('최소환승'), findsOneWidget);
    expect(find.bySemanticsLabel('막차'), findsOneWidget);
    expect(
      find.bySemanticsLabel('35분 소요, 오전 9시 0분 출발, 오전 9시 35분 도착, 환승 1회, 1,550원'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        '2호선 교대역 방면 탑승, 09:03 출발, 빠른 환승 3호차 2번 문, 5개 역 이동, 12분',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('2호선 강남역'), findsOneWidget);
    expect(find.bySemanticsLabel('교대역 하차, 09:15 도착'), findsOneWidget);
    expect(find.bySemanticsLabel('09:03 출발 열차'), findsOneWidget);
    expect(find.bySemanticsLabel('강남, 09:00 출발, 승강장까지 도보 2분'), findsOneWidget);
    expect(find.bySemanticsLabel('교대 환승, 도보 3분, 환승 대기 8분'), findsOneWidget);
    // 노드 원 안의 노선 번호는 장식이라 따로 읽지 않는다.
    expect(find.bySemanticsLabel('2'), findsNothing);
    expect(find.bySemanticsLabel('양재, 09:35 도착, 출구까지 도보 1분'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('journey-criterion-fewestTransfers')),
    );
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel('9호선 급행 중앙보훈병원역 방면 탑승, 09:04 출발, 2개 역 이동, 10분'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('40분 소요, 오전 9시 1분 출발, 오전 9시 41분 도착, 환승 없음'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('(13) 글자 2.0배에서 탭·요약·타임라인이 overflow 없이 48dp 터치 영역을 지킨다', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final repository = _Repository()
      ..journeyIds = <String>['journey-spec', 'journey-spec-express'];
    await _pumpScreen(
      tester,
      repository: repository,
      mobilityType: 'WHEELCHAIR',
      stationNameResolver: _specStationName,
    );
    final search = find.widgetWithText(FilledButton, '경로 찾기');
    await tester.ensureVisible(search);
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    for (final key in <String>[
      'journey-criterion-fastest',
      'journey-criterion-fewestTransfers',
      'journey-last-train-tab',
      'journey-departure-bar-time',
      'journey-departure-bar-next',
    ]) {
      final target = find.byKey(Key(key));
      expect(
        tester.getSize(target).height,
        greaterThanOrEqualTo(48),
        reason: key,
      );
      expect(
        tester.getSize(target).width,
        greaterThanOrEqualTo(48),
        reason: key,
      );
    }
    final toggle = find.byKey(const Key('journey-ride-stops-toggle-1'));
    await tester.ensureVisible(toggle);
    expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final expressTab = find.byKey(
      const Key('journey-criterion-fewestTransfers'),
    );
    await tester.ensureVisible(expressTab);
    await tester.tap(expressTab);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  // 구간 막대의 알약 마크(경의중앙)는 좁은 폭과 큰 글자에서도 자기 글자 폭 아래로
  // 눌리지 않고, 막대는 줄을 바꿔 넘치지 않는다.
  for (final scale in [2.0, 3.0]) {
    testWidgets('글자 $scale배 300dp 구간 막대의 알약 마크는 글자 폭보다 눌리지 않는다', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(300, 915) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpScreen(
        tester,
        repository: _Repository()
          ..journeyIds = <String>['journey-spec-pill-line'],
        mobilityType: 'WHEELCHAIR',
        stationNameResolver: _specStationName,
      );
      final search = find.widgetWithText(FilledButton, '경로 찾기');
      await tester.ensureVisible(search);
      await tester.tap(search);
      await tester.pumpAndSettle();

      final mark = find
          .descendant(
            of: find.byKey(const Key('journey-segment-bar')),
            matching: find.byType(LineMark),
          )
          .first;
      await tester.ensureVisible(mark);
      final pill = tester.renderObject<RenderBox>(mark);
      expect(pill.size.width, pill.getMinIntrinsicWidth(double.infinity));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('공유 문구는 운임이 있을 때만 운임을 넣는다', (tester) async {
    final repository = _Repository()
      ..journeyIds = <String>['journey-spec', 'journey-spec-express'];
    final shared = <String>[];
    await _pumpScreen(
      tester,
      repository: repository,
      stationNameResolver: _specStationName,
      shareInvoker: (text, _) async => shared.add(text),
    );
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    final shareButton = find.widgetWithText(OutlinedButton, '공유');
    await tester.ensureVisible(shareButton);
    await tester.tap(shareButton);
    await tester.pump();
    expect(shared.last, '용산역 → 춘천역\n35분 · 환승 1회 · 1,550원 · 09:35 도착');

    final expressTab = find.byKey(
      const Key('journey-criterion-fewestTransfers'),
    );
    await tester.ensureVisible(expressTab);
    await tester.tap(expressTab);
    await tester.pumpAndSettle();
    await tester.ensureVisible(shareButton);
    await tester.tap(shareButton);
    await tester.pump();
    expect(shared.last, '용산역 → 춘천역\n40분 · 환승 없음 · 09:41 도착');
  });

  testWidgets('계단 없는 경로를 요청한 사용자의 공유 문구에는 계단 정보를 쉬운 말로 넣는다', (tester) async {
    final repository = _Repository()
      ..journeyIds = <String>['journey-spec', 'journey-spec-express'];
    final shared = <String>[];
    await _pumpScreen(
      tester,
      repository: repository,
      mobilityType: 'WHEELCHAIR',
      stationNameResolver: _specStationName,
      shareInvoker: (text, _) async => shared.add(text),
    );
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();

    final shareButton = find.widgetWithText(OutlinedButton, '공유');
    await tester.ensureVisible(shareButton);
    await tester.tap(shareButton);
    await tester.pump();
    expect(shared.last, '용산역 → 춘천역\n35분 · 환승 1회 · 1,550원 · 09:35 도착');

    final expressTab = find.byKey(
      const Key('journey-criterion-fewestTransfers'),
    );
    await tester.ensureVisible(expressTab);
    await tester.tap(expressTab);
    await tester.pumpAndSettle();
    await tester.ensureVisible(shareButton);
    await tester.tap(shareButton);
    await tester.pump();
    expect(shared.last, '용산역 → 춘천역\n40분 · 환승 없음 · 09:41 도착 · 계단 없는 경로');
  });

  testWidgets(
    '경로 찾기 앱바는 Tabler arrow-left를 쓰고 느린 걸음은 clock 아이콘으로 휠체어 안내와 구분된다',
    (tester) async {
      await _pumpScreen(
        tester,
        repository: _Repository(),
        mobilityType: 'WHEELCHAIR',
      );

      final backFinder = find.byKey(const Key('journeySearchBackButton'));
      expect(backFinder, findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      final backSvg = tester.widget<AppSvgIcon>(
        find.descendant(of: backFinder, matching: find.byType(AppSvgIcon)),
      );
      expect(backSvg.assetPath, 'assets/icons/tabler/arrow-left.svg');

      final slowTabSvg = tester.widget<AppSvgIcon>(
        find.descendant(
          of: find.byKey(const Key('walking-pace-slow')),
          matching: find.byType(AppSvgIcon),
        ),
      );
      expect(slowTabSvg.assetPath, 'assets/icons/tabler/clock.svg');

      final guideTitle = find.text('휠체어 이용 동선 우선');
      await tester.ensureVisible(guideTitle);
      final guideSvg = tester.widget<AppSvgIcon>(
        find
            .descendant(
              of: find.ancestor(of: guideTitle, matching: find.byType(Row)),
              matching: find.byType(AppSvgIcon),
            )
            .first,
      );
      expect(guideSvg.assetPath, 'assets/icons/tabler/wheelchair.svg');
      expect(slowTabSvg.assetPath, isNot(guideSvg.assetPath));
    },
  );

  testWidgets('2.0x 글자 확대 390dp 폭에서 기준 탭 줄바꿈·시간 토큰 묶음·도보 2줄 이하를 유지한다', (
    tester,
  ) async {
    await tester.runAsync(loadKoreanTestFont);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final now = DateTime.utc(2026, 8, 12);
    final spec = _specJourney(now);
    final firstRide = spec.legs[1] as JourneyRideLeg;
    final legsWithElevatorDoor = <JourneyLeg>[
      spec.legs[0],
      JourneyRideLeg(
        lineId: firstRide.lineId,
        tripId: firstRide.tripId,
        directionStationId: firstRide.directionStationId,
        fromStationId: firstRide.fromStationId,
        toStationId: firstRide.toStationId,
        plannedDepartureTime: firstRide.plannedDepartureTime,
        plannedArrivalTime: firstRide.plannedArrivalTime,
        realtimeDepartureTime: firstRide.realtimeDepartureTime,
        realtimeArrivalTime: firstRide.realtimeArrivalTime,
        servicePattern: firstRide.servicePattern,
        stops: firstRide.stops,
        alightingCarDoors: const <JourneyAlightingCarDoor>[
          JourneyAlightingCarDoor(
            carNumber: 3,
            doorNumber: 2,
            targetFacilityType: AlightingTargetFacilityType.transfer,
          ),
          JourneyAlightingCarDoor(
            carNumber: 4,
            doorNumber: 1,
            targetFacilityType: AlightingTargetFacilityType.wheelchairLift,
          ),
        ],
      ),
      ...spec.legs.skip(2),
    ];

    Journey withCats(
      String id,
      List<JourneyAlternativeCategory> cats, {
      required bool stairFree,
      required int durationSeconds,
      required int transferCount,
    }) {
      return Journey(
        journeyId: id,
        status: spec.status,
        planSource: spec.planSource,
        plannedDepartureTime: spec.plannedDepartureTime,
        plannedArrivalTime: spec.plannedArrivalTime,
        realtimeDepartureTime: spec.realtimeDepartureTime,
        realtimeArrivalTime: spec.realtimeArrivalTime,
        durationSeconds: durationSeconds,
        transferCount: transferCount,
        walkingDistanceMeters: spec.walkingDistanceMeters,
        timeSource: spec.timeSource,
        accessibility: JourneyAccessibility(
          result: JourneyAccessibilityResult.verified,
          stairFree: stairFree,
          reasonCodes: const [],
        ),
        legs: legsWithElevatorDoor,
        fare: spec.fare,
        alternativeCategories: cats,
      );
    }

    final repository = _Repository()
      ..customJourneys = [
        withCats(
          'j-fast',
          const [JourneyAlternativeCategory.fastest],
          stairFree: false,
          durationSeconds: 2100,
          transferCount: 1,
        ),
        withCats(
          'j-fewest',
          const [JourneyAlternativeCategory.fewestTransfers],
          stairFree: false,
          durationSeconds: 2400,
          transferCount: 0,
        ),
        withCats(
          'j-stairfree',
          const [JourneyAlternativeCategory.stairFree],
          stairFree: true,
          durationSeconds: 2520,
          transferCount: 1,
        ),
      ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: koreanTestFontFamily),
        home: JourneySearchScreen(
          repository: repository,
          attestor: const FixtureIntegrityAttestor(),
          draft: _completeDraft(),
          mobilityType: 'WHEELCHAIR',
          onShellBackToHome: () {},
          stationNameResolver: _specStationName,
          journeyNow: () => now,
        ),
      ),
    );
    await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // 2.0x에서도 기준 탭 4개가 모두 가로 스크롤 클리핑 없이 390dp 안에 노출된다.
    for (final key in const [
      Key('journey-criterion-fastest'),
      Key('journey-criterion-fewestTransfers'),
      Key('journey-criterion-stairFree'),
      Key('journey-last-train-tab'),
    ]) {
      final rect = tester.getRect(find.byKey(key));
      expect(rect.left, greaterThanOrEqualTo(0));
      expect(rect.right, lessThanOrEqualTo(390));
    }

    // 요약 시간 "오전 9:00 - 오전 9:35"가 "오전"만 줄 끝에 남지 않도록 묶이고,
    // 운임 구분선("|")이 운임과 같은 줄에 붙는다.
    expect(find.text('오전\u00A09:00\u00A0-'), findsOneWidget);
    expect(find.text('오전\u00A09:35'), findsOneWidget);
    final summaryFinder = find.byKey(const Key('journey-summary'));
    final fareFinder = find.descendant(
      of: summaryFinder,
      matching: find.text('1,550원'),
    );
    final fareDividerFinder = find.descendant(
      of: summaryFinder,
      matching: find.byType(VerticalDivider),
    );
    expect(fareFinder, findsOneWidget);
    expect(fareDividerFinder, findsOneWidget);
    final fareRect = tester.getRect(fareFinder);
    final dividerRect = tester.getRect(fareDividerFinder);
    expect(dividerRect.top, greaterThanOrEqualTo(fareRect.top - 4));
    expect(dividerRect.bottom, lessThanOrEqualTo(fareRect.bottom + 4));

    // 기준 시각 줄은 "(출발 대기 3분)"이 괄호 중간에서 끊기지 않는다.
    final basisFinder = find.byKey(const Key('journey-basis-row'));
    await tester.ensureVisible(basisFinder);
    expect(find.text('오전\u00A09:00\u00A0기준'), findsOneWidget);
    expect(find.text('(출발\u00A0대기\u00A03\u2060분)'), findsOneWidget);

    // 가까운 문 안내는 "가까\n운" 낱글자 분리 없이 어절 단위로 줄바꿈된다.
    final liftFinder = find.text('휠체어\u00A0리프트');
    await tester.ensureVisible(liftFinder);
    expect(find.text('가까운\u00A0문:\u00A04-1'), findsOneWidget);

    // 정차역 안내("1개 역 이동 · 8분")는 첫 줄 끝에 "·"가 고립되더라도 단독 줄로 떨어지지 않고
    // "·\u00A08분"처럼 가운뎃점으로 줄을 시작하지 않는다.
    final stopsFinder = find.byKey(const Key('selected-journey-leg-3'));
    await tester.ensureVisible(stopsFinder);
    expect(
      find.text('1개 역 이동 · 8분').evaluate().isNotEmpty ||
          (find.text('1개 역 이동\u00A0·').evaluate().isNotEmpty &&
              find.text('8\u2060분').evaluate().isNotEmpty),
      isTrue,
    );
    expect(find.textContaining('·\u00A08'), findsNothing);

    // 타임라인 첫 도보 안내("승강장까지 도보 2분") 및 도착 도보("출구까지 도보 1분")는
    // 각 토큰이 낱글자로 분리되지 않고 같은 왼쪽 축에 맞춰진다.
    for (final (prefix, walkToken) in const [
      ('승강장까지', '도보\u00A02\u2060분'),
      ('출구까지', '도보\u00A01\u2060분'),
    ]) {
      final prefixFinder = find.text(prefix);
      await tester.ensureVisible(prefixFinder);
      final prefixParagraph = tester.renderObject<RenderParagraph>(
        prefixFinder,
      );
      final prefixLines = prefixParagraph
          .getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: prefix.length),
          )
          .map((box) => box.top.round())
          .toSet()
          .length;
      expect(prefixLines, 1, reason: '$prefix 한 줄 유지');
      final walkFinder = find.text(walkToken);
      expect(walkFinder, findsOneWidget);
      expect(
        (tester.getRect(walkFinder).left - tester.getRect(prefixFinder).left)
            .abs(),
        lessThanOrEqualTo(0.5),
      );
    }
    final transferWalkFinder = find.text('도보 3분');
    final transferWaitFinder = find.text('환승 대기 8분');
    await tester.ensureVisible(transferWalkFinder);
    expect(
      (tester.getRect(transferWaitFinder).left -
              tester.getRect(transferWalkFinder).left)
          .abs(),
      lessThanOrEqualTo(0.5),
    );
  });
}

/// 경로 하나만 돌려주는 서버 응답으로 새 화면을 열고 찾는다.
Future<void> _searchSingleJourney(WidgetTester tester, String journeyId) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await _pumpScreen(
    tester,
    repository: _Repository()..journeyIds = <String>[journeyId],
  );
  await tester.tap(find.widgetWithText(FilledButton, '경로 찾기'));
  await tester.pumpAndSettle();
}

Future<String> _specStationName(String stationId) async => switch (stationId) {
  'st-gangnam' => '강남',
  'st-yeoksam' => '역삼',
  'st-seolleung' => '선릉',
  'st-samseong' => '삼성',
  'st-sports' => '종합운동장',
  'st-gyodae' => '교대',
  'st-yangjae' => '양재',
  'st-ogeum' => '오금',
  'st-sinnonhyeon' => '신논현',
  'st-express-mid' => '고속터미널',
  'st-dongjak' => '동작',
  'st-bohun' => '중앙보훈병원',
  _ => '$stationId 이름',
};

class _RecordingCrashlytics implements CrashlyticsGateway {
  final errors = <Object>[];
  final fatalFlags = <bool>[];
  final payloadLines = <String>[];

  String get payload => payloadLines.join('\n');

  @override
  bool get isCollectionEnabled => false;

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    bool fatal = false,
    String? reason,
  }) async {
    errors.add(error);
    fatalFlags.add(fatal);
    payloadLines.addAll(<String>[
      error.toString(),
      stackTrace.toString(),
      reason ?? '',
    ]);
  }

  @override
  Future<void> recordFlutterFatalError(FlutterErrorDetails details) async {}

  @override
  Future<void> setCollectionEnabled(bool enabled) async {}

  @override
  Future<void> setCustomKey(String key, String value) async {}
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  required _Repository repository,
  RouteDraft? draft,
  String mobilityType = 'STANDARD',
  VoidCallback? onSwapOriginDestination,
  VoidCallback? onClearWaypoint,
  JourneyShareInvoker? shareInvoker,
  GetOffAlarmController? getOffAlarmController,
  Future<String> Function(String stationId)? stationNameResolver,
  DateTime Function()? getOffAlarmNow,
  DateTime Function()? journeyNow,
  bool hasUnlimitedTransitPass = false,
  TransferGuideRepository? transferGuideRepository,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: JourneySearchScreen(
        repository: repository,
        attestor: const FixtureIntegrityAttestor(),
        draft: draft ?? _completeDraft(),
        mobilityType: mobilityType,
        onShellBackToHome: () {},
        onSwapOriginDestination: onSwapOriginDestination,
        onClearWaypoint: onClearWaypoint,
        shareInvoker: shareInvoker,
        getOffAlarmController: getOffAlarmController,
        stationNameResolver: stationNameResolver,
        getOffAlarmNow: getOffAlarmNow,
        journeyNow: journeyNow ?? () => DateTime.utc(2026, 8, 12),
        hasUnlimitedTransitPass: hasUnlimitedTransitPass,
        transferGuideRepository: transferGuideRepository,
      ),
    ),
  );
}

RouteDraft _completeDraft({RouteDraftStation? waypoint}) => RouteDraft(
  origin: _station('station-origin', '용산'),
  destination: _station('station-destination', '춘천'),
  waypoint: waypoint,
  lastModifiedAt: DateTime.utc(2026, 8, 12),
);

RouteDraftStation _station(String id, String name) =>
    RouteDraftStation(id: id, nameKo: name);

class _TransferGuideRepository implements TransferGuideRepository {
  _TransferGuideRepository(this.stepsByKey);

  final Map<TransferGuideKey, List<String>> stepsByKey;
  final requested = <TransferGuideKey>[];
  Object? failure;

  @override
  Future<List<String>> loadSteps(TransferGuideKey key) async {
    requested.add(key);
    if (failure case final error?) throw error;
    return stepsByKey[key] ?? const [];
  }

  @override
  Future<List<TransferGuideSource>> loadSources() async => const [];
}

class _Repository implements JourneyRepository {
  int sessionRequests = 0;
  int failuresRemaining = 0;
  JourneyRejectedFailure? rejectionToThrow;
  JourneyStairFreeAlternative stairFreeAlternative =
      const JourneyStairFreeAlternative(
        status: JourneyStairFreeAlternativeStatus.included,
        facilityStatus: JourneyStairFreeFacilityStatus.applied,
      );
  Completer<JourneySessionResponse>? sessionCompleter;
  DateTime? responseNow;
  List<String> journeyIds = <String>['journey-2', 'journey-1'];
  List<Journey>? customJourneys;
  String specLastStop = 'st-yangjae';
  final List<JourneySearchRequest> requests = <JourneySearchRequest>[];
  final List<JourneyProfileRequest> profileRequests = <JourneyProfileRequest>[];

  @override
  Future<JourneySessionResponse> issueSession(
    JourneySessionRequest request,
  ) async {
    sessionRequests++;
    return sessionCompleter?.future ??
        buildFixtureJourneySessionResponse(issuedAt: responseNow);
  }

  @override
  Future<JourneySearchSuccess> searchJourneys(
    JourneySearchRequest request, {
    required String sessionToken,
  }) async {
    requests.add(request);
    if (rejectionToThrow != null) {
      final rejection = rejectionToThrow!;
      rejectionToThrow = null;
      throw rejection;
    }
    if (failuresRemaining > 0) {
      failuresRemaining--;
      throw const JourneyTransportFailure(
        JourneyOperation.searchJourneys,
        'private transport detail',
      );
    }
    if (customJourneys case final journeys?) {
      final effectiveNow = responseNow ?? DateTime.utc(2026, 8, 12);
      return buildFixtureJourneySearchSuccess(
        request,
        journeys: journeys,
        now: effectiveNow,
        stairFreeAlternative: stairFreeAlternative,
      );
    }
    return _success(
      request,
      journeyIds,
      now: responseNow,
      specLastStop: specLastStop,
      stairFreeAlternative: stairFreeAlternative,
    );
  }

  @override
  Future<JourneyProfileSuccess> profileJourneys(
    JourneyProfileRequest request, {
    required String sessionToken,
  }) async {
    profileRequests.add(request);
    if (rejectionToThrow != null) {
      final rejection = rejectionToThrow!;
      rejectionToThrow = null;
      throw rejection;
    }
    if (failuresRemaining > 0) {
      failuresRemaining--;
      throw const JourneyTransportFailure(
        JourneyOperation.searchJourneys,
        'private transport detail',
      );
    }
    final responseTime = responseNow ?? DateTime.utc(2026, 8, 12);
    return buildFixtureJourneyProfileSuccess(
      request,
      journeys: journeyIds
          .map((id) => _journey(id, responseTime, specLastStop: specLastStop))
          .toList(growable: false),
      now: responseTime,
      queryId: 'profile-query-1',
      objectiveTags: const ['PROFILE_TEST'],
      candidateArrivalOffset: const Duration(minutes: 5),
    );
  }

  @override
  Future<StationTimetableSearchSuccess> searchStationTimetables(
    StationTimetableSearchRequest request, {
    required String sessionToken,
  }) async => throw const JourneyTransportFailure(
    JourneyOperation.searchStationTimetables,
    'unused in journey screen test',
  );
}

JourneyRejectedFailure _accessibilityConstraintRejection() =>
    JourneyRejectedFailure(
      JourneyOperation.searchJourneys,
      statusCode: 422,
      error: JourneyV3Error(
        contractVersion: JourneyErrorContractVersion.journeyErrorV1,
        requestId: '01K1Y000000000000000000000',
        code: JourneyErrorCode.accessibilityConstraintUnsatisfied,
        retryable: false,
        occurredAt: DateTime.utc(2026, 8, 12),
      ),
      disposition: JourneyErrorDispositions.lookup(
        JourneyOperation.searchJourneys,
        422,
        JourneyErrorCode.accessibilityConstraintUnsatisfied,
      ),
    );

JourneySearchSuccess _success(
  JourneySearchRequest request,
  List<String> journeyIds, {
  DateTime? now,
  String specLastStop = 'st-yangjae',
  JourneyStairFreeAlternative stairFreeAlternative =
      const JourneyStairFreeAlternative(
        status: JourneyStairFreeAlternativeStatus.included,
        facilityStatus: JourneyStairFreeFacilityStatus.applied,
      ),
}) {
  final responseNow = now ?? DateTime.utc(2026, 8, 12);
  return buildFixtureJourneySearchSuccess(
    request,
    journeys: journeyIds
        .map((id) => _journey(id, responseNow, specLastStop: specLastStop))
        .toList(growable: false),
    now: responseNow,
    stairFreeAlternative: stairFreeAlternative,
  );
}

Journey _journey(
  String id,
  DateTime now, {
  String specLastStop = 'st-yangjae',
}) {
  if (id == 'journey-spec') return _specJourney(now, lastStop: specLastStop);
  if (id == 'journey-spec-pill-line') {
    return _specJourney(
      now,
      lastStop: specLastStop,
      journeyId: id,
      firstRideLineId: 'gyeongui-jungang',
    );
  }
  if (id == 'journey-spec-express') return _specExpressJourney(now);
  final JourneyTransferLeg transferLeg;
  if (id == 'journey-oos-green') {
    transferLeg = const JourneyTransferLeg(
      fromStationId: 'station-transfer',
      toStationId: 'station-destination',
      durationSeconds: 15 * 60,
      transferType: 'OUT_OF_STATION',
    );
  } else if (id == 'journey-oos-amber') {
    transferLeg = const JourneyTransferLeg(
      fromStationId: 'station-transfer',
      toStationId: 'station-destination',
      durationSeconds: 25 * 60,
      transferType: 'OUT_OF_STATION',
    );
  } else if (id == 'journey-oos-red') {
    transferLeg = const JourneyTransferLeg(
      fromStationId: 'station-transfer',
      toStationId: 'station-destination',
      durationSeconds: 40 * 60,
      transferType: 'OUT_OF_STATION',
      farePenaltyApplies: true,
    );
  } else {
    transferLeg = const JourneyTransferLeg(
      fromStationId: 'station-transfer',
      toStationId: 'station-destination',
      durationSeconds: 60,
    );
  }

  if (id == 'journey-multileg') {
    return Journey(
      journeyId: id,
      status: JourneyStatus.found,
      planSource: JourneyPlanSource.serverTimetableRaptor,
      plannedDepartureTime: now,
      plannedArrivalTime: now.add(const Duration(minutes: 20)),
      realtimeDepartureTime: null,
      realtimeArrivalTime: null,
      durationSeconds: 1200,
      transferCount: 1,
      walkingDistanceMeters: 50,
      timeSource: JourneyTimeSource.timetable,
      accessibility: const JourneyAccessibility(
        result: JourneyAccessibilityResult.verified,
        stairFree: true,
        reasonCodes: <String>[],
      ),
      legs: <JourneyLeg>[
        const JourneyEntryLeg(
          fromStationId: 'station-origin',
          durationSeconds: 60,
        ),
        JourneyRideLeg(
          lineId: 'gyeonggang',
          tripId: 'trip-1',
          directionStationId: 'station-direction',
          fromStationId: 'station-origin',
          toStationId: 'station-transfer',
          plannedDepartureTime: now,
          plannedArrivalTime: now.add(const Duration(minutes: 10)),
          realtimeDepartureTime: null,
          realtimeArrivalTime: null,
          servicePattern: JourneyServicePattern.local,
          stops: <JourneyRideStop>[
            JourneyRideStop(
              stationId: 'station-origin',
              plannedArrivalTime: null,
              plannedDepartureTime: now,
              realtimeArrivalTime: null,
              realtimeDepartureTime: null,
            ),
            JourneyRideStop(
              stationId: 'station-transfer',
              plannedArrivalTime: now.add(const Duration(minutes: 10)),
              plannedDepartureTime: null,
              realtimeArrivalTime: null,
              realtimeDepartureTime: null,
            ),
          ],
        ),
        const JourneyTransferLeg(
          fromStationId: 'station-transfer',
          toStationId: 'station-destination',
          durationSeconds: 120,
        ),
        JourneyRideLeg(
          lineId: 'line-2',
          tripId: 'trip-2',
          directionStationId: 'station-direction',
          fromStationId: 'station-transfer',
          toStationId: 'station-destination',
          plannedDepartureTime: now.add(const Duration(minutes: 12)),
          plannedArrivalTime: now.add(const Duration(minutes: 18)),
          realtimeDepartureTime: null,
          realtimeArrivalTime: null,
          servicePattern: JourneyServicePattern.local,
          stops: <JourneyRideStop>[
            JourneyRideStop(
              stationId: 'station-transfer',
              plannedArrivalTime: null,
              plannedDepartureTime: now.add(const Duration(minutes: 12)),
              realtimeArrivalTime: null,
              realtimeDepartureTime: null,
            ),
            JourneyRideStop(
              stationId: 'station-destination',
              plannedArrivalTime: now.add(const Duration(minutes: 18)),
              plannedDepartureTime: null,
              realtimeArrivalTime: null,
              realtimeDepartureTime: null,
            ),
          ],
        ),
        const JourneyExitLeg(
          fromStationId: 'station-destination',
          durationSeconds: 60,
        ),
      ],
      fare: const JourneyFare(
        status: JourneyFareStatus.unavailable,
        sourceSnapshotIds: <String>[],
      ),
    );
  }

  return Journey(
    journeyId: id,
    status: JourneyStatus.found,
    planSource: JourneyPlanSource.serverTimetableRaptor,
    plannedDepartureTime: now,
    plannedArrivalTime: now.add(const Duration(minutes: 5)),
    realtimeDepartureTime: null,
    realtimeArrivalTime: null,
    durationSeconds: id == 'journey-least-transfer'
        ? 900
        : (id.startsWith('journey-oos-') ? 1800 : 300),
    transferCount: id == 'journey-1'
        ? 2
        : (id.startsWith('journey-oos-') ? 1 : 0),
    walkingDistanceMeters: 0,
    timeSource: JourneyTimeSource.timetable,
    accessibility: const JourneyAccessibility(
      result: JourneyAccessibilityResult.verified,
      stairFree: false,
      reasonCodes: <String>[],
    ),
    legs: <JourneyLeg>[
      const JourneyEntryLeg(
        fromStationId: 'station-origin',
        durationSeconds: 60,
      ),
      JourneyRideLeg(
        lineId: id == 'journey-1' ? 'line-2' : 'line-private',
        tripId: 'trip-private',
        directionStationId: id == 'journey-least-transfer'
            ? ''
            : 'station-direction',
        fromStationId: 'station-origin',
        toStationId: 'station-transfer',
        plannedDepartureTime: now,
        plannedArrivalTime: now.add(const Duration(minutes: 3)),
        realtimeDepartureTime: null,
        realtimeArrivalTime: null,
        servicePattern: JourneyServicePattern.local,
        stops: <JourneyRideStop>[
          JourneyRideStop(
            stationId: 'station-origin',
            plannedArrivalTime: null,
            plannedDepartureTime: now,
            realtimeArrivalTime: null,
            realtimeDepartureTime: null,
          ),
          JourneyRideStop(
            stationId: 'station-transfer',
            plannedArrivalTime: now.add(const Duration(minutes: 3)),
            plannedDepartureTime: null,
            realtimeArrivalTime: null,
            realtimeDepartureTime: null,
          ),
        ],
      ),
      transferLeg,
      const JourneyExitLeg(
        fromStationId: 'station-destination',
        durationSeconds: 60,
      ),
    ],
    fare: const JourneyFare(
      status: JourneyFareStatus.unavailable,
      sourceSnapshotIds: <String>[],
    ),
    // 기본 두 후보는 서버 대표 묶음으로 최단시간(journey-2)과 최소환승(journey-1)
    // 탭에 하나씩 놓인다.
    alternativeCategories: switch (id) {
      'journey-2' => const [JourneyAlternativeCategory.fastest],
      'journey-1' => const [JourneyAlternativeCategory.fewestTransfers],
      _ => null,
    },
  );
}

JourneyRideStop _stopAt(
  String stationId, {
  DateTime? plannedArrival,
  DateTime? plannedDeparture,
  DateTime? realtimeArrival,
  DateTime? realtimeDeparture,
}) => JourneyRideStop(
  stationId: stationId,
  plannedArrivalTime: plannedArrival,
  plannedDepartureTime: plannedDeparture,
  realtimeArrivalTime: realtimeArrival,
  realtimeDepartureTime: realtimeDeparture,
);

/// 강남 → (2호선 교대 방면, 5개 역) → 교대 환승 → (3호선 오금 방면, 1개 역) → 양재
Journey _specJourney(
  DateTime now, {
  String lastStop = 'st-yangjae',
  String journeyId = 'journey-spec',
  String firstRideLineId = 'line-2',
}) {
  DateTime at(int minutes) => now.add(Duration(minutes: minutes));
  return Journey(
    journeyId: journeyId,
    status: JourneyStatus.found,
    planSource: JourneyPlanSource.serverTimetableRaptor,
    plannedDepartureTime: now,
    plannedArrivalTime: at(35),
    realtimeDepartureTime: null,
    realtimeArrivalTime: null,
    durationSeconds: 2100,
    transferCount: 1,
    walkingDistanceMeters: 320,
    timeSource: JourneyTimeSource.timetable,
    accessibility: const JourneyAccessibility(
      result: JourneyAccessibilityResult.verified,
      stairFree: false,
      reasonCodes: <String>[],
    ),
    legs: <JourneyLeg>[
      const JourneyEntryLeg(fromStationId: 'st-gangnam', durationSeconds: 120),
      JourneyRideLeg(
        lineId: firstRideLineId,
        tripId: 'trip-2',
        directionStationId: 'st-gyodae',
        fromStationId: 'st-gangnam',
        toStationId: 'st-gyodae',
        plannedDepartureTime: at(3),
        plannedArrivalTime: at(15),
        realtimeDepartureTime: null,
        realtimeArrivalTime: null,
        servicePattern: JourneyServicePattern.local,
        stops: <JourneyRideStop>[
          _stopAt('st-gangnam', plannedDeparture: at(3)),
          _stopAt('st-yeoksam', plannedArrival: at(5), plannedDeparture: at(5)),
          _stopAt(
            'st-seolleung',
            plannedArrival: at(7),
            plannedDeparture: at(7),
          ),
          _stopAt(
            'st-samseong',
            plannedArrival: at(9),
            plannedDeparture: at(9),
          ),
          _stopAt(
            'st-sports',
            plannedArrival: at(12),
            plannedDeparture: at(12),
          ),
          _stopAt('st-gyodae', plannedArrival: at(15)),
        ],
        alightingCarDoors: const <JourneyAlightingCarDoor>[
          JourneyAlightingCarDoor(
            carNumber: 3,
            doorNumber: 2,
            targetFacilityType: AlightingTargetFacilityType.transfer,
          ),
        ],
      ),
      const JourneyTransferLeg(
        fromStationId: 'st-gyodae',
        toStationId: 'st-gyodae',
        durationSeconds: 180,
      ),
      JourneyRideLeg(
        lineId: 'line-3',
        tripId: 'trip-3',
        directionStationId: 'st-ogeum',
        fromStationId: 'st-gyodae',
        toStationId: lastStop,
        plannedDepartureTime: at(26),
        plannedArrivalTime: at(34),
        realtimeDepartureTime: null,
        realtimeArrivalTime: null,
        servicePattern: JourneyServicePattern.local,
        stops: <JourneyRideStop>[
          _stopAt('st-gyodae', plannedDeparture: at(26)),
          _stopAt(lastStop, plannedArrival: at(34)),
        ],
      ),
      JourneyExitLeg(fromStationId: lastStop, durationSeconds: 60),
    ],
    fare: const JourneyFare(
      status: JourneyFareStatus.available,
      adultCardWon: 1550,
      adultCashWon: 1650,
      sourceSnapshotIds: <String>['fare-snapshot-1'],
    ),
  );
}

/// 신논현 → (9호선 급행 중앙보훈병원 방면, 2개 역) → 동작, 실시간·계단 없음·운임 없음
Journey _specExpressJourney(DateTime now) {
  DateTime at(int minutes) => now.add(Duration(minutes: minutes));
  return Journey(
    journeyId: 'journey-spec-express',
    status: JourneyStatus.found,
    planSource: JourneyPlanSource.serverTimetableRaptor,
    plannedDepartureTime: now,
    plannedArrivalTime: at(40),
    realtimeDepartureTime: at(1),
    realtimeArrivalTime: at(41),
    durationSeconds: 2400,
    transferCount: 0,
    walkingDistanceMeters: 150,
    timeSource: JourneyTimeSource.realtime,
    accessibility: const JourneyAccessibility(
      result: JourneyAccessibilityResult.verified,
      stairFree: true,
      reasonCodes: <String>[],
    ),
    legs: <JourneyLeg>[
      const JourneyEntryLeg(
        fromStationId: 'st-sinnonhyeon',
        durationSeconds: 180,
      ),
      JourneyRideLeg(
        lineId: 'line-9',
        tripId: 'trip-9',
        directionStationId: 'st-bohun',
        fromStationId: 'st-sinnonhyeon',
        toStationId: 'st-dongjak',
        plannedDepartureTime: at(3),
        plannedArrivalTime: at(13),
        realtimeDepartureTime: at(4),
        realtimeArrivalTime: at(14),
        servicePattern: JourneyServicePattern.express,
        stops: <JourneyRideStop>[
          _stopAt(
            'st-sinnonhyeon',
            plannedDeparture: at(3),
            realtimeDeparture: at(4),
          ),
          _stopAt(
            'st-express-mid',
            plannedArrival: at(7),
            realtimeArrival: at(8),
          ),
          _stopAt(
            'st-dongjak',
            plannedArrival: at(13),
            realtimeArrival: at(14),
          ),
        ],
        boardingPlatformGaps: const <JourneyPlatformGap>[
          JourneyPlatformGap(
            platformPosition: '급행 승강장 3-2',
            carNumber: 3,
            doorNumber: 2,
            gapGrade: PlatformGapGrade.narrow,
            heightDiffGrade: PlatformHeightDiffGrade.low,
            curved: false,
          ),
          JourneyPlatformGap(
            platformPosition: '급행 승강장 6-4',
            carNumber: 6,
            doorNumber: 4,
            gapGrade: PlatformGapGrade.wide,
            heightDiffGrade: PlatformHeightDiffGrade.normal,
            curved: true,
          ),
        ],
        alightingPlatformGaps: const <JourneyPlatformGap>[
          JourneyPlatformGap(
            platformPosition: '동작 하차 1-1',
            carNumber: 1,
            doorNumber: 1,
            gapGrade: PlatformGapGrade.wide,
            heightDiffGrade: PlatformHeightDiffGrade.high,
            curved: false,
          ),
        ],
      ),
      const JourneyExitLeg(fromStationId: 'st-dongjak', durationSeconds: 120),
    ],
    fare: const JourneyFare(
      status: JourneyFareStatus.unavailable,
      sourceSnapshotIds: <String>[],
    ),
  );
}

class _AlarmHarness {
  _AlarmHarness() {
    controller = GetOffAlarmController(
      notifier: notifier,
      permissionGate: const _AlarmExactGate(),
      notificationPermissionProvider: const _AlarmPermission(),
      repository: repository,
      now: () => DateTime.utc(2026, 8, 11, 23, 55),
    );
  }

  final notifier = _AlarmNotifier();
  final repository = _AlarmRepository();
  late final GetOffAlarmController controller;

  void dispose() => controller.dispose();
}

class _AlarmNotifier implements GetOffAlarmNotifier {
  Object? cancelErrorOnce;
  Completer<void>? cancelBarrier;
  int cancelAllCount = 0;

  @override
  Future<void> cancelAll() async {
    cancelAllCount++;
    final error = cancelErrorOnce;
    cancelErrorOnce = null;
    if (error != null) throw error;
    await cancelBarrier?.future;
  }

  @override
  Future<int> pendingAlarmCount() async => 0;

  @override
  Future<ScheduleDeliveryResult> scheduleAlarms(
    List<ScheduledGetOffAlarm> alarms, {
    required GetOffAlarmScheduleMode mode,
  }) async =>
      ScheduleDeliveryResult(scheduledCount: alarms.length, failedCount: 0);
}

class _AlarmRepository implements GetOffAlarmStateRepository {
  GetOffAlarmSubscription? active;
  final saved = Completer<void>();

  @override
  Future<void> clearActive() async => active = null;

  @override
  Future<GetOffAlarmSubscription?> loadActive() async => active;

  @override
  Future<void> saveActive(GetOffAlarmSubscription subscription) async {
    active = subscription;
    if (!saved.isCompleted) saved.complete();
  }
}

class _AlarmExactGate implements ExactAlarmPermissionGate {
  const _AlarmExactGate();

  @override
  Future<bool> isExactAlarmPermitted() async => true;

  @override
  Future<bool> requestExactAlarmPermission() async => true;
}

class _AlarmPermission implements NotificationPermissionProvider {
  const _AlarmPermission();

  @override
  Future<NotificationPermissionStatus> notificationPermissionStatus() async =>
      NotificationPermissionStatus.granted;

  @override
  Future<NotificationPermissionStatus> requestNotificationPermission() async =>
      NotificationPermissionStatus.granted;
}

StationDetail _stationDetail(String id, String nameKo) => StationDetail(
  id: id,
  nameKo: nameKo,
  nameEn: nameKo,
  region: '수도권',
  dataQualityLevel: 'VERIFIED',
  lastVerifiedAt: '2026-08-12T00:00:00Z',
  lines: const [],
);

class _StationRepository implements StationSearchRepository {
  _StationRepository(this.detail);

  final StationDetail detail;

  @override
  Future<StationDetail> getStationDetail(String stationId) async => detail;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

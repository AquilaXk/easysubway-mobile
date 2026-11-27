import 'package:clock/clock.dart';
import 'package:easysubway_mobile/accessible_design.dart';
import 'package:easysubway_mobile/features/network_map/presentation/nearby_timetable_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime _kst(
  int year,
  int month,
  int day, [
  int hour = 0,
  int minute = 0,
  int second = 0,
]) => DateTime.utc(
  year,
  month,
  day,
  hour,
  minute,
  second,
).subtract(const Duration(hours: 9));

void main() {
  Widget subject({
    NearbyTimetablePanelData? data,
    bool loading = false,
    String? leftName = '건대입구',
    String? rightName = '한양대',
  }) {
    return MaterialApp(
      home: Scaffold(
        body: NearbyTimetablePanel(
          data: data,
          loading: loading,
          leftName: leftName,
          rightName: rightName,
          now: _kst(2026, 8, 12, 10),
          expressBadgeBuilder: () =>
              const SizedBox(key: Key('testExpressBadge')),
        ),
      ),
    );
  }

  testWidgets('현재 이후 첫 두 방면·각 두 출발과 급행 Semantics를 표시한다', (tester) async {
    await tester.pumpWidget(
      subject(
        data: const NearbyTimetablePanelData(
          directions: [
            NearbyTimetableDirectionData(
              name: '성수',
              departures: [
                NearbyTimetableDepartureData(
                  directionName: '성수',
                  seconds: 35940,
                  timeLabel: '09:59',
                  semanticLabel: '성수, 09시 59분 출발',
                  isExpress: false,
                ),
                NearbyTimetableDepartureData(
                  directionName: '성수',
                  seconds: 36060,
                  timeLabel: '10:01',
                  semanticLabel: '성수, 10시 01분 출발',
                  isExpress: false,
                ),
                NearbyTimetableDepartureData(
                  directionName: '성수',
                  seconds: 36120,
                  timeLabel: '10:02',
                  semanticLabel: '성수, 급행, 10시 02분 출발',
                  isExpress: true,
                ),
                NearbyTimetableDepartureData(
                  directionName: '성수',
                  seconds: 36180,
                  timeLabel: '10:03',
                  semanticLabel: '성수, 10시 03분 출발',
                  isExpress: false,
                ),
              ],
            ),
            NearbyTimetableDirectionData(
              name: ' ',
              departures: [
                NearbyTimetableDepartureData(
                  directionName: '왕십리',
                  seconds: 36240,
                  timeLabel: '10:04',
                  semanticLabel: '왕십리, 10시 04분 출발',
                  isExpress: false,
                ),
                NearbyTimetableDepartureData(
                  directionName: '왕십리',
                  seconds: 86460,
                  timeLabel: '00:01',
                  semanticLabel: '왕십리, 00시 01분 출발',
                  isExpress: false,
                ),
              ],
            ),
            NearbyTimetableDirectionData(
              name: '노출 금지',
              departures: [
                NearbyTimetableDepartureData(
                  directionName: '노출 금지',
                  seconds: 36300,
                  timeLabel: '10:05',
                  semanticLabel: '노출 금지, 10시 05분 출발',
                  isExpress: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );

    expect(find.text('성수 방면'), findsOneWidget);
    expect(find.text('왕십리 방면'), findsOneWidget);
    expect(find.text('10:01'), findsOneWidget);
    expect(find.text('10:02'), findsOneWidget);
    expect(find.text('10:03'), findsNothing);
    expect(find.text('10:04'), findsOneWidget);
    expect(find.text('00:01'), findsOneWidget);
    expect(find.text('다음 날 00:01'), findsNothing);
    expect(find.text('노출 금지 방면'), findsNothing);
    expect(find.byKey(const Key('testExpressBadge')), findsOneWidget);
    expect(
      find.bySemanticsLabel('성수 방면, 성수, 10시 01분 출발, 성수, 급행, 10시 02분 출발'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('왕십리 방면, 왕십리, 10시 04분 출발, 왕십리, 00시 01분 출발'),
      findsOneWidget,
    );
  });

  testWidgets('시간표를 받는 중이면 정보 없음 대신 대시를 그리고 불러오는 중으로 읽는다', (tester) async {
    await tester.pumpWidget(subject(loading: true));

    expect(find.text('시간표 정보 없음'), findsNothing);
    expect(find.text('-'), findsNWidgets(2));
    expect(find.bySemanticsLabel('건대입구 방면, 불러오는 중'), findsOneWidget);
    expect(find.bySemanticsLabel('한양대 방면, 불러오는 중'), findsOneWidget);
  });

  testWidgets('시간표를 받는 중이고 방면 슬롯이 없으면 카드 없이 대시만 그린다', (tester) async {
    await tester.pumpWidget(
      subject(loading: true, leftName: null, rightName: null),
    );

    expect(find.text('시간표 정보 없음'), findsNothing);
    expect(find.text('-'), findsOneWidget);
    expect(find.bySemanticsLabel('불러오는 중'), findsOneWidget);
  });

  testWidgets('시간표가 없으면 인접역 방면 카드에 시간표 정보 없음을 쓴다', (tester) async {
    await tester.pumpWidget(subject());

    expect(
      find.byKey(const Key('networkMapNearbyTimetableSkeleton')),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('건대입구 방면, 시간표 정보 없음'), findsOneWidget);
    expect(find.bySemanticsLabel('한양대 방면, 시간표 정보 없음'), findsOneWidget);
  });

  testWidgets('01:28 심야 시간대에 남은 심야 열차(01:30)만 표시하고 첫차(05:48)를 섞지 않는다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTimetablePanel(
            data: const NearbyTimetablePanelData(
              directions: [
                NearbyTimetableDirectionData(
                  name: '오이도',
                  departures: [
                    NearbyTimetableDepartureData(
                      directionName: '오이도',
                      seconds: 20880, // 05:48
                      timeLabel: '05:48',
                      semanticLabel: '오이도, 05시 48분 출발',
                      isExpress: false,
                    ),
                    NearbyTimetableDepartureData(
                      directionName: '오이도',
                      seconds: 91800, // 01:30 (86400 + 5400)
                      timeLabel: '01:30',
                      semanticLabel: '오이도, 01시 30분 출발',
                      isExpress: false,
                    ),
                  ],
                ),
              ],
            ),
            leftName: '반월',
            rightName: '한대앞',
            now: _kst(2026, 9, 27, 1, 28),
            expressBadgeBuilder: () => const SizedBox(),
          ),
        ),
      ),
    );

    // 01:30 열차만 노출되어야 하고, 05:48은 섞여 나오지 않아야 함
    expect(find.text('01:30'), findsOneWidget);
    expect(find.text('05:48'), findsNothing);
    expect(find.text('첫차 05:48'), findsNothing);
  });

  testWidgets('01:35 당일 심야 운행 종료 시 새벽 4시 전에는 첫차를 띄우지 않고 "운행종료"를 표시한다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTimetablePanel(
            data: const NearbyTimetablePanelData(
              directions: [
                NearbyTimetableDirectionData(
                  name: '오이도',
                  departures: [
                    NearbyTimetableDepartureData(
                      directionName: '오이도',
                      seconds: 20880, // 05:48
                      timeLabel: '05:48',
                      semanticLabel: '오이도, 05시 48분 출발',
                      isExpress: false,
                    ),
                    NearbyTimetableDepartureData(
                      directionName: '오이도',
                      seconds: 91800, // 01:30 (이미 지나감)
                      timeLabel: '01:30',
                      semanticLabel: '오이도, 01시 30분 출발',
                      isExpress: false,
                    ),
                  ],
                ),
              ],
            ),
            leftName: '반월',
            rightName: '한대앞',
            now: _kst(2026, 9, 27, 1, 35),
            expressBadgeBuilder: () => const SizedBox(),
          ),
        ),
      ),
    );

    // 운행 종료 후이므로 첫차(05:48)를 띄우지 않고 "운행종료"가 표시되어야 함
    expect(find.text('운행종료'), findsOneWidget);
    expect(find.text('첫차 05:48'), findsNothing);
    expect(find.text('05:48'), findsNothing);
    expect(find.text('01:30'), findsNothing);
    expect(find.bySemanticsLabel('오이도 방면, 운행종료'), findsOneWidget);
    expect(find.bySemanticsLabel('한대앞 방면, 시간표 정보 없음'), findsOneWidget);
  });

  testWidgets('04:30 첫차 운행 개시 전 시간대에는 첫차(05:48)를 "첫차 05:48"로 명확히 표시한다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTimetablePanel(
            data: const NearbyTimetablePanelData(
              directions: [
                NearbyTimetableDirectionData(
                  name: '오이도',
                  departures: [
                    NearbyTimetableDepartureData(
                      directionName: '오이도',
                      seconds: 20880, // 05:48
                      timeLabel: '05:48',
                      semanticLabel: '오이도, 05시 48분 출발',
                      isExpress: false,
                    ),
                    NearbyTimetableDepartureData(
                      directionName: '오이도',
                      seconds: 21600, // 06:00
                      timeLabel: '06:00',
                      semanticLabel: '오이도, 06시 00분 출발',
                      isExpress: false,
                    ),
                  ],
                ),
              ],
            ),
            leftName: '반월',
            rightName: '한대앞',
            now: _kst(2026, 9, 27, 4, 30),
            expressBadgeBuilder: () => const SizedBox(),
          ),
        ),
      ),
    );

    expect(find.text('첫차 05:48'), findsOneWidget);
    expect(find.text('06:00'), findsOneWidget);
    expect(find.text('운행종료'), findsNothing);
  });

  testWidgets('23:50 당일 모든 열차 종료 시 익일 첫차를 띄우지 않고 "운행종료"를 표시한다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTimetablePanel(
            data: const NearbyTimetablePanelData(
              directions: [
                NearbyTimetableDirectionData(
                  name: '오이도',
                  departures: [
                    NearbyTimetableDepartureData(
                      directionName: '오이도',
                      seconds: 20880, // 05:48
                      timeLabel: '05:48',
                      semanticLabel: '오이도, 05시 48분 출발',
                      isExpress: false,
                    ),
                    NearbyTimetableDepartureData(
                      directionName: '오이도',
                      seconds: 84600, // 23:30 (이미 지나감)
                      timeLabel: '23:30',
                      semanticLabel: '오이도, 23시 30분 출발',
                      isExpress: false,
                    ),
                  ],
                ),
              ],
            ),
            leftName: '반월',
            rightName: '한대앞',
            now: _kst(2026, 9, 27, 23, 50),
            expressBadgeBuilder: () => const SizedBox(),
          ),
        ),
      ),
    );

    expect(find.text('운행종료'), findsOneWidget);
    expect(find.text('첫차 05:48'), findsNothing);
    expect(find.text('05:48'), findsNothing);
    expect(find.bySemanticsLabel('오이도 방면, 운행종료'), findsOneWidget);
    expect(find.bySemanticsLabel('한대앞 방면, 시간표 정보 없음'), findsOneWidget);
  });

  testWidgets('시간표 모드에서 Ticker가 돌아 1분이 지나면 이전 열차가 사라지고 다음 열차가 롤오버된다', (
    tester,
  ) async {
    // 10:00:50 시작. 10:01 열차와 10:03 열차가 표시됨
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
                      seconds: 36060, // 10:01:00
                      timeLabel: '10:01',
                      semanticLabel: '성수, 10시 01분 출발',
                      isExpress: false,
                    ),
                    NearbyTimetableDepartureData(
                      directionName: '성수',
                      seconds: 36180, // 10:03:00
                      timeLabel: '10:03',
                      semanticLabel: '성수, 10시 03분 출발',
                      isExpress: false,
                    ),
                    NearbyTimetableDepartureData(
                      directionName: '성수',
                      seconds: 36300, // 10:05:00
                      timeLabel: '10:05',
                      semanticLabel: '성수, 10시 05분 출발',
                      isExpress: false,
                    ),
                  ],
                ),
              ],
            ),
            leftName: '건대입구',
            rightName: '한양대',
            now: _kst(2026, 8, 12, 10, 0, 50),
            enableTicker: true,
            tickerInterval: const Duration(seconds: 5),
            expressBadgeBuilder: () => const SizedBox(),
          ),
        ),
      ),
    );

    // 최초: 10:01(10초 남음 -> 곧 도착), 10:03(2분) 노출
    expect(find.text('10:01'), findsOneWidget);
    expect(find.text('곧 도착'), findsOneWidget);
    expect(find.text('10:03'), findsOneWidget);
    expect(find.text('2분'), findsOneWidget);
    expect(find.text('10:05'), findsNothing);

    // 15초 경과 (10:01:05) -> Ticker 3회 틱 실행
    await tester.pump(const Duration(seconds: 15));

    // 롤오버: 10:01 열차는 지나가서 사라지고, 다음 열차 10:03과 10:05가 노출되며 카운트다운 갱신
    expect(find.text('10:01'), findsNothing);
    expect(find.text('10:03'), findsOneWidget);
    expect(find.text('2분'), findsOneWidget);
    expect(find.text('10:05'), findsOneWidget);
    expect(find.text('4분'), findsOneWidget);

    // 위젯 unmount 시 타이머 정상 해제
    await tester.pumpWidget(const SizedBox());
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('행선지 선두 배치, 남은 시간 빨강 강조, 중앙점 및 정적 시각 금지', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTimetablePanel(
            data: const NearbyTimetablePanelData(
              directions: [
                NearbyTimetableDirectionData(
                  name: '오이도 방면',
                  departures: [
                    NearbyTimetableDepartureData(
                      directionName: '오이도 방면',
                      destination: '오이도',
                      seconds: 36030, // 30초 남음 -> 곧 도착
                      timeLabel: '10:00',
                      semanticLabel: '오이도, 10시 00분 출발',
                      isExpress: false,
                    ),
                    NearbyTimetableDepartureData(
                      directionName: '오이도 방면',
                      destination: '오이도',
                      seconds: 36080, // 80초 남음 -> 1분
                      timeLabel: '10:01',
                      semanticLabel: '오이도, 10시 01분 출발',
                      isExpress: false,
                    ),
                  ],
                ),
              ],
            ),
            leftName: '반월',
            rightName: '한대앞',
            now: _kst(2026, 8, 12, 10, 0, 0),
            expressBadgeBuilder: () => const SizedBox(),
          ),
        ),
      ),
    );

    // 행선지 '오이도'가 선두에 배치됨
    expect(find.text('오이도'), findsNWidgets(2));

    // 남은 시간은 상용 지하철 서비스처럼 모두 빨강 강조다.
    expect(find.text('곧 도착'), findsOneWidget);
    expect(find.text('1분'), findsOneWidget);
    for (final eta in ['곧 도착', '1분']) {
      final text = tester.widget<Text>(find.text(eta));
      expect(text.style?.color, EasySubwayAccessibleColors.statusDestructive);
      expect(text.style?.fontWeight, EasySubwayFontWeight.emphasis);
    }

    // 중앙점(·, .)이나 불필요한 정적 시각(10:00, 10:01) 절대 노출 금지
    expect(find.textContaining('·'), findsNothing);
    expect(find.text('10:00'), findsNothing);
    expect(find.text('10:01'), findsNothing);
  });

  testWidgets(
    'NearbyTimetablePanel은 앱 라이프사이클 paused/resumed 및 didUpdateWidget을 정상 처리한다',
    (tester) async {
      const data = NearbyTimetablePanelData(
        directions: [
          NearbyTimetableDirectionData(
            name: '오이도',
            departures: [
              NearbyTimetableDepartureData(
                directionName: '오이도',
                destination: '오이도',
                seconds: 36080,
                timeLabel: '10:01',
                semanticLabel: '오이도 10:01',
                isExpress: false,
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyTimetablePanel(
              data: data,
              leftName: '반월',
              rightName: '한대앞',
              now: _kst(2026, 8, 12, 10, 0, 0),
              enableTicker: true,
              tickerInterval: const Duration(milliseconds: 50),
              expressBadgeBuilder: () => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 라이프사이클 이벤트 트리거
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      // didUpdateWidget 트리거: enableTicker 토글로 _stopTicker & _startTicker 실행
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyTimetablePanel(
              data: data,
              leftName: '반월',
              rightName: '한대앞',
              now: _kst(2026, 8, 12, 10, 0, 10),
              enableTicker: false,
              tickerInterval: const Duration(milliseconds: 50),
              expressBadgeBuilder: () => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyTimetablePanel(
              data: data,
              leftName: '반월',
              rightName: '한대앞',
              now: _kst(2026, 8, 12, 10, 0, 10),
              enableTicker: true,
              tickerInterval: const Duration(milliseconds: 50),
              expressBadgeBuilder: () => const SizedBox(),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 60));
    },
  );

  testWidgets(
    'UTC 시각(일요일 15:15 = 월요일 00:15 KST)을 전달받으면 서울 벽시계 기준으로 심야 열차 카운트다운을 계산한다',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyTimetablePanel(
              data: const NearbyTimetablePanelData(
                directions: [
                  NearbyTimetableDirectionData(
                    name: '오이도',
                    departures: [
                      NearbyTimetableDepartureData(
                        directionName: '오이도',
                        destination: '오이도',
                        seconds: 87600,
                        timeLabel: '00:20',
                        semanticLabel: '오이도, 00시 20분 출발',
                        isExpress: false,
                      ),
                    ],
                  ),
                ],
              ),
              leftName: '반월',
              rightName: '한대앞',
              now: DateTime.utc(2026, 7, 5, 15, 15),
              expressBadgeBuilder: () => const SizedBox(),
            ),
          ),
        ),
      );

      expect(find.text('5분'), findsOneWidget);
      expect(find.text('운행종료'), findsNothing);
    },
  );

  testWidgets('심야 03시 경계 전에는 심야 출발을 보여주고 03시30분에는 운행종료를 표시한다', (tester) async {
    const data = NearbyTimetablePanelData(
      directions: [
        NearbyTimetableDirectionData(
          name: '당고개방면',
          departures: [
            NearbyTimetableDepartureData(
              directionName: '당고개',
              seconds: 97440,
              timeLabel: '03:04',
              semanticLabel: '새벽 3시 4분 당고개행',
              isExpress: false,
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTimetablePanel(
            data: data,
            leftName: '사당',
            rightName: '남태령',
            now: _kst(2026, 8, 12, 2, 59),
            expressBadgeBuilder: () => const SizedBox.shrink(),
          ),
        ),
      ),
    );
    expect(find.text('5분'), findsOneWidget);
    expect(find.text('운행종료'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NearbyTimetablePanel(
            data: data,
            leftName: '사당',
            rightName: '남태령',
            now: _kst(2026, 8, 12, 3, 30),
            expressBadgeBuilder: () => const SizedBox.shrink(),
          ),
        ),
      ),
    );
    expect(find.text('운행종료'), findsOneWidget);
    expect(find.text('5분'), findsNothing);
  });

  testWidgets('now가 null이면 package:clock의 clock.now()를 사용한다', (tester) async {
    const data = NearbyTimetablePanelData(
      directions: [
        NearbyTimetableDirectionData(
          name: '성수방면',
          departures: [
            NearbyTimetableDepartureData(
              directionName: '성수',
              seconds: 9 * 3600 + 5 * 60,
              timeLabel: '09:05',
              semanticLabel: '오전 9시 5분 성수행',
              isExpress: false,
            ),
          ],
        ),
      ],
    );

    await withClock(Clock.fixed(_kst(2026, 8, 12, 9, 0)), () async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyTimetablePanel(
              data: data,
              leftName: '건대입구',
              rightName: '한양대',
              expressBadgeBuilder: () => const SizedBox.shrink(),
            ),
          ),
        ),
      );
      expect(find.text('5분'), findsOneWidget);
      expect(find.text('운행종료'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    await withClock(Clock.fixed(_kst(2026, 8, 12, 3, 30)), () async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NearbyTimetablePanel(
              data: data,
              leftName: '건대입구',
              rightName: '한양대',
              expressBadgeBuilder: () => const SizedBox.shrink(),
            ),
          ),
        ),
      );
      expect(find.text('운행종료'), findsOneWidget);
      expect(find.text('5분'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}

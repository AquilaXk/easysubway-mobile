import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/format/date_time_labels.dart';
import '../../../core/ui/line_mark.dart';
import '../../../design_tokens.dart';
import '../../../mobile_error_reporter.dart';
import '../data/server_station_timetable_repository.dart';
import '../domain/station_line.dart';
import '../domain/station_models.dart';
import '../domain/station_repositories.dart';
import 'service_pattern_badge.dart';

class StationTimetableScreen extends StatefulWidget {
  const StationTimetableScreen({
    required this.stationId,
    required this.stationName,
    required this.lines,
    this.repository,
    this.previousStation,
    this.nextStation,
    this.now,
    this.initialFilterFirstLast = false,
    super.key,
  });

  final String stationId;
  final String stationName;
  final List<StationSearchLine> lines;
  final StationTimetableRepository? repository;
  final String? previousStation;
  final String? nextStation;
  final DateTime? now;
  final bool initialFilterFirstLast;

  @override
  State<StationTimetableScreen> createState() => _StationTimetableScreenState();
}

class _StationTimetableScreenState extends State<StationTimetableScreen>
    with WidgetsBindingObserver {
  late String? _lineId;
  late StationTimetableDayType _dayType;

  /// 사용자가 고른(또는 오늘의) 요일 탭. 서버가 판정한 [_dayType]과 다르면
  /// 그 날짜가 어떤 시간표로 운행하는지 알린다.
  late StationTimetableDayType _requestedDayType;
  StationTimetable? _timetable;
  String? _directionName;
  String? _selectedDirectionFilter;
  final Map<String, String> _destinationFilters = {};
  bool _filterFirstLast = false;
  bool _filterExpress = false;
  int _selectedHour = 5;
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _hourKeys = {};
  var _loading = false;
  var _requestId = 0;
  var _isNetworkError = false;

  /// 서버가 응답했지만 시간표를 보여 줄 수 없는 상태(만료·무결성 오류·역 이름
  /// 확인 불가 등). 로컬 시간표로 덮지 않고 그대로 알린다(#437).
  var _isServerError = false;
  var _didSelectOrLoadLine = false;
  Timer? _tickerTimer;
  Duration _tickerElapsed = Duration.zero;
  DateTime? _initClockNow;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _filterFirstLast = widget.initialFilterFirstLast;
    _lineId = widget.lines.firstOrNull?.id;
    final now = widget.now ?? clock.now();
    _initClockNow = now;
    _dayType = _todayTimetableDayType(now);
    _requestedDayType = _dayType;
    _selectedHour = _initSelectedHour(now);
    if (widget.repository != null && _lineId != null) {
      unawaited(_loadInitialAvailableLine(now));
    }
    _startTicker();
  }

  @override
  void didUpdateWidget(StationTimetableScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stationId != oldWidget.stationId ||
        widget.repository != oldWidget.repository ||
        widget.now != oldWidget.now) {
      if (widget.stationId != oldWidget.stationId) {
        _didSelectOrLoadLine = false;
      }
      _destinationFilters.clear();
      _selectedDirectionFilter = null;
      _lineId = widget.lines.firstOrNull?.id;
      final now = widget.now ?? clock.now();
      _initClockNow = now;
      _dayType = _todayTimetableDayType(now);
      _requestedDayType = _dayType;
      _selectedHour = _initSelectedHour(now);
      if (widget.repository != null && _lineId != null) {
        unawaited(_loadInitialAvailableLine(now));
      }
    }
  }

  void _startTicker() {
    _tickerTimer?.cancel();
    _tickerTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      setState(() {
        _tickerElapsed += const Duration(seconds: 10);
      });
    });
  }

  void _stopTicker() {
    _tickerTimer?.cancel();
    _tickerTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTicker();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _stopTicker();
    }
  }

  @override
  void dispose() {
    _stopTicker();
    _scrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  DateTime get _effectiveNow {
    final explicitNow = widget.now;
    if (explicitNow != null) {
      return explicitNow.add(_tickerElapsed);
    }
    final currentClock = clock.now();
    if (currentClock == _initClockNow) {
      return currentClock.add(_tickerElapsed);
    }
    return currentClock;
  }

  int _initSelectedHour(DateTime now) {
    final h = journeySeoulWallTime(now).hour;
    if (h >= 5 && h <= 23) return h;
    if (h < 5) return 24;
    return 5;
  }

  Future<void> _loadInitialAvailableLine(DateTime date) async {
    final repository = widget.repository;
    if (repository == null) return;
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _isNetworkError = false;
      _isServerError = false;
    });
    final serviceDate = journeyCurrentServiceDay(date);
    StationTimetable? unavailable;
    ServerConnectionException? serverException;
    var serverUnavailable = false;
    Object? otherException;
    StackTrace otherStackTrace = StackTrace.empty;

    for (final line in widget.lines) {
      try {
        final timetable = await repository.loadStationTimetableForDate(
          stationId: widget.stationId,
          lineId: line.id,
          date: serviceDate,
        );
        if (!mounted || requestId != _requestId) return;
        if (timetable.isAvailable) {
          _applyTimetable(timetable);
          return;
        }
        unavailable ??= timetable;
      } on StationTimetableUnavailable catch (error) {
        // 이 노선 시간표가 없으면 다음 노선을 본다. 서버가 보여 줄 수 없다고 답한
        // 경우는 기억해 두고 다른 노선이 없으면 그 상태를 알린다.
        if (!_isNoTimetable(error)) serverUnavailable = true;
      } on ServerConnectionException catch (error) {
        serverException = error;
      } catch (error, stackTrace) {
        otherException = error;
        otherStackTrace = stackTrace;
      }
      if (!mounted || requestId != _requestId) return;
    }

    if (serverException != null || serverUnavailable) {
      if (!mounted || requestId != _requestId) return;
      final unreachable = serverException is ServerUnreachableException;
      setState(() {
        _timetable = null;
        _directionName = null;
        _loading = false;
        _isNetworkError = unreachable;
        _isServerError = !unreachable;
      });
      return;
    }

    if (otherException != null) {
      reportMobileError(
        otherException,
        otherStackTrace,
        context: '역 시간표 조회 중 예외가 발생했습니다.',
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _timetable = null;
        _directionName = null;
        _loading = false;
        _isNetworkError = false;
      });
      return;
    }

    if (!mounted || requestId != _requestId) return;
    setState(() {
      _timetable = unavailable;
      _directionName = null;
      _loading = false;
      _isNetworkError = false;
    });
  }

  Future<void> _load({DateTime? date}) async {
    final repository = widget.repository;
    final lineId = _lineId;
    if (repository == null || lineId == null) {
      return;
    }
    final requestId = ++_requestId;
    setState(() {
      _loading = true;
      _isNetworkError = false;
      _isServerError = false;
    });
    try {
      final timetable = date == null
          ? await repository.loadStationTimetable(
              stationId: widget.stationId,
              lineId: lineId,
              dayType: _dayType,
              referenceDate: _referenceDateForDayType(_dayType, _effectiveNow),
            )
          : await repository.loadStationTimetableForDate(
              stationId: widget.stationId,
              lineId: lineId,
              date: date,
            );
      if (!mounted || requestId != _requestId) {
        return;
      }
      _applyTimetable(timetable);
    } on StationTimetableUnavailable catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _timetable = null;
        _directionName = null;
        _loading = false;
        _isNetworkError = false;
        _isServerError = !_isNoTimetable(error);
      });
    } on ServerConnectionException catch (error) {
      if (!mounted || requestId != _requestId) {
        return;
      }
      final unreachable = error is ServerUnreachableException;
      setState(() {
        _timetable = null;
        _directionName = null;
        _loading = false;
        _isNetworkError = unreachable;
        _isServerError = !unreachable;
      });
    } catch (error, stackTrace) {
      reportMobileError(error, stackTrace, context: '역 시간표 조회 중 예외가 발생했습니다.');
      if (!mounted || requestId != _requestId) {
        return;
      }
      setState(() {
        _timetable = null;
        _directionName = null;
        _loading = false;
        _isNetworkError = false;
      });
    }
  }

  DateTime _referenceDateForDayType(
    StationTimetableDayType dayType,
    DateTime now,
  ) {
    final serviceDay = journeyCurrentServiceDay(now);
    final wall = journeySeoulWallTime(serviceDay);
    final todayIso =
        '${wall.year.toString().padLeft(4, '0')}-'
        '${wall.month.toString().padLeft(2, '0')}-'
        '${wall.day.toString().padLeft(2, '0')}';
    if (dayType == StationTimetableDayType.weekday &&
        _timetable?.dayType == StationTimetableDayType.sundayHoliday &&
        _timetable?.serviceDate == todayIso) {
      return serviceDay.add(const Duration(days: 1));
    }
    return serviceDay;
  }

  void _applyTimetable(StationTimetable timetable) {
    final directionNames = timetable.directions
        .map((direction) => direction.name)
        .toSet();
    setState(() {
      _timetable = timetable;
      _lineId = timetable.lineId;
      _dayType = timetable.dayType;
      _didSelectOrLoadLine = true;
      _isNetworkError = false;
      _isServerError = false;
      _directionName = directionNames.contains(_directionName)
          ? _directionName
          : timetable.directions.firstOrNull?.name;
      if (_selectedDirectionFilter != null &&
          !directionNames.contains(_selectedDirectionFilter)) {
        _selectedDirectionFilter = null;
      }
      _loading = false;
    });
  }

  String get _stationDisplayName {
    final name = widget.stationName.trim();
    if (name.endsWith('역')) {
      return name;
    }
    return '$name역';
  }

  int _departureToHour(StationTimetableDeparture dep) {
    final h = dep.seconds ~/ Duration.secondsPerHour;
    if (h >= 24 || h < 4) return 24;
    return h;
  }

  int _subwayHourOrder(int hour) {
    return hour < 4 ? hour + 24 : hour;
  }

  List<int> _sortSubwayHours(Iterable<int> hours) {
    final list = hours.toSet().toList();
    list.sort((a, b) {
      return _subwayHourOrder(a).compareTo(_subwayHourOrder(b));
    });
    return list;
  }

  List<int> _buildAvailableHours(StationTimetable? timetable) {
    const defaultHours = [
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
    ];
    final hours = <int>{...defaultHours};
    if (timetable != null) {
      for (final dir in timetable.directions) {
        for (final dep in dir.departures) {
          hours.add(_departureToHour(dep));
        }
      }
    }
    return _sortSubwayHours(hours);
  }

  void _scrollToHour(int targetHour, List<int> sortedHours) {
    setState(() => _selectedHour = targetHour);
    if (sortedHours.isEmpty) return;

    final bestHour = targetHour;

    final key = _hourKeys[bestHour];
    if (key?.currentContext != null) {
      unawaited(
        Scrollable.ensureVisible(
          key!.currentContext!,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          alignment: 0.0,
        ),
      );
    }
  }

  String _getDefaultTerminus(StationTimetableDirection direction) {
    final selected = _destinationFilters[direction.name];
    if (selected != null && selected.isNotEmpty) {
      if (selected == '전체') return '전체';
      return selected.endsWith('행') ? selected : '$selected행';
    }

    final clean = direction.name.replaceAll('방면', '').trim();
    const genericDirections = {
      '상행',
      '하행',
      '상선',
      '하선',
      '내선',
      '외선',
      '순환',
      '내선순환',
      '외선순환',
    };
    if (clean.isNotEmpty && !genericDirections.contains(clean)) {
      return clean;
    }

    final destinations = direction.departures
        .map((d) => d.destination.trim())
        .where((d) => d.isNotEmpty && !genericDirections.contains(d))
        .toSet();
    if (destinations.isNotEmpty) {
      return destinations.last;
    }
    return '전체';
  }

  List<StationTimetableDeparture> _filterDepartures(
    StationTimetableDirection direction,
  ) {
    var list = direction.departures;

    final destFilter = _destinationFilters[direction.name];
    if (destFilter != null && destFilter.isNotEmpty && destFilter != '전체') {
      final cleanFilter = destFilter.replaceAll('행', '').trim();
      list = list.where((dep) {
        final d = dep.destination.trim();
        final rawLabel = dep.destinationLabel.trim();
        return d == destFilter ||
            rawLabel == destFilter ||
            d.replaceAll('행', '').trim() == cleanFilter ||
            rawLabel.replaceAll('행', '').trim() == cleanFilter;
      }).toList();
    }

    if (_filterExpress) {
      list = list.where((dep) => dep.isExpress).toList();
    }

    if (_filterFirstLast && list.isNotEmpty) {
      list = {list.first, list.last}.toList();
    }

    return list;
  }

  StationTimetableDeparture? _findNextDeparture({
    required StationTimetableDirection direction,
    required bool isToday,
    required DateTime effectiveNow,
  }) {
    if (!isToday || direction.departures.isEmpty) return null;
    final wall = journeySeoulWallTime(effectiveNow);
    final currentSeconds =
        wall.hour * Duration.secondsPerHour +
        wall.minute * Duration.secondsPerMinute +
        wall.second;
    final isLateNight = wall.hour < 4;
    final lateNightServiceSeconds = Duration.secondsPerDay + currentSeconds;

    final nextIndex = isLateNight
        ? direction.departures.indexWhere(
            (dep) => _isLateNightCandidate(
              dep.seconds,
              currentSeconds,
              lateNightServiceSeconds,
            ),
          )
        : direction.departures.indexWhere(
            (dep) => dep.seconds >= currentSeconds,
          );

    if (nextIndex == -1) return null;
    return direction.departures[nextIndex];
  }

  Set<StationTimetableDeparture> _findPastDepartures({
    required StationTimetableDirection direction,
    required bool isToday,
    required DateTime effectiveNow,
    required StationTimetableDeparture? nextDeparture,
  }) {
    if (!isToday || nextDeparture == null) return const {};
    final nextIndex = direction.departures.indexOf(nextDeparture);
    if (nextIndex <= 0) return const {};
    return direction.departures.sublist(0, nextIndex).toSet();
  }

  String _formatDestinationLabel(
    StationTimetableDeparture departure,
    StationTimetableDirection direction,
  ) {
    if (departure.destinationLabel.isNotEmpty) {
      return departure.destinationLabel;
    }
    final fallback = direction.name.replaceAll('방면', '').trim();
    if (fallback.isNotEmpty) {
      if (fallback.contains('순환')) {
        return fallback;
      }
      return fallback.endsWith('행') ? fallback : '$fallback행';
    }
    return '열차';
  }

  @override
  Widget build(BuildContext context) {
    final timetable = _timetable;
    final currentLine =
        widget.lines.where((l) => l.id == _lineId).firstOrNull ??
        widget.lines.firstOrNull;
    final lineColor = lineInkOnWhite(_parseLineColor(currentLine?.color));
    final lineDisplayName = currentLine != null
        ? _formatLineName(currentLine.name)
        : '';

    final effectiveNow = _effectiveNow;
    final isToday = _dayType == _todayTimetableDayType(effectiveNow);
    final availableHours = _buildAvailableHours(timetable);

    final List<StationTimetableDirection> visibleDirections;
    if (timetable == null || !timetable.isAvailable) {
      visibleDirections = const [];
    } else if (_selectedDirectionFilter != null) {
      final filtered = timetable.directions
          .where((d) => d.name == _selectedDirectionFilter)
          .toList();
      visibleDirections = filtered.isNotEmpty ? filtered : timetable.directions;
    } else {
      visibleDirections = timetable.directions;
    }

    return Scaffold(
      backgroundColor: EasySubwayAccessibleColors.surface,
      appBar: AppBar(
        backgroundColor: EasySubwayAccessibleColors.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        title: Semantics(
          header: true,
          label: '${widget.stationName} 시간표',
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    _stationDisplayName,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: EasySubwayAccessibleColors.text,
                      fontWeight: EasySubwayFontWeight.emphasis,
                      fontSize: 18,
                    ),
                  ),
                ),
                if (lineDisplayName.isNotEmpty) ...[
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      lineDisplayName,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: lineColor,
                        fontWeight: EasySubwayFontWeight.emphasis,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: '닫기',
            icon: const Icon(
              Icons.close,
              size: 24,
              color: EasySubwayAccessibleColors.secondaryText,
            ),
            onPressed: () => unawaited(Navigator.maybePop(context)),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1.0),
          child: Divider(
            height: 1,
            thickness: 1,
            color: EasySubwayAccessibleColors.line,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.lines.length > 1) ...[
              Container(
                color: EasySubwayAccessibleColors.surface,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final line in widget.lines)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            key: Key('stationTimetableLine-${line.id}'),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            showCheckmark: false,
                            label: Text(
                              _formatLineName(line.name),
                              style: TextStyle(
                                fontWeight: _lineId == line.id
                                    ? EasySubwayFontWeight.boldForContrast
                                    : EasySubwayFontWeight.regular,
                                color: _lineId == line.id
                                    ? EasySubwayAccessibleColors.onPrimary
                                    : EasySubwayAccessibleColors.text,
                              ),
                            ),
                            selected: _lineId == line.id,
                            selectedColor: lineInkOnWhite(
                              _parseLineColor(line.color),
                            ),
                            backgroundColor:
                                EasySubwayAccessibleColors.surfaceSubtle,
                            side: BorderSide.none,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            onSelected: (_) {
                              setState(() {
                                _lineId = line.id;
                                _didSelectOrLoadLine = true;
                                _destinationFilters.clear();
                                _selectedDirectionFilter = null;
                              });
                              unawaited(_load());
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(
                height: 1,
                thickness: 1,
                color: EasySubwayAccessibleColors.line,
              ),
            ],

            _buildDayAndFilterBar(),
            const Divider(
              height: 1,
              thickness: 1,
              color: EasySubwayAccessibleColors.line,
            ),
            ?_buildServiceDayNote(timetable),

            () {
              final renderedHours = _getSortedDeparturesHours(
                visibleDirections,
              );
              return _buildHourSelector(availableHours, renderedHours);
            }(),
            const Divider(
              height: 1,
              thickness: 1,
              color: EasySubwayAccessibleColors.line,
            ),

            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_isNetworkError)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: _buildNetworkErrorView(),
                  ),
                ),
              )
            else if (_isServerError)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: _buildServerErrorView(),
                  ),
                ),
              )
            else if (timetable == null || !timetable.isAvailable)
              const Expanded(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: _StationTimetableEmptyMessage(
                      message: '시간표 정보가 없어요',
                    ),
                  ),
                ),
              )
            else ...[
              if (timetable.isOfflineFallback) _buildOfflineFallbackNotice(),
              _buildDirectionHeader(directions: visibleDirections),
              const Divider(
                height: 1,
                thickness: 1,
                color: EasySubwayAccessibleColors.line,
              ),

              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  child: _buildDepartureList(
                    visibleDirections: visibleDirections,
                    availableHours: availableHours,
                    effectiveNow: effectiveNow,
                    isToday: isToday,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildOfflineFallbackNotice() {
    return Semantics(
      container: true,
      label: '기기에 저장된 시간표를 보고 있어요.',
      child: Container(
        key: const Key('stationTimetableOfflineBanner'),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: EasySubwayAccessibleColors.statusWarningSurface,
        child: const Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              size: 16,
              color: EasySubwayAccessibleColors.statusWarningContent,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                '기기에 저장된 시간표를 보고 있어요.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: EasySubwayFontWeight.regular,
                  color: EasySubwayAccessibleColors.statusWarningContent,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 서버가 시간표 없음(노선·날짜 미포함)이라고 답한 경우. 그 밖의 사용 불가
  /// 사유는 서버 오류 상태로 알린다.
  bool _isNoTimetable(StationTimetableUnavailable error) =>
      error.reason == 'TIMETABLE_NOT_COVERED' ||
      error.reason == 'STATION_LINE_NOT_FOUND';

  Widget _buildServerErrorView() {
    return Semantics(
      container: true,
      label: '지금은 시간표를 불러올 수 없어요. 잠시 후 다시 시도해 주세요.',
      child: Column(
        key: const Key('station-timetable-server-error-view'),
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          const ExcludeSemantics(
            child: Text(
              '지금은 시간표를 불러올 수 없어요',
              style: TextStyle(
                fontSize: 16,
                fontWeight: EasySubwayFontWeight.emphasis,
                color: EasySubwayAccessibleColors.text,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          const ExcludeSemantics(
            child: Text(
              '잠시 후 다시 시도해 주세요.',
              style: TextStyle(
                fontSize: 14,
                color: EasySubwayAccessibleColors.secondaryText,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            key: const Key('station-timetable-server-retry-button'),
            onPressed: _loading
                ? null
                : () {
                    if (_didSelectOrLoadLine && _lineId != null) {
                      unawaited(_load());
                    } else {
                      unawaited(_loadInitialAvailableLine(_effectiveNow));
                    }
                  },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text(
              '다시 시도',
              style: TextStyle(fontWeight: EasySubwayFontWeight.regular),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: EasySubwayAccessibleColors.primary,
              side: const BorderSide(color: EasySubwayAccessibleColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNetworkErrorView() {
    return Semantics(
      container: true,
      label: '네트워크 연결 불안정, 시간표 정보를 불러오지 못했습니다. 다시 시도해 주세요.',
      child: Column(
        key: const Key('station-timetable-network-error-view'),
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: EasySubwayAccessibleColors.surfaceSubtle,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wifi_off_rounded,
              size: 28,
              color: EasySubwayAccessibleColors.secondaryText,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '네트워크 연결 불안정',
            style: TextStyle(
              fontSize: 16,
              fontWeight: EasySubwayFontWeight.emphasis,
              color: EasySubwayAccessibleColors.text,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          const Text(
            '시간표 정보를 불러올 수 없어요.\n네트워크 상태를 확인하고 다시 시도해 주세요.',
            style: TextStyle(
              fontSize: 14,
              color: EasySubwayAccessibleColors.secondaryText,
              height: 1.4,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            key: const Key('station-timetable-retry-button'),
            onPressed: _loading
                ? null
                : () {
                    if (_didSelectOrLoadLine && _lineId != null) {
                      unawaited(_load());
                    } else {
                      unawaited(_loadInitialAvailableLine(_effectiveNow));
                    }
                  },
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text(
              '다시 시도',
              style: TextStyle(fontWeight: EasySubwayFontWeight.regular),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: EasySubwayAccessibleColors.primary,
              side: const BorderSide(color: EasySubwayAccessibleColors.primary),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 고른 요일 탭과 서버가 판정한 요일 종류가 다를 때(예: 토요일 시간표가 없는
  /// 노선의 토요일) 그 날짜의 실제 운행 시간표를 알린다.
  Widget? _buildServiceDayNote(StationTimetable? timetable) {
    final serviceDate = timetable?.serviceDate;
    if (timetable == null ||
        serviceDate == null ||
        _loading ||
        timetable.dayType == _requestedDayType) {
      return null;
    }
    final parts = serviceDate.split('-').map(int.parse).toList();
    final date = DateTime.utc(parts[0], parts[1], parts[2]);
    const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
    final dayLabel = _dayTypeLabel(timetable.dayType);
    return Container(
      width: double.infinity,
      color: EasySubwayAccessibleColors.surfaceSubtle,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Text(
        '${date.month}월 ${date.day}일(${weekdays[date.weekday - 1]})은 '
        '$dayLabel 시간표로 운행해요',
        key: const Key('station-timetable-service-day-note'),
        style: const TextStyle(
          fontSize: 13,
          fontWeight: EasySubwayFontWeight.regular,
          color: EasySubwayAccessibleColors.text,
        ),
      ),
    );
  }

  String _dayTypeLabel(StationTimetableDayType dayType) => switch (dayType) {
    StationTimetableDayType.weekday => '평일',
    StationTimetableDayType.saturday => '토요일',
    StationTimetableDayType.sundayHoliday => '공휴일',
  };

  /// 요일 탭과 필터 칩. 큰 글자에서 한 줄에 다 들어가지 않으면 필터 칩이 다음
  /// 줄로 내려가 잘리지 않고 위쪽 선택 밑줄과도 간격을 둔다.
  Widget _buildDayAndFilterBar() {
    return ColoredBox(
      color: EasySubwayAccessibleColors.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: EasySubwaySpacing.sm,
          runSpacing: EasySubwaySpacing.sm,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final dayType in StationTimetableDayType.values)
                  _buildDayTab(dayType),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                _buildFilterCapsule(
                  label: '첫·막차',
                  isSelected: _filterFirstLast,
                  onTap: () {
                    setState(() {
                      _filterFirstLast = !_filterFirstLast;
                    });
                  },
                ),
                _buildFilterCapsule(
                  label: '급행',
                  isSelected: _filterExpress,
                  onTap: () {
                    setState(() {
                      _filterExpress = !_filterExpress;
                    });
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayTab(StationTimetableDayType dayType) {
    final isSelected = _dayType == dayType;
    final label = _dayTypeLabel(dayType);
    void onTap() {
      setState(() {
        _dayType = dayType;
        _requestedDayType = dayType;
      });
      unawaited(_load());
    }

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: Key('stationTimetableDay-${dayType.name}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EasySubwayTouchTarget.iconOnly,
            minHeight: EasySubwayTouchTarget.iconOnly,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 14, bottom: 8),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: isSelected ? 16 : 15,
                      fontWeight: isSelected
                          ? EasySubwayFontWeight.emphasis
                          : EasySubwayFontWeight.regular,
                      color: isSelected
                          ? EasySubwayAccessibleColors.text
                          : EasySubwayAccessibleColors.secondaryText,
                    ),
                  ),
                ),
                Container(
                  height: 2.5,
                  width: isSelected ? 32 : 0,
                  color: isSelected
                      ? EasySubwayAccessibleColors.text
                      : Colors.transparent,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterCapsule({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Semantics(
      key: Key('stationTimetableFilter-$label'),
      button: true,
      toggled: isSelected,
      label: '$label 필터',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EasySubwayTouchTarget.iconOnly,
            minHeight: EasySubwayTouchTarget.iconOnly,
          ),
          child: Center(
            widthFactor: 1.0,
            heightFactor: 1.0,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: isSelected
                    ? EasySubwayAccessibleColors.surfaceBrandChrome
                    : EasySubwayAccessibleColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(EasySubwayRadius.control),
                  side: BorderSide(
                    color: isSelected
                        ? EasySubwayAccessibleColors.primary
                        : EasySubwayAccessibleColors.line,
                    width: 1,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: isSelected
                        ? EasySubwayAccessibleColors.primary
                        : EasySubwayAccessibleColors.secondaryText,
                    fontSize: 13,
                    fontWeight: isSelected
                        ? EasySubwayFontWeight.emphasis
                        : EasySubwayFontWeight.regular,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHourSelector(List<int> availableHours, List<int> renderedHours) {
    return Container(
      color: EasySubwayAccessibleColors.surface,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            for (final hour in availableHours)
              _buildHourPill(hour, renderedHours),
          ],
        ),
      ),
    );
  }

  List<int> _getSortedDeparturesHours(
    List<StationTimetableDirection> visibleDirections,
  ) {
    final set = <int>{};
    for (final dir in visibleDirections) {
      final filtered = _filterDepartures(dir);
      for (final dep in filtered) {
        set.add(_departureToHour(dep));
      }
    }
    return _sortSubwayHours(set);
  }

  Widget _buildHourPill(int hour, List<int> sortedDepHours) {
    final isSelected = _selectedHour == hour;
    final label = hour == 24 ? '24시' : '$hour시';
    void onTap() => _scrollToHour(hour, sortedDepHours);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: isSelected,
        label: label,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: EasySubwayTouchTarget.iconOnly,
              minHeight: EasySubwayTouchTarget.iconOnly,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? EasySubwayAccessibleColors.surfaceBrandChrome
                      : EasySubwayAccessibleColors.surface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected
                        ? EasySubwayAccessibleColors.primary
                        : EasySubwayAccessibleColors.line,
                    width: isSelected ? 1.2 : 1.0,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: isSelected
                        ? EasySubwayAccessibleColors.primary
                        : EasySubwayAccessibleColors.secondaryText,
                    fontSize: 14,
                    fontWeight: isSelected
                        ? EasySubwayFontWeight.emphasis
                        : EasySubwayFontWeight.regular,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 방면 칩과 종착역 선택은 서로 겹치지 않는 48dp 터치 영역을 각자 가져 두 줄이 96dp이다.
  /// 이전 시각 높이(72dp)에는 들어가지 않으므로 위아래 여백은 두지 않고 그 높이를 그대로
  /// 쓴다. 터치 영역이 칩·글자 시각 크기보다 커서 둘 사이 시각 간격도 넓어진다.
  Widget _buildDirectionHeader({
    required List<StationTimetableDirection> directions,
  }) {
    if (directions.isEmpty) return const SizedBox.shrink();

    if (directions.length == 1) {
      final direction = directions.first;
      final origIndex = _timetable?.directions.indexOf(direction) ?? 0;
      return Container(
        color: EasySubwayAccessibleColors.surfaceSubtle,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            _buildDirectionTitleChip(direction, origIndex >= 0 ? origIndex : 0),
            const SizedBox(height: 2),
            _buildTerminusFilterDropdown(direction),
          ],
        ),
      );
    }

    final left = directions[0];
    final right = directions[1];

    return Container(
      color: EasySubwayAccessibleColors.surfaceSubtle,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    _buildDirectionTitleChip(left, 0),
                    _buildTerminusFilterDropdown(left),
                  ],
                ),
              ),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: EasySubwayAccessibleColors.line,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  children: [
                    _buildDirectionTitleChip(right, 1),
                    _buildTerminusFilterDropdown(right),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDirectionTitleChip(
    StationTimetableDirection direction,
    int index,
  ) {
    final displayName = formatStationDirectionName(
      direction.name,
      previousStation: widget.previousStation,
      nextStation: widget.nextStation,
      directionIndex: index,
    );
    final isSelected =
        _selectedDirectionFilter == direction.name ||
        (_selectedDirectionFilter == null && _directionName == direction.name);

    return Theme(
      data: Theme.of(context).copyWith(
        canvasColor: EasySubwayAccessibleColors.surfaceSubtle,
        chipTheme: Theme.of(context).chipTheme.copyWith(
          backgroundColor: EasySubwayAccessibleColors.surfaceSubtle,
          selectedColor: EasySubwayAccessibleColors.surfaceSubtle,
          surfaceTintColor: Colors.transparent,
        ),
      ),
      child: ChoiceChip(
        key: Key('stationTimetableDirection-${direction.name}'),
        materialTapTargetSize: MaterialTapTargetSize.padded,
        label: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: EasySubwayTouchTarget.iconOnly,
            minHeight: EasySubwayTouchTarget.iconOnly,
          ),
          child: Align(
            alignment: Alignment.center,
            widthFactor: 1.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Text(
                displayName,
                textAlign: TextAlign.center,
                softWrap: true,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: isSelected
                      ? EasySubwayFontWeight.emphasis
                      : EasySubwayFontWeight.regular,
                  color: isSelected
                      ? EasySubwayAccessibleColors.text
                      : EasySubwayAccessibleColors.secondaryText,
                ),
              ),
            ),
          ),
        ),
        selected: isSelected,
        onSelected: (_) {
          setState(() {
            _directionName = direction.name;
            _selectedDirectionFilter =
                _selectedDirectionFilter == direction.name
                ? null
                : direction.name;
          });
        },
        color: const WidgetStatePropertyAll(
          EasySubwayAccessibleColors.surfaceSubtle,
        ),
        backgroundColor: EasySubwayAccessibleColors.surfaceSubtle,
        selectedColor: EasySubwayAccessibleColors.surfaceSubtle,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        pressElevation: 0,
        side: BorderSide.none,
        padding: EdgeInsets.zero,
        labelPadding: EdgeInsets.zero,
        showCheckmark: false,
      ),
    );
  }

  Widget _buildTerminusFilterDropdown(StationTimetableDirection direction) {
    final current = _getDefaultTerminus(direction);
    final destinations = direction.departures
        .map((d) => d.destination.trim())
        .where((d) => d.isNotEmpty)
        .toSet()
        .toList();

    final dropdownChild = ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: EasySubwayTouchTarget.iconOnly,
        minHeight: EasySubwayTouchTarget.iconOnly,
      ),
      child: Align(
        alignment: Alignment.center,
        widthFactor: 1.0,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  current,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: EasySubwayAccessibleColors.secondaryText,
                    fontSize: 13,
                    fontWeight: EasySubwayFontWeight.regular,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              const Icon(
                Icons.keyboard_arrow_down,
                size: 16,
                color: EasySubwayAccessibleColors.secondaryText,
              ),
            ],
          ),
        ),
      ),
    );

    if (destinations.isEmpty) {
      return dropdownChild;
    }

    return PopupMenuButton<String>(
      key: Key('stationTimetableTerminusDropdown-${direction.name}'),
      tooltip: '종착역 선택',
      onSelected: (val) {
        setState(() {
          _destinationFilters[direction.name] = val;
        });
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          key: Key('stationTimetableTerminusItem-all'),
          value: '전체',
          child: Text('전체'),
        ),
        for (final dest in destinations)
          PopupMenuItem(
            key: Key('stationTimetableTerminusItem-$dest'),
            value: dest,
            child: Text(dest.endsWith('행') ? dest : '$dest행'),
          ),
      ],
      child: dropdownChild,
    );
  }

  Widget _buildDepartureList({
    required List<StationTimetableDirection> visibleDirections,
    required List<int> availableHours,
    required DateTime effectiveNow,
    required bool isToday,
  }) {
    if (visibleDirections.length == 2) {
      final leftDirection = visibleDirections[0];
      final rightDirection = visibleDirections[1];

      final leftFiltered = _filterDepartures(leftDirection);
      final rightFiltered = _filterDepartures(rightDirection);

      final leftFirst = leftFiltered.firstOrNull;
      final leftLast = leftFiltered.lastOrNull;
      final rightFirst = rightFiltered.firstOrNull;
      final rightLast = rightFiltered.lastOrNull;

      final leftByHour = <int, List<StationTimetableDeparture>>{};
      for (final dep in leftFiltered) {
        leftByHour.putIfAbsent(_departureToHour(dep), () => []).add(dep);
      }

      final rightByHour = <int, List<StationTimetableDeparture>>{};
      for (final dep in rightFiltered) {
        rightByHour.putIfAbsent(_departureToHour(dep), () => []).add(dep);
      }

      final leftNextDeparture = _findNextDeparture(
        direction: leftDirection,
        isToday: isToday,
        effectiveNow: effectiveNow,
      );
      final leftPastDepartures = _findPastDepartures(
        direction: leftDirection,
        isToday: isToday,
        effectiveNow: effectiveNow,
        nextDeparture: leftNextDeparture,
      );

      final rightNextDeparture = _findNextDeparture(
        direction: rightDirection,
        isToday: isToday,
        effectiveNow: effectiveNow,
      );
      final rightPastDepartures = _findPastDepartures(
        direction: rightDirection,
        isToday: isToday,
        effectiveNow: effectiveNow,
        nextDeparture: rightNextDeparture,
      );

      final hoursWithDeps = <int>{...leftByHour.keys, ...rightByHour.keys};
      final sortedHours = _sortSubwayHours(hoursWithDeps);

      if (sortedHours.isEmpty) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(
            child: Text(
              '해당하는 열차가 없습니다',
              style: TextStyle(
                color: EasySubwayAccessibleColors.secondaryText,
                fontSize: 14,
              ),
            ),
          ),
        );
      }

      return Column(
        children: [
          for (int idx = 0; idx < sortedHours.length; idx++) ...[
            if (idx > 0)
              const Divider(
                height: 1,
                thickness: 1,
                color: EasySubwayAccessibleColors.line,
              ),
            () {
              final hour = sortedHours[idx];
              final leftList = leftByHour[hour] ?? const [];
              final rightList = rightByHour[hour] ?? const [];

              return Container(
                key: _hourKeys.putIfAbsent(hour, () => GlobalKey()),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (int i = 0; i < leftList.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  thickness: 1,
                                  color:
                                      EasySubwayAccessibleColors.surfaceSubtle,
                                ),
                              _buildDepartureItem(
                                departure: leftList[i],
                                direction: leftDirection,
                                isFirst:
                                    leftList[i] == leftFirst ||
                                    leftList[i] == leftDirection.firstDeparture,
                                isLast:
                                    leftList[i] == leftLast ||
                                    leftList[i] == leftDirection.lastDeparture,
                                isNext:
                                    isToday && leftList[i] == leftNextDeparture,
                                isPast:
                                    isToday &&
                                    leftPastDepartures.contains(leftList[i]),
                                effectiveNow: effectiveNow,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: EasySubwayAccessibleColors.line,
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (int i = 0; i < rightList.length; i++) ...[
                              if (i > 0)
                                const Divider(
                                  height: 1,
                                  thickness: 1,
                                  color:
                                      EasySubwayAccessibleColors.surfaceSubtle,
                                ),
                              _buildDepartureItem(
                                departure: rightList[i],
                                direction: rightDirection,
                                isFirst:
                                    rightList[i] == rightFirst ||
                                    rightList[i] ==
                                        rightDirection.firstDeparture,
                                isLast:
                                    rightList[i] == rightLast ||
                                    rightList[i] ==
                                        rightDirection.lastDeparture,
                                isNext:
                                    isToday &&
                                    rightList[i] == rightNextDeparture,
                                isPast:
                                    isToday &&
                                    rightPastDepartures.contains(rightList[i]),
                                effectiveNow: effectiveNow,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }(),
          ],
          const SizedBox(height: 32),
        ],
      );
    }

    // Single direction full width
    final direction = visibleDirections.first;
    final filtered = _filterDepartures(direction);
    final singleFirst = filtered.firstOrNull;
    final singleLast = filtered.lastOrNull;
    final byHour = <int, List<StationTimetableDeparture>>{};
    for (final dep in filtered) {
      byHour.putIfAbsent(_departureToHour(dep), () => []).add(dep);
    }

    final nextDeparture = _findNextDeparture(
      direction: direction,
      isToday: isToday,
      effectiveNow: effectiveNow,
    );
    final pastDepartures = _findPastDepartures(
      direction: direction,
      isToday: isToday,
      effectiveNow: effectiveNow,
      nextDeparture: nextDeparture,
    );

    final hoursWithDeps = byHour.keys.toSet();
    final sortedHours = _sortSubwayHours(hoursWithDeps);

    if (sortedHours.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(
          child: Text(
            '해당하는 열차가 없습니다',
            style: TextStyle(
              color: EasySubwayAccessibleColors.secondaryText,
              fontSize: 14,
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        for (int idx = 0; idx < sortedHours.length; idx++) ...[
          if (idx > 0)
            const Divider(
              height: 1,
              thickness: 1,
              color: EasySubwayAccessibleColors.line,
            ),
          () {
            final hour = sortedHours[idx];
            final list = byHour[hour] ?? const [];

            return Container(
              key: _hourKeys.putIfAbsent(hour, () => GlobalKey()),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < list.length; i++) ...[
                    if (i > 0)
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: EasySubwayAccessibleColors.surfaceSubtle,
                      ),
                    _buildDepartureItem(
                      departure: list[i],
                      direction: direction,
                      isFirst:
                          list[i] == singleFirst ||
                          list[i] == direction.firstDeparture,
                      isLast:
                          list[i] == singleLast ||
                          list[i] == direction.lastDeparture,
                      isNext: isToday && list[i] == nextDeparture,
                      isPast: isToday && pastDepartures.contains(list[i]),
                      effectiveNow: effectiveNow,
                    ),
                  ],
                ],
              ),
            );
          }(),
        ],
        const SizedBox(height: 32),
      ],
    );
  }

  Widget _buildDepartureItem({
    required StationTimetableDeparture departure,
    required StationTimetableDirection direction,
    required bool isFirst,
    required bool isLast,
    required bool isNext,
    required bool isPast,
    required DateTime effectiveNow,
  }) {
    final dest = _formatDestinationLabel(departure, direction);

    return Semantics(
      label: departure.semanticLabel,
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: MediaQuery.textScalerOf(context).scale(13) > 18
                ? 10
                : 16,
            vertical: 11,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 5,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    departure.timeLabel,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: EasySubwayFontWeight.regular,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isPast
                          ? EasySubwayAccessibleColors.mutedText
                          : EasySubwayAccessibleColors.text,
                    ),
                  ),
                  if (isFirst)
                    DecoratedBox(
                      decoration: ShapeDecoration(
                        color: EasySubwayAccessibleColors.surfaceBrandChrome,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            EasySubwayRadius.control,
                          ),
                          side: const BorderSide(
                            color: EasySubwayAccessibleColors.primary,
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        child: Text(
                          '첫차',
                          style: TextStyle(
                            color: EasySubwayAccessibleColors.primary,
                            fontSize: 10,
                            fontWeight: EasySubwayFontWeight.emphasis,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  if (isLast)
                    DecoratedBox(
                      decoration: ShapeDecoration(
                        color: EasySubwayAccessibleColors.surfaceSubtle,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            EasySubwayRadius.control,
                          ),
                          side: const BorderSide(
                            color: EasySubwayAccessibleColors.red,
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1.5,
                        ),
                        child: Text(
                          '막차',
                          style: TextStyle(
                            color: EasySubwayAccessibleColors.red,
                            fontSize: 10,
                            fontWeight: EasySubwayFontWeight.emphasis,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                  if (departure.isExpress)
                    ServicePatternBadge(departure: departure),
                ],
              ),
              if (isNext)
                Builder(
                  builder: (context) {
                    final countdown = _formatStationDepartureCountdown(
                      departure.seconds,
                      effectiveNow,
                    );
                    final isImminent = countdown == '곧 도착' || countdown == '진입';
                    final isWarning =
                        !isImminent &&
                        (countdown == '1분 뒤 도착' ||
                            countdown == '2분 뒤 도착' ||
                            countdown == '3분 뒤 도착' ||
                            countdown.startsWith('1분') ||
                            countdown.startsWith('2분') ||
                            countdown.startsWith('3분'));
                    final Color countdownColor = isImminent
                        ? EasySubwayColorPrimitives.statusDanger
                        : (isWarning
                              ? EasySubwayAccessibleColors.amber
                              : EasySubwayAccessibleColors.secondaryText);
                    final FontWeight countdownWeight = (isImminent || isWarning)
                        ? EasySubwayFontWeight.emphasis
                        : EasySubwayFontWeight.regular;
                    return Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            countdown,
                            maxLines: 1,
                            style: TextStyle(
                              color: countdownColor,
                              fontSize: 13,
                              fontWeight: countdownWeight,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 3),
              Text(
                dest,
                style: TextStyle(
                  fontSize: 13,
                  color: isPast
                      ? EasySubwayAccessibleColors.mutedText
                      : EasySubwayAccessibleColors.secondaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

StationTimetableDayType _todayTimetableDayType(DateTime now) {
  final serviceDay = journeyCurrentServiceDay(now);
  return switch (serviceDay.weekday) {
    DateTime.saturday => StationTimetableDayType.saturday,
    DateTime.sunday => StationTimetableDayType.sundayHoliday,
    _ => StationTimetableDayType.weekday,
  };
}

class _StationTimetableEmptyMessage extends StatelessWidget {
  const _StationTimetableEmptyMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Text(
      message,
      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: EasySubwayAccessibleColors.secondaryText,
        height: 1.35,
      ),
    );
  }
}

bool _isLateNightCandidate(
  int seconds,
  int currentSeconds,
  int lateNightServiceSeconds,
) {
  if (seconds >= Duration.secondsPerDay) {
    return seconds >= lateNightServiceSeconds;
  }
  return seconds >= currentSeconds &&
      (seconds - currentSeconds <= 2 * Duration.secondsPerHour ||
          seconds < 4 * Duration.secondsPerHour);
}

String _formatStationDepartureCountdown(int seconds, DateTime now) {
  final wall = journeySeoulWallTime(now);
  final currentSeconds =
      wall.hour * Duration.secondsPerHour +
      wall.minute * Duration.secondsPerMinute +
      wall.second;
  final isLateNight = wall.hour < 4;
  final lateNightServiceSeconds = Duration.secondsPerDay + currentSeconds;

  final int diffSeconds;
  if (isLateNight && seconds >= Duration.secondsPerDay) {
    diffSeconds = seconds - lateNightServiceSeconds;
  } else {
    diffSeconds = seconds - currentSeconds;
  }

  if (diffSeconds < 60) {
    return '곧 도착';
  }
  final minutes = (diffSeconds / 60).round();
  if (minutes <= 0) {
    return '곧 도착';
  }
  if (minutes < 60) {
    return '$minutes분 뒤 도착';
  }
  final hours = minutes ~/ 60;
  final remMin = minutes % 60;
  return remMin == 0 ? '$hours시간 뒤 도착' : '$hours시간 $remMin분 뒤 도착';
}

String formatStationDirectionName(
  String rawName, {
  String? previousStation,
  String? nextStation,
  int? directionIndex,
}) {
  final clean = rawName.trim();
  final prev = previousStation?.trim();
  final next = nextStation?.trim();

  // 1. Direct match with adjacent station names
  if (prev != null && prev.isNotEmpty && clean.contains(prev)) {
    return '$prev 방면';
  }
  if (next != null && next.isNotEmpty && clean.contains(next)) {
    return '$next 방면';
  }

  // 2. Generic transit tokens (상행/상선/내선 vs 하행/하선/외선)
  final isUpboundToken =
      clean.contains('상행') ||
      clean.contains('상선') ||
      clean.contains('내선') ||
      clean.contains('내선순환');

  final isDownboundToken =
      clean.contains('하행') ||
      clean.contains('하선') ||
      clean.contains('외선') ||
      clean.contains('외선순환');

  if (isUpboundToken && prev != null && prev.isNotEmpty) {
    return '$prev 방면';
  }
  if (isDownboundToken && next != null && next.isNotEmpty) {
    return '$next 방면';
  }

  // 3. Fallback based on 2-column index (0 = Upbound / Previous, 1 = Downbound / Next)
  if (directionIndex == 0 &&
      prev != null &&
      prev.isNotEmpty &&
      !isDownboundToken) {
    return '$prev 방면';
  }
  if (directionIndex == 1 &&
      next != null &&
      next.isNotEmpty &&
      !isUpboundToken) {
    return '$next 방면';
  }

  // 4. Terminal stations where only one neighbor station exists
  if (prev != null &&
      prev.isNotEmpty &&
      (next == null || next.isEmpty) &&
      !isDownboundToken) {
    return '$prev 방면';
  }
  if (next != null &&
      next.isNotEmpty &&
      (prev == null || prev.isEmpty) &&
      !isUpboundToken) {
    return '$next 방면';
  }

  return clean.endsWith('방면') ? clean : '$clean 방면';
}

Color _parseLineColor(String? colorStr) {
  if (colorStr == null || colorStr.isEmpty) {
    return EasySubwayAccessibleColors.text;
  }
  try {
    final hex = colorStr.replaceAll('#', '');
    return Color(int.parse(hex.length == 6 ? '0xFF$hex' : '0x$hex'));
  } catch (_) {}
  return EasySubwayAccessibleColors.text;
}

String _formatLineName(String raw) {
  return raw.replaceFirst(RegExp(r'^(수도권\s*|서울\s*)'), '');
}

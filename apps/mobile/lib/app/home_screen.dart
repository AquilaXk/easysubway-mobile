import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../accessible_design.dart';
import '../features/account/user_data_deletion.dart';
import '../features/account/presentation/user_data_deletion_screen.dart';
import '../features/ads/active_ad_banner.dart';
import '../features/ads/ad_repository.dart';
import '../features/attribution/presentation/data_source_attribution_screen.dart';
import '../features/facility_report/domain/facility_report_repository.dart';
import '../features/facility_report/domain/facility_report_result.dart';
import '../features/facility_report/domain/facility_report_location.dart';
import '../features/facility_report/domain/facility_report_target.dart';
import '../features/facility_report/presentation/facility_report_screen.dart';
import '../features/facility_report/presentation/my_facility_reports_screens.dart';
import '../features/favorites/domain/favorite_route.dart';
import '../features/favorites/favorite_facility.dart';
import '../features/favorites/presentation/favorite_home_screen.dart';
import '../features/get_off_alarm/get_off_alarm_controller.dart';
import '../features/journey/application/journey_search_controller.dart';
import '../features/journey/domain/transfer_guide.dart';
import '../features/journey/journey_session_provider.dart';
import '../features/journey/domain/journey_repository.dart';
import '../features/journey/presentation/journey_search_screen.dart';
import '../features/mobility_profile/mobility_preset_labels.dart';
import '../features/mobility_profile/mobility_preset_picker.dart';
import '../features/mobility_profile/mobility_profile_policy.dart';
import '../features/network_map/application/network_map_region_bridge.dart';
import '../features/network_map/domain/network_map_models.dart';
import '../core/ui/region_menu.dart';
import '../features/notifications/notification_settings.dart';
import '../features/notifications/presentation/new_notification_bar.dart';
import '../features/notifications/presentation/notification_inbox_screen.dart';
import '../features/onboarding/onboarding.dart';
import '../features/realtime/realtime_repository.dart';
import '../features/route_draft/application/route_draft_controller.dart';
import '../features/route_draft/domain/route_draft.dart';
import '../features/service_notice/data/notice_repository.dart';
import '../features/service_notice/presentation/notice_controller.dart';
import '../features/service_notice/presentation/service_notice_list_screen.dart';
import '../features/settings/presentation/app_settings_screen.dart';
import '../features/settings/presentation/service_info_screen.dart';
import '../features/stations/domain/station_models.dart';
import '../features/stations/domain/station_repositories.dart';
import '../features/stations/presentation/station_search_screen.dart';
import '../features/stations/presentation/station_detail_screen.dart';
import '../features/stations/presentation/station_timetable_screen.dart';
import '../features/support/presentation/inquiry_screen.dart';
import '../features/support/support_access.dart';
import '../features/support/presentation/support_access_screen.dart';
import '../features/train_search/domain/train_search_models.dart';
import '../features/train_search/presentation/train_search_screen.dart';
import '../mobile_error_reporter.dart';
import 'app_components.dart';
import 'network_map_screen.dart';

WidgetBuilder? _stationDetailBottomAdBuilder(AdRepository? repository) {
  if (repository == null) return null;
  return (_) => ActiveAdBanner(
    key: const Key('stationDetailBottomAdBanner'),
    repository: repository,
    placement: AdPlacement.stationDetailBottom,
  );
}

/// 역 검색 화면 지역 메뉴에 노선도가 아는 지역을 모두 담는다(#2419 리뷰
/// finding). 기본 목록 5개를 우선 유지하고, 맵에만 있는 지역 표시명이 있으면
/// 뒤에 이어붙인다(기본 목록에 없는 지역은 id도 표시명 그대로 쓴다).
List<EasySubwayRegionMenuItem> _stationSearchRegionsForMap(
  List<String> mapRegionLabels,
) {
  final knownLabels = defaultStationSearchRegions
      .map((item) => item.label)
      .toSet();
  final extras = <EasySubwayRegionMenuItem>[
    for (final label in mapRegionLabels)
      if (knownLabels.add(label))
        EasySubwayRegionMenuItem(id: label, label: label),
  ];
  return extras.isEmpty
      ? defaultStationSearchRegions
      : [...defaultStationSearchRegions, ...extras];
}

Future<String> Function(String stationId) journeyAlarmStationNameResolver(
  StationSearchRepository repository,
) {
  return (stationId) async {
    final station = await repository.getStationDetail(stationId);
    if (station.id != stationId) {
      throw StateError('station identity mismatch');
    }
    return station.nameKo;
  };
}

FacilityReportLocationLoader _facilityReportLocationLoader(
  CurrentLocationProvider provider,
) {
  return () async {
    final CurrentLocation location;
    try {
      location = await provider.currentLocation();
    } on CurrentLocationException catch (error) {
      throw FacilityReportLocationException(error.message);
    }
    return FacilityReportLocation(
      latitude: location.latitude,
      longitude: location.longitude,
    );
  };
}

class HomeScreen extends StatefulWidget {
  HomeScreen({
    required this.repository,
    required this.reportRepository,
    required this.journeyRepository,
    required this.journeyAttestor,
    required this.journeySessionProvider,
    required this.timetableRepository,
    required this.getOffAlarmController,
    this.transferGuideRepository,
    required this.favoriteRepository,
    required this.favoriteFacilityRepository,
    required this.favoriteRouteRepository,
    this.adRepository,
    required this.searchHistoryRepository,
    required this.networkMapRepository,
    required this.networkMapViewportRepository,
    required this.realtimeRepository,
    required this.notificationRepository,
    required this.notificationPermissionProvider,
    required this.locationProvider,
    required this.trainSearchRepository,
    required this.supportAccessInfo,
    required this.supportAccessLauncher,
    required this.userDataDeletionRepository,
    this.noticeRepository,
    required this.onUserDataDeleted,
    required this.onMobilityProfileChanged,
    required this.onViewPreferencesChanged,
    required this.recentRoutesFuture,
    this.viewPreferences = const OnboardingViewPreferences.defaults(),
    this.simpleViewEnabled = true,
    this.facilityReportDraftTargetStore,
    this.bundledDataPackStaleLabel,
    String? initialMobilityType,
    super.key,
  }) : initialMobilityType =
           initialMobilityType ??
           mobilityPresetRepresentativeMobilityType(MobilityPreset.standard);

  final StationSearchRepository repository;
  final FacilityReportRepository reportRepository;
  final JourneyRepository journeyRepository;
  final JourneyV3IntegrityAttestor journeyAttestor;
  final JourneySessionProvider journeySessionProvider;
  final StationTimetableRepository timetableRepository;
  final GetOffAlarmController? getOffAlarmController;
  final TransferGuideRepository? transferGuideRepository;
  final FavoriteStationRepository? favoriteRepository;
  final FavoriteFacilityRepository? favoriteFacilityRepository;
  final FavoriteRouteRepository? favoriteRouteRepository;
  final AdRepository? adRepository;
  final SearchHistoryRepository? searchHistoryRepository;
  final NetworkMapRepository networkMapRepository;
  final NetworkMapViewportRepository? networkMapViewportRepository;
  final RealtimeRepository realtimeRepository;
  final NotificationSettingsRepository? notificationRepository;
  final NotificationPermissionProvider? notificationPermissionProvider;
  final CurrentLocationProvider locationProvider;
  final TrainSearchRepository trainSearchRepository;
  final SupportAccessInfo supportAccessInfo;
  final SupportAccessLauncher supportAccessLauncher;
  final UserDataDeletionRepository? userDataDeletionRepository;
  final NoticeRepository? noticeRepository;
  final Future<void> Function(UserDataDeletionResult result)? onUserDataDeleted;
  final Future<void> Function(MobilityPreset preset)? onMobilityProfileChanged;
  final Future<void> Function(OnboardingViewPreferences preferences)
  onViewPreferencesChanged;
  final Future<List<FavoriteRoute>>? recentRoutesFuture;
  final String initialMobilityType;
  final OnboardingViewPreferences viewPreferences;
  final bool simpleViewEnabled;
  final FacilityReportDraftTargetStore? facilityReportDraftTargetStore;
  final String? bundledDataPackStaleLabel;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedTabIndex = 0;

  /// 설정 탭 뒤로가기용. 직전에 보던 탭(없으면 홈).
  int? _previousTabIndex;
  late String _mobilityType;
  late WalkingPace _walkingPace;
  String? _routeTabMobilityType;
  RouteTransportScope _routeTabTransportScope = RouteTransportScope.subway;
  late final RouteDraftController _routeDraftController;
  Future<List<FavoriteFacility>>? _favoriteFacilitiesFuture;
  late Future<bool> _hasNotificationItemsFuture;
  NoticeController? _noticeController;

  /// #1933 C: 출발·도착이 모두 채워진 draft 조합의 서명. 노선도 위 오버레이(지도 탭·
  /// 역 검색 어느 경로든)에서 둘 다 채워지면 별도 버튼 없이 결과 타임라인으로 자동
  /// 연결한다. 같은 조합으로는 한 번만 자동 전환하고, 사용자가 한쪽을 지우거나 바꿔
  /// 다시 완성하면 서명이 달라져 새로 전환한다.
  String? _autoRoutedDraftSignature;
  Timer? _autoRouteDebounce;

  // #2109 Fix: 풀페이지 검색(햄버거 메뉴 경유) 결과 탭으로 반환된 역. 노선도에
  // focus + 역 말풍선 + 해당 역 하단 패널을 요청하는 채널이다.
  StationSearchResult? _mapFocusStationRequest;

  /// 풀페이지 역 검색 ↔ 홈 노선도 지역 동기화용.
  final NetworkMapRegionBridge _mapRegionBridge = NetworkMapRegionBridge();

  /// #2419 Fix: 노선도의 현재 지역 표시명. 노선 탭이 draft(출발/도착) 역의
  /// 지역 폴백으로 써서 최근 경로 기록이 항상 스킵되던 결함을 고친다.
  String _currentRegionLabel = '수도권';

  @override
  void initState() {
    super.initState();
    _mobilityType = widget.initialMobilityType;
    final initialPreset =
        mobilityPresetFromRepresentativeMobilityType(
          widget.initialMobilityType,
        ) ??
        MobilityPreset.standard;
    _walkingPace = walkingPaceFromPreset(initialPreset);
    _routeDraftController = RouteDraftController();
    _routeDraftController.addListener(_handleRouteDraftChanged);
    final facilitiesFuture = _loadNotificationFacilities();
    _favoriteFacilitiesFuture = facilitiesFuture;
    _hasNotificationItemsFuture = _loadHasNotificationItems(facilitiesFuture);
    final noticeRepository = widget.noticeRepository;
    if (noticeRepository != null) {
      final controller = NoticeController(repository: noticeRepository);
      _noticeController = controller;
      // 앱 시작 시 최초 조회. 이후 조회는 포그라운드 복귀 트리거에서만 일어난다
      // (별도 폴링 주기를 신설하지 않는다).
      unawaited(controller.refresh());
      WidgetsBinding.instance.addObserver(this);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      unawaited(_noticeController?.refresh());
    }
  }

  @override
  void dispose() {
    if (_noticeController != null) {
      WidgetsBinding.instance.removeObserver(this);
      _noticeController!.dispose();
    }
    _autoRouteDebounce?.cancel();
    _routeDraftController.removeListener(_handleRouteDraftChanged);
    _routeDraftController.dispose();
    super.dispose();
  }

  /// draft가 바뀔 때마다 호출된다. 출발·도착이 모두 채워지면 결과 탭으로 자동
  /// 전환한다. 지도 탭·역 검색이 draft를 여러 번 갱신할 수 있으므로 짧게 debounce해
  /// 마지막 상태로만 전환하고, 같은 조합으로는 중복 전환하지 않는다.
  void _handleRouteDraftChanged() {
    final draft = _routeDraftController.draft;
    final origin = draft.origin;
    final destination = draft.destination;
    if (origin == null || destination == null) {
      // 한쪽이라도 비면 서명을 초기화해, 다시 완성했을 때 재전환되게 한다.
      _autoRoutedDraftSignature = null;
      _autoRouteDebounce?.cancel();
      return;
    }
    final waypoint = draft.waypoint;
    final signature = waypoint == null
        ? '${origin.id} ${destination.id}'
        : '${origin.id} ${waypoint.id} ${destination.id}';
    if (signature == _autoRoutedDraftSignature) {
      return;
    }
    _autoRoutedDraftSignature = signature;
    _autoRouteDebounce?.cancel();
    _autoRouteDebounce = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) {
        return;
      }
      // 이미 결과 탭이면 setState만으로도 화면이 최신 draft로 다시 빌드되며
      // JourneySearchScreen이 자동 검색을 이어간다.
      if (_selectedTabIndex != 2) {
        setState(() {
          _routeTabMobilityType = _mobilityType;
          _routeTabTransportScope = RouteTransportScope.subway;
          _selectTab(2);
        });
      } else {
        setState(() {});
      }
      // 자동 전환을 화면 낭독기에 알린다(포커스는 옮기지 않는다).
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          '출발과 도착이 정해져 경로 결과를 보여드려요.',
          Directionality.of(context),
        ),
      );
    });
  }

  @override
  void didUpdateWidget(HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_mobilityType == oldWidget.initialMobilityType &&
        widget.initialMobilityType != oldWidget.initialMobilityType) {
      _mobilityType = widget.initialMobilityType;
    }
    if (widget.favoriteFacilityRepository !=
        oldWidget.favoriteFacilityRepository) {
      final facilitiesFuture = _loadNotificationFacilities();
      _favoriteFacilitiesFuture = facilitiesFuture;
      _hasNotificationItemsFuture = _loadHasNotificationItems(facilitiesFuture);
    }
    if (widget.reportRepository != oldWidget.reportRepository ||
        widget.notificationRepository != oldWidget.notificationRepository) {
      if (widget.notificationRepository != oldWidget.notificationRepository) {
        _favoriteFacilitiesFuture = _loadNotificationFacilities();
      }
      _hasNotificationItemsFuture = _loadHasNotificationItems(
        _favoriteFacilitiesFuture,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.repository;
    final reportRepository = widget.reportRepository;
    final favoriteRepository = widget.favoriteRepository;
    final favoriteFacilityRepository = widget.favoriteFacilityRepository;
    final favoriteRouteRepository = widget.favoriteRouteRepository;
    final adRepository = widget.adRepository;
    final searchHistoryRepository = widget.searchHistoryRepository;
    final networkMapRepository = widget.networkMapRepository;
    final realtimeRepository = widget.realtimeRepository;
    final notificationRepository = widget.notificationRepository;
    final notificationPermissionProvider =
        widget.notificationPermissionProvider;
    final locationProvider = widget.locationProvider;
    final supportAccessInfo = widget.supportAccessInfo;
    final supportAccessLauncher = widget.supportAccessLauncher;
    final userDataDeletionRepository = widget.userDataDeletionRepository;
    final onUserDataDeleted = widget.onUserDataDeleted;
    final facilityReportDraftTargetStore =
        widget.facilityReportDraftTargetStore;
    final initialMobilityType = _mobilityType;
    final currentPreset =
        mobilityPresetFromRepresentativeMobilityType(_mobilityType) ??
        MobilityPreset.standard;
    void openInquiry() {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => InquiryScreen(
              accessInfo: supportAccessInfo,
              launcher: supportAccessLauncher,
            ),
          ),
        ),
      );
    }

    void openServiceInfo() {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (serviceInfoContext) => ServiceInfoScreen(
              accessInfo: supportAccessInfo,
              onOpenDataSourceAttribution: () {
                unawaited(
                  Navigator.of(serviceInfoContext).push(
                    MaterialPageRoute<void>(
                      builder: (_) => DataSourceAttributionScreen(
                        transferGuideRepository: widget.transferGuideRepository,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    }

    void openSupportAccess() {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SupportAccessScreen(
              accessInfo: supportAccessInfo,
              launcher: supportAccessLauncher,
              userDataDeletionAccessItem: userDataDeletionRepository == null
                  ? null
                  : UserDataDeletionAccessItem(
                      repository: userDataDeletionRepository,
                      onDeleted: onUserDataDeleted,
                    ),
              onOpenInquiry: openInquiry,
              onOpenServiceInfo: openServiceInfo,
            ),
          ),
        ),
      );
    }

    void openMyReports() {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                MyFacilityReportListScreen(repository: reportRepository),
          ),
        ),
      );
    }

    void openNotificationInbox() {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NotificationInboxScreen(
              favoriteFacilityRepository: favoriteFacilityRepository,
              reportRepository: reportRepository,
              notificationRepository: notificationRepository,
              notificationPermissionProvider: notificationPermissionProvider,
              onOpenReport: (FacilityReportResult report) {
                unawaited(
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          MyFacilityReportDetailScreen(report: report),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
    }

    // 경로 상세의 `시간표` 칩. 역 상세의 `전체 시간표`와 같은 화면을 연다.
    void showStationLookupFailure(String message) {
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }

    Future<void> openStationTimetable(String stationId) async {
      const lookupFailureMessage = '역 정보를 불러오지 못했어요.';
      final StationDetail detail;
      try {
        detail = await repository.getStationDetail(stationId);
      } on StationSearchException catch (error) {
        showStationLookupFailure(error.message);
        return;
      } catch (error, stackTrace) {
        reportMobileError(
          error,
          stackTrace,
          context: '경로 상세 시간표 역 조회 중 예외가 발생했습니다.',
        );
        showStationLookupFailure(lookupFailureMessage);
        return;
      }
      if (!context.mounted) return;
      if (detail.id != stationId) {
        showStationLookupFailure(lookupFailureMessage);
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StationTimetableScreen(
            stationId: detail.id,
            stationName: detail.nameKo,
            lines: detail.lines,
            repository: widget.timetableRepository,
          ),
        ),
      );
    }

    Future<void> openFacilityReport(FacilityReportTarget target) {
      return Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FacilityReportScreen(
            repository: reportRepository,
            locationLoader: _facilityReportLocationLoader(locationProvider),
            needsLocationPermissionRequest:
                locationProvider.needsLocationPermissionRequest,
            openLocationSettings: locationProvider.openLocationSettings,
            draftTargetStore: facilityReportDraftTargetStore,
            target: target,
          ),
        ),
      );
    }

    void openHomeTab() {
      if (_selectedTabIndex == 0) {
        return;
      }
      setState(() {
        _selectTab(0);
      });
    }

    void closeRouteTab() {
      _routeDraftController.clear();
      openHomeTab();
    }

    void openRouteTab([
      String? mobilityType,
      RouteTransportScope transportScope = RouteTransportScope.subway,
    ]) {
      final nextMobilityType = mobilityType ?? initialMobilityType;
      if (_selectedTabIndex == 2 &&
          _routeTabMobilityType == nextMobilityType &&
          _routeTabTransportScope == transportScope) {
        return;
      }
      setState(() {
        _routeTabMobilityType = nextMobilityType;
        _routeTabTransportScope = transportScope;
        _selectTab(2);
      });
    }

    void openMoreTab() {
      if (_selectedTabIndex == 4) {
        return;
      }
      setState(() {
        _selectTab(4);
      });
    }

    void openSavedTab() {
      if (favoriteRepository == null &&
          favoriteFacilityRepository == null &&
          favoriteRouteRepository == null) {
        openMoreTab();
        return;
      }
      if (_selectedTabIndex == 3) {
        return;
      }
      setState(() {
        _selectTab(3);
      });
    }

    void openPreviousTabOrHome() {
      final previous = _previousTabIndex;
      setState(() {
        if (previous != null && previous != _selectedTabIndex) {
          _selectedTabIndex = previous;
        } else {
          _selectedTabIndex = 0;
        }
      });
    }

    Future<void> refreshHomeState() async {
      final facilitiesFuture = _loadNotificationFacilities();
      final hasNotificationItemsFuture = _loadHasNotificationItems(
        facilitiesFuture,
      );
      setState(() {
        _favoriteFacilitiesFuture = facilitiesFuture;
        _hasNotificationItemsFuture = hasNotificationItemsFuture;
      });
      try {
        await Future.wait<void>([
          if (facilitiesFuture != null) facilitiesFuture.then((_) {}),
          hasNotificationItemsFuture.then((_) {}),
        ]);
      } catch (error, stackTrace) {
        (error, stackTrace);
        // FutureBuilder가 오류 상태를 표시하므로 refresh callback은 정상 종료한다.
      }
    }

    Future<void> openStationSearch(
      String regionLabel,
      List<String> mapRegionLabels,
    ) async {
      // 메뉴 역 검색: 결과 탭은 검색 화면이 상세를 push한다(목록 유지).
      // 노선도 부채는 홈 in-place 검색 전용이다.
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StationSearchScreen(
            repository: repository,
            reportRepository: reportRepository,
            favoriteRepository: favoriteRepository,
            bottomAdBuilder: _stationDetailBottomAdBuilder(adRepository),
            searchHistoryRepository: searchHistoryRepository,
            facilityReportDraftTargetStore: facilityReportDraftTargetStore,
            onOpenFacilityReport: openFacilityReport,
            realtimeRepository: realtimeRepository,
            timetableRepository: widget.timetableRepository,
            routeDraftController: _routeDraftController,
            regionLabel: regionLabel,
            regions: _stationSearchRegionsForMap(mapRegionLabels),
            onRegionChanged: _mapRegionBridge.selectRegion,
          ),
        ),
      );
      if (!context.mounted) {
        return;
      }
      await refreshHomeState();
    }

    // G4: 노선도 상단 오버레이의 출발/도착 칸 탭 → 기존 역 검색을 "칸 채우기" 모드로
    // 연다. 결과 한 번 탭 = 지도 탭과 같은 _routeDraftController로 수렴한 뒤 닫힌다.
    Future<void> openStationSearchForSlot(
      RouteDraftSlot slot,
      String regionLabel,
      List<String> mapRegionLabels,
    ) async {
      await Navigator.of(context).push(
        MaterialPageRoute<RouteDraftStation>(
          builder: (_) => StationSearchScreen(
            repository: repository,
            reportRepository: reportRepository,
            favoriteRepository: favoriteRepository,
            searchHistoryRepository: searchHistoryRepository,
            facilityReportDraftTargetStore: facilityReportDraftTargetStore,
            onOpenFacilityReport: openFacilityReport,
            realtimeRepository: realtimeRepository,
            timetableRepository: widget.timetableRepository,
            routeDraftController: _routeDraftController,
            pickSlot: slot,
            regionLabel: regionLabel,
            regions: _stationSearchRegionsForMap(mapRegionLabels),
            onRegionChanged: _mapRegionBridge.selectRegion,
          ),
        ),
      );
      if (!context.mounted) {
        return;
      }
      await refreshHomeState();
    }

    final noticeController = _noticeController;
    void openServiceNotices() {
      if (noticeController == null) {
        return;
      }
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                ServiceNoticeListScreen(controller: noticeController),
          ),
        ),
      );
    }

    void openTrainSearch() {
      unawaited(
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                TrainSearchScreen(repository: widget.trainSearchRepository),
          ),
        ),
      );
    }

    Widget rootTab(Widget child) {
      final staleLabel = widget.bundledDataPackStaleLabel;
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || _selectedTabIndex == 0) {
            return;
          }
          if (_selectedTabIndex == 2) {
            closeRouteTab();
            return;
          }
          // 설정 탭은 AppBar 뒤로가기와 같이 직전 탭(없으면 홈)으로 돌아간다.
          if (_selectedTabIndex == 4) {
            openPreviousTabOrHome();
            return;
          }
          openHomeTab();
        },
        child: staleLabel == null
            ? child
            : SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Material(
                      color: EasySubwayAccessibleColors.surface,
                      child: Semantics(
                        container: true,
                        liveRegion: true,
                        label: staleLabel,
                        child: Container(
                          key: const Key('bundledDataPackStaleBanner'),
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 5,
                          ),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: EasySubwayAccessibleColors.line,
                              ),
                            ),
                          ),
                          child: ExcludeSemantics(
                            child: Text(
                              staleLabel,
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: EasySubwayAccessibleColors.text,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: child),
                  ],
                ),
              ),
      );
    }

    if (_selectedTabIndex == 0) {
      return rootTab(
        NetworkMapScreen(
          repository: networkMapRepository,
          routeDraftController: _routeDraftController,
          regionBridge: _mapRegionBridge,
          onOpenStationSearch: (regionLabel, mapRegionLabels) =>
              unawaited(openStationSearch(regionLabel, mapRegionLabels)),
          onStationSearchClosed: () => unawaited(refreshHomeState()),
          onPickStationForSlot: (slot, regionLabel, mapRegionLabels) =>
              unawaited(
                openStationSearchForSlot(slot, regionLabel, mapRegionLabels),
              ),
          stationSearchRepository: repository,
          timetableRepository: widget.timetableRepository,
          reportRepository: reportRepository,
          favoriteRepository: favoriteRepository,
          adRepository: adRepository,
          searchHistoryRepository: searchHistoryRepository,
          facilityReportDraftTargetStore: facilityReportDraftTargetStore,
          onOpenFacilityReport: openFacilityReport,
          locationProvider: locationProvider,
          viewportRepository: widget.networkMapViewportRepository,
          realtimeRepository: widget.realtimeRepository,
          onOpenSavedItems: openSavedTab,
          onOpenTrainSearch: openTrainSearch,
          onOpenSettings: openMoreTab,
          onOpenNotificationInbox: openNotificationInbox,
          onOpenServiceNotices: noticeController == null
              ? null
              : openServiceNotices,
          disruptionBanner:
              (noticeController == null && notificationRepository == null)
              ? null
              : FutureBuilder<bool>(
                  future: _hasNotificationItemsFuture,
                  builder: (context, snapshot) {
                    return NewNotificationBar(
                      disruptionChanges: noticeController,
                      hasDisruption: noticeController == null
                          ? null
                          : () => noticeController.topDisruption != null,
                      hasNotificationItems: snapshot.data ?? false,
                      onOpenInbox: openNotificationInbox,
                    );
                  },
                ),
          focusStationRequest: _mapFocusStationRequest,
          onFocusStationRequestHandled: () =>
              setState(() => _mapFocusStationRequest = null),
          onRegionLabelChanged: (regionLabel) {
            if (regionLabel == _currentRegionLabel) {
              return;
            }
            setState(() => _currentRegionLabel = regionLabel);
          },
        ),
      );
    }

    if (_selectedTabIndex == 2) {
      return rootTab(
        JourneySearchScreen(
          repository: widget.journeyRepository,
          attestor: widget.journeyAttestor,
          sessionProvider: widget.journeySessionProvider,
          draft: _routeDraftController.draft,
          onSwapOriginDestination: _routeDraftController.swapOriginDestination,
          onClearWaypoint: _routeDraftController.clearWaypoint,
          mobilityType: _routeTabMobilityType ?? initialMobilityType,
          initialWalkingPace: _walkingPace,
          onShellBackToHome: closeRouteTab,
          getOffAlarmController: widget.getOffAlarmController,
          stationNameResolver: journeyAlarmStationNameResolver(repository),
          transferGuideRepository: widget.transferGuideRepository,
          onOpenStation: (stationId) => unawaited(
            showStationDetailSheet<void>(
              context: context,
              repository: repository,
              reportRepository: reportRepository,
              favoriteRepository: favoriteRepository,
              bottomAdBuilder: _stationDetailBottomAdBuilder(adRepository),
              realtimeRepository: realtimeRepository,
              timetableRepository: widget.timetableRepository,
              stationId: stationId,
              facilityReportDraftTargetStore: facilityReportDraftTargetStore,
              onOpenFacilityReport: openFacilityReport,
            ),
          ),
          onOpenStationTimetable: (stationId) =>
              unawaited(openStationTimetable(stationId)),
        ),
      );
    }

    if (_selectedTabIndex == 3) {
      return rootTab(
        FavoriteHomeScreen(
          favoriteRepository: favoriteRepository,
          favoriteFacilityRepository: favoriteFacilityRepository,
          favoriteRouteRepository: favoriteRouteRepository,
          onOpenStationDetail: (favorite) async {
            await showStationDetailSheet<void>(
              context: context,
              repository: repository,
              reportRepository: reportRepository,
              favoriteRepository: favoriteRepository,
              bottomAdBuilder: _stationDetailBottomAdBuilder(adRepository),
              realtimeRepository: realtimeRepository,
              timetableRepository: widget.timetableRepository,
              stationId: favorite.stationId,
              facilityReportDraftTargetStore: facilityReportDraftTargetStore,
              routeDraftController: _routeDraftController,
              onOpenFacilityReport: openFacilityReport,
              initiallyFavorite: true,
            );
          },
          onOpenFacilityReport: openFacilityReport,
          onOpenFavoriteRoute: (favorite) async {
            if (!favorite.canReSearch) {
              return;
            }
            _routeDraftController.clear();
            _routeDraftController.setOrigin(
              RouteDraftStation(
                id: favorite.originStationId,
                nameKo: favorite.originStationName,
              ),
            );
            _routeDraftController.setDestination(
              RouteDraftStation(
                id: favorite.destinationStationId,
                nameKo: favorite.destinationStationName,
              ),
            );
            Navigator.of(context).popUntil((route) => route.isFirst);
            openRouteTab(favorite.mobilityType);
          },
          onShellBack: openPreviousTabOrHome,
          onSearchStation: () {
            openHomeTab();
            unawaited(
              openStationSearch(_currentRegionLabel, const [
                '수도권',
                '광주',
                '대구',
                '대전',
                '부산',
              ]),
            );
          },
        ),
      );
    }

    if (_selectedTabIndex == 4) {
      return rootTab(
        AppSettingsScreen(
          currentPreset: currentPreset,
          initialWalkingPace: _walkingPace,
          viewPreferences: widget.viewPreferences,
          notificationRepository: notificationRepository,
          notificationPermissionProvider: notificationPermissionProvider,
          onViewPreferencesChanged: widget.onViewPreferencesChanged,
          onOpenMobilityProfile: _openMobilityProfile,
          onPresetChanged: _applyMobilityPreset,
          onWalkingPaceChanged: (pace) {
            setState(() {
              _walkingPace = pace;
            });
          },
          onOpenSupportAccess: openSupportAccess,
          onOpenInquiry: openInquiry,
          onOpenServiceInfo: openServiceInfo,
          onOpenMyReports: openMyReports,
          onShellBack: openPreviousTabOrHome,
        ),
      );
    }

    // 탭 셸(0~4)이 모든 경로를 처리하므로 여기까지 도달하지 않는다.
    return const SizedBox.shrink();
  }

  void _selectTab(int index) {
    if (index == _selectedTabIndex) {
      return;
    }
    _previousTabIndex = _selectedTabIndex;
    _selectedTabIndex = index;
  }

  Future<List<FavoriteFacility>>? _loadNotificationFacilities() {
    if (widget.notificationRepository == null) {
      return null;
    }
    return widget.favoriteFacilityRepository?.listFavoriteFacilities();
  }

  Future<bool> _loadHasNotificationItems(
    Future<List<FavoriteFacility>>? facilitiesFuture,
  ) async {
    if (widget.notificationRepository == null) {
      return false;
    }

    if (facilitiesFuture != null) {
      try {
        final facilities = await facilitiesFuture;
        if (facilities.any(isFacilityAlert)) {
          return true;
        }
      } catch (error, stackTrace) {
        reportMobileError(
          error,
          stackTrace,
          context: '홈 알림 시설 상태를 불러오는 중 예외가 발생했습니다.',
        );
      }
    }

    try {
      final reports = await widget.reportRepository.listMyReports();
      return reports.isNotEmpty;
    } catch (error, stackTrace) {
      reportMobileError(
        error,
        stackTrace,
        context: '홈 알림 제보 상태를 불러오는 중 예외가 발생했습니다.',
      );
    }
    return false;
  }

  Future<MobilityPreset?> _openMobilityProfile() async {
    final currentPreset =
        mobilityPresetFromRepresentativeMobilityType(_mobilityType) ??
        MobilityPreset.standard;
    final selectedPreset = await showMobilityPresetSheet(
      context,
      current: currentPreset,
    );
    if (!mounted || selectedPreset == null) {
      return null;
    }
    // 현재와 동일한 프리셋을 다시 선택하면 저장·토스트 없이 종료한다(불필요한
    // 저장 I/O와 "변경했습니다" 오해 토스트 방지, #1703).
    if (selectedPreset == currentPreset) {
      return null;
    }
    final success = await _applyMobilityPreset(selectedPreset);
    return success ? selectedPreset : null;
  }

  Future<bool> _applyMobilityPreset(MobilityPreset selectedPreset) async {
    final currentPreset =
        mobilityPresetFromRepresentativeMobilityType(_mobilityType) ??
        MobilityPreset.standard;
    if (selectedPreset == currentPreset) {
      return true;
    }
    final previousMobilityType = _mobilityType;
    final previousWalkingPace = _walkingPace;
    setState(() {
      _mobilityType = mobilityPresetRepresentativeMobilityType(selectedPreset);
      if (selectedPreset == MobilityPreset.slow) {
        _walkingPace = WalkingPace.slow;
      } else if (selectedPreset == MobilityPreset.standard &&
          _walkingPace == WalkingPace.slow) {
        _walkingPace = WalkingPace.standard;
      }
    });
    try {
      await widget.onMobilityProfileChanged?.call(selectedPreset);
    } catch (error, stackTrace) {
      reportMobileError(error, stackTrace, context: '이동 조건 저장 중 예외가 발생했습니다.');
      if (!mounted) {
        return false;
      }
      setState(() {
        _mobilityType = previousMobilityType;
        _walkingPace = previousWalkingPace;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('이동 조건을 저장하지 못했어요. 이전 조건으로 되돌렸어요.')),
      );
      return false;
    }
    if (!mounted) {
      return true;
    }
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${mobilityPresetDisplayName(selectedPreset)} 조건으로 변경했습니다',
        ),
      ),
    );
    return true;
  }
}

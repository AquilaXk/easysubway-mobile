import 'dart:async';

import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../design_tokens.dart';
import '../favorite_facility.dart';
import '../../../mobile_error_reporter.dart';
import '../domain/favorite_route.dart';
import '../../facility_report/domain/facility_report_target.dart';
import '../../stations/domain/station_models.dart';
import '../../stations/domain/station_repositories.dart';

String _stationNameWithSuffix(String name) {
  return name.endsWith('역') ? name : '$name역';
}

class FavoriteHomeScreen extends StatefulWidget {
  const FavoriteHomeScreen({
    required this.favoriteRepository,
    required this.favoriteFacilityRepository,
    required this.favoriteRouteRepository,
    required this.onOpenStationDetail,
    required this.onOpenFacilityReport,
    required this.onOpenFavoriteRoute,
    this.onShellBack,
    this.bottomNavigationBar,
    this.onSearchStation,
    super.key,
  });

  final FavoriteStationRepository? favoriteRepository;
  final FavoriteFacilityRepository? favoriteFacilityRepository;
  final FavoriteRouteRepository? favoriteRouteRepository;
  final Future<void> Function(FavoriteStation station) onOpenStationDetail;
  final Future<void> Function(FacilityReportTarget target) onOpenFacilityReport;
  final Future<void> Function(FavoriteRoute route) onOpenFavoriteRoute;

  /// 루트 탭으로 열린 즐겨찾기에서 Navigator.pop이 안 될 때 이전 탭(없으면 홈)으로 돌아간다.
  final VoidCallback? onShellBack;
  final Widget? bottomNavigationBar;
  final VoidCallback? onSearchStation;

  @override
  State<FavoriteHomeScreen> createState() => _FavoriteHomeScreenState();
}

class _FavoriteHomeScreenState extends State<FavoriteHomeScreen> {
  late Future<_FavoriteHomeData> _dataFuture;
  final Set<String> _removingFacilityIds = <String>{};

  @override
  void initState() {
    super.initState();
    _dataFuture = _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final appBarTheme = Theme.of(context).appBarTheme;
    final appBarBg = highContrast
        ? (appBarTheme.backgroundColor ??
              EasySubwayAccessibleColors.surfaceDefault)
        : EasySubwayAccessibleColors.primary;
    final appBarFg = highContrast
        ? (appBarTheme.foregroundColor ??
              EasySubwayAccessibleColors.highContrastText)
        : EasySubwayAccessibleColors.onPrimary;
    final appBarIconTheme = highContrast
        ? (appBarTheme.iconTheme ?? IconThemeData(color: appBarFg, size: 26))
        : const IconThemeData(
            color: EasySubwayAccessibleColors.onPrimary,
            size: 26,
          );
    final appBarActionsIconTheme = highContrast
        ? (appBarTheme.actionsIconTheme ??
              IconThemeData(color: appBarFg, size: 26))
        : const IconThemeData(
            color: EasySubwayAccessibleColors.onPrimary,
            size: 26,
          );
    final fallbackTitleStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
      fontSize: 21,
      fontWeight: EasySubwayFontWeight.emphasis,
      letterSpacing: -0.3,
    );
    final appBarTitleStyle =
        (appBarTheme.titleTextStyle ?? fallbackTitleStyle)?.copyWith(
          color: appBarFg,
        ) ??
        TextStyle(
          color: appBarFg,
          fontSize: 21,
          fontWeight: EasySubwayFontWeight.emphasis,
          letterSpacing: -0.3,
        );

    return Scaffold(
      key: const Key('favoriteHomeScreen'),
      backgroundColor: EasySubwayAccessibleColors.surface,
      appBar: AppBar(
        key: const Key('favoriteHomeAppBar'),
        title: Text('즐겨찾기', style: appBarTitleStyle),
        toolbarHeight: 60,
        backgroundColor: appBarBg,
        foregroundColor: appBarFg,
        iconTheme: appBarIconTheme,
        actionsIconTheme: appBarActionsIconTheme,
        titleTextStyle: appBarTitleStyle,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          key: const Key('favoriteHomeBackButton'),
          tooltip: '뒤로',
          onPressed: () {
            final navigator = Navigator.of(context);
            if (navigator.canPop()) {
              navigator.pop();
              return;
            }
            widget.onShellBack?.call();
          },
          style: IconButton.styleFrom(
            minimumSize: const Size.square(EasySubwayTouchTarget.general),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.zero,
          ),
          icon: AppSvgIcon.tabler(
            'arrow-left',
            size: 26,
            color: appBarIconTheme.color ?? appBarFg,
          ),
        ),
        flexibleSpace: Align(
          alignment: Alignment.bottomCenter,
          child: highContrast
              ? const SizedBox(
                  key: Key('favoriteHomeHeaderDivider'),
                  height: 1,
                  width: double.infinity,
                  child: ColoredBox(
                    color: EasySubwayAccessibleColors.highContrastText,
                  ),
                )
              : const EasySubwayHeaderDivider.mapChrome(
                  key: Key('favoriteHomeHeaderDivider'),
                ),
        ),
      ),
      bottomNavigationBar: widget.bottomNavigationBar,
      body: SafeArea(
        child: FutureBuilder<_FavoriteHomeData>(
          future: _dataFuture,
          builder: (context, snapshot) {
            final data = snapshot.data ?? const _FavoriteHomeData();
            final hasError = snapshot.hasError;
            return RefreshIndicator(
              onRefresh: () async {
                final next = _loadData();
                setState(() {
                  _dataFuture = next;
                });
                try {
                  await next;
                } catch (error, stackTrace) {
                  reportMobileError(
                    error,
                    stackTrace,
                    context: '즐겨찾기 새로고침 중 예외가 발생했습니다.',
                  );
                }
              },
              // 빈/오류 상태는 내 제보처럼 본문 전체 높이를 기준으로 Align 한다.
              // (ListView 자식에 짧은 SizedBox만 주면 같은 -0.55라도 더 위로 붙는다.)
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final viewportHeight = constraints.maxHeight;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 32),
                    children: [
                      if (snapshot.connectionState != ConnectionState.done)
                        const LinearProgressIndicator(minHeight: 3),
                      if (hasError)
                        SizedBox(
                          height: viewportHeight,
                          child: _FavoriteHomeErrorState(
                            onRetry: () {
                              setState(() {
                                _dataFuture = _loadData();
                              });
                            },
                          ),
                        )
                      else if (snapshot.connectionState ==
                              ConnectionState.done &&
                          data.isEmpty)
                        SizedBox(
                          height: viewportHeight,
                          child: _FavoriteHomeEmptyState(
                            onSearchStation: widget.onSearchStation,
                          ),
                        )
                      else ...[
                        // 카테고리 카드·개수 없이 저장한 항목을 바로 나열한다.
                        // ListView 자식은 헤더/행 단위로 펼쳐 IndexedSemantics가
                        // 행 라벨을 섹션 헤더에 합치지 않게 한다(#1569·#2436).
                        if (data.stations.isNotEmpty) ...[
                          const _FavoriteHomeSectionHeader(title: '역'),
                          for (
                            var index = 0;
                            index < data.stations.length;
                            index++
                          ) ...[
                            _FavoriteHomeStationRow(
                              station: data.stations[index],
                              onTap: widget.favoriteRepository == null
                                  ? null
                                  : () => _openStationDetailFromFavorite(
                                      data.stations[index],
                                    ),
                            ),
                            if (index < data.stations.length - 1)
                              const _FavoriteHomeRowDivider(),
                          ],
                        ],
                        if (data.routes.isNotEmpty) ...[
                          const _FavoriteHomeSectionHeader(title: '경로'),
                          for (
                            var index = 0;
                            index < data.routes.length;
                            index++
                          ) ...[
                            _FavoriteHomeRouteRow(
                              route: data.routes[index],
                              onTap: data.routes[index].canReSearch
                                  ? () => _openRouteSearchFromFavorite(
                                      data.routes[index],
                                    )
                                  : null,
                              onRemove: () =>
                                  _removeFavoriteRoute(data.routes[index]),
                            ),
                            if (index < data.routes.length - 1)
                              const _FavoriteHomeRowDivider(),
                          ],
                        ],
                        if (data.facilities.isNotEmpty) ...[
                          const _FavoriteHomeSectionHeader(title: '시설'),
                          for (
                            var index = 0;
                            index < data.facilities.length;
                            index++
                          ) ...[
                            _FavoriteHomeFacilityRow(
                              facility: data.facilities[index],
                              onReportTap: () =>
                                  _openFacilityReportFromFavorite(
                                    data.facilities[index],
                                  ),
                              onRemove:
                                  widget.favoriteFacilityRepository == null
                                  ? null
                                  : () => _removeFavoriteFacility(
                                      data.facilities[index],
                                    ),
                              isRemoving: _removingFacilityIds.contains(
                                data.facilities[index].facilityId,
                              ),
                            ),
                            if (index < data.facilities.length - 1)
                              const _FavoriteHomeRowDivider(),
                          ],
                        ],
                      ],
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Future<_FavoriteHomeData> _loadData() async {
    final stations =
        await widget.favoriteRepository?.listFavoriteStations() ??
        const <FavoriteStation>[];
    final facilities =
        await widget.favoriteFacilityRepository?.listFavoriteFacilities() ??
        const <FavoriteFacility>[];
    final routes =
        await widget.favoriteRouteRepository?.listFavoriteRoutes() ??
        const <FavoriteRoute>[];
    return _FavoriteHomeData(
      stations: stations,
      facilities: facilities,
      routes: routes,
    );
  }

  void _openRouteSearchFromFavorite(FavoriteRoute favorite) {
    unawaited(widget.onOpenFavoriteRoute(favorite));
  }

  Future<void> _removeFavoriteRoute(FavoriteRoute favorite) async {
    final repository = widget.favoriteRouteRepository;
    if (repository == null) {
      return;
    }
    try {
      await repository.removeFavoriteRoute(favorite.favoriteRouteId);
    } catch (error, stackTrace) {
      reportMobileError(error, stackTrace, context: '즐겨찾기 경로 삭제 중 예외가 발생했습니다.');
    }
    await _reloadFavoritesAfterReturn();
  }

  Future<void> _removeFavoriteFacility(FavoriteFacility favorite) async {
    final repository = widget.favoriteFacilityRepository;
    if (repository == null ||
        _removingFacilityIds.contains(favorite.facilityId)) {
      return;
    }
    setState(() {
      _removingFacilityIds.add(favorite.facilityId);
    });
    try {
      await repository.removeFavoriteFacility(favorite.facilityId);
    } catch (error, stackTrace) {
      reportMobileError(error, stackTrace, context: '즐겨찾기 시설 삭제 중 예외가 발생했습니다.');
    } finally {
      if (mounted) {
        setState(() {
          _removingFacilityIds.remove(favorite.facilityId);
        });
      } else {
        _removingFacilityIds.remove(favorite.facilityId);
      }
    }
    await _reloadFavoritesAfterReturn();
  }

  Future<void> _openStationDetailFromFavorite(FavoriteStation favorite) async {
    final repository = widget.favoriteRepository;
    if (repository == null) {
      return;
    }
    await widget.onOpenStationDetail(favorite);
    await _reloadFavoritesAfterReturn();
  }

  Future<void> _openFacilityReportFromFavorite(
    FavoriteFacility favorite,
  ) async {
    await widget.onOpenFacilityReport(
      FacilityReportTarget(
        stationId: favorite.stationId,
        stationName: favorite.stationNameKo,
        facilityId: favorite.facilityId,
        facilityName: favorite.name,
        facilityTypeLabel: favorite.typeLabel,
        facilityStatusLabel: favorite.statusLabel,
      ),
    );
    await _reloadFavoritesAfterReturn();
  }

  Future<void> _reloadFavoritesAfterReturn() async {
    if (!mounted) {
      return;
    }
    final next = _loadData();
    setState(() {
      _dataFuture = next;
    });
    try {
      await next;
    } catch (error, stackTrace) {
      reportMobileError(
        error,
        stackTrace,
        context: '즐겨찾기 화면 복귀 후 새로고침 중 예외가 발생했습니다.',
      );
    }
  }
}

class _FavoriteHomeData {
  const _FavoriteHomeData({
    this.stations = const [],
    this.facilities = const [],
    this.routes = const [],
  });

  final List<FavoriteStation> stations;
  final List<FavoriteFacility> facilities;
  final List<FavoriteRoute> routes;

  bool get isEmpty => stations.isEmpty && facilities.isEmpty && routes.isEmpty;
}

class _FavoriteHomeSectionHeader extends StatelessWidget {
  const _FavoriteHomeSectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ColoredBox(
      key: Key('favoriteHomeSectionHeader-$title'),
      color: EasySubwayAccessibleColors.scaffoldSurface,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: textTheme.bodyMedium?.copyWith(
                color: EasySubwayAccessibleColors.secondaryText,
                fontWeight: EasySubwayFontWeight.emphasis,
                height: 1.25,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoriteHomeRowDivider extends StatelessWidget {
  const _FavoriteHomeRowDivider();

  @override
  Widget build(BuildContext context) {
    return const Divider(
      height: 1,
      thickness: 1,
      indent: 20,
      endIndent: 20,
      color: EasySubwayAccessibleColors.line,
    );
  }
}

class _FavoriteHomeEmptyState extends StatelessWidget {
  const _FavoriteHomeEmptyState({this.onSearchStation});

  final VoidCallback? onSearchStation;

  // 역 검색 최근 검색 빈 상태와 동일 토큰(아이콘 56·글자 16·disclosure·정렬 -0.55).
  static const _iconSize = 56.0;
  static const _emptyTone = EasySubwayAccessibleColors.disclosure;

  @override
  Widget build(BuildContext context) {
    // 높이는 호출부가 viewport로 채운다. 내 제보처럼 Align만 둔다.
    return Align(
      alignment: const Alignment(0, -0.55),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppSvgIcon.tabler('star', size: _iconSize, color: _emptyTone),
            const SizedBox(height: EasySubwaySpacing.md),
            Text(
              '즐겨찾기한 항목이 없습니다.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: _emptyTone,
                height: 1.35,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: EasySubwaySpacing.lg),
            FilledButton.icon(
              key: const Key('favoriteHomeSearchStationButton'),
              onPressed: onSearchStation,
              icon: const AppSvgIcon.tabler('search', size: 20),
              label: const Text('지하철역 검색하러 가기'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteHomeErrorState extends StatelessWidget {
  const _FavoriteHomeErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Align(
      key: const Key('favoriteHomeErrorState'),
      alignment: const Alignment(0, -0.55),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '즐겨찾기를 불러오지 못했어요',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: EasySubwayAccessibleColors.text,
                fontWeight: EasySubwayFontWeight.emphasis,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '잠시 후 다시 불러와 주세요.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: EasySubwayAccessibleColors.mutedText,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('favoriteHomeRetryButton'),
              onPressed: onRetry,
              icon: const AppSvgIcon.tabler('refresh', size: 18),
              label: const Text('다시 시도'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoriteHomeStationRow extends StatelessWidget {
  const _FavoriteHomeStationRow({required this.station, required this.onTap});

  final FavoriteStation station;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final name = _stationNameWithSuffix(station.nameKo);
    final lineLabel = station.lineLabel;
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: lineLabel.isEmpty ? '즐겨찾기 역, $name' : '즐겨찾기 역, $name, $lineLabel',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          key: Key('favoriteHomeStationRow-${station.stationId}'),
          onTap: onTap,
          child: ColoredBox(
            color: EasySubwayAccessibleColors.surface,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: Row(
                children: [
                  const DecoratedBox(
                    decoration: ShapeDecoration(
                      color: EasySubwayAccessibleColors.surfaceBrandChrome,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(
                          Radius.circular(EasySubwayRadius.control),
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: AppSvgIcon.tabler(
                        'star-filled',
                        size: 18,
                        color: EasySubwayAccessibleColors.interactionPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: textTheme.bodyLarge?.copyWith(
                            color: EasySubwayAccessibleColors.text,
                            height: 1.25,
                          ),
                        ),
                        if (lineLabel.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            lineLabel,
                            style: textTheme.bodyMedium?.copyWith(
                              color: EasySubwayAccessibleColors.mutedText,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const AppSvgIcon.tabler(
                    'chevron-right',
                    size: 20,
                    color: EasySubwayAccessibleColors.disclosure,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FavoriteHomeRouteRow extends StatelessWidget {
  const _FavoriteHomeRouteRow({
    required this.route,
    required this.onTap,
    required this.onRemove,
  });

  final FavoriteRoute route;
  final VoidCallback? onTap;
  // 즐겨찾기 목록에서 바로 삭제할 수 있게 오른쪽 액션을 준다.
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final originName = _stationNameWithSuffix(route.originStationName);
    final destinationName = _stationNameWithSuffix(
      route.destinationStationName,
    );
    final detailParts = [
      if (route.lineLabel.trim().isNotEmpty) route.lineLabel.trim(),
      if (route.mobilityLabel.trim().isNotEmpty) route.mobilityLabel.trim(),
      if (route.needsResearch) route.statusLabel,
    ];
    final subtitle = detailParts.join(' · ');
    // 행 라벨과 삭제 버튼 라벨이 같은 정보량을 쓰도록 한 곳에서 만든다. 같은 역 쌍이라도
    // 노선이나 이동 유형이 다르면 삭제 버튼을 구분할 수 있다.
    final routeDescriptionParts = [
      '$originName에서 $destinationName까지',
      ...detailParts,
    ];
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      button: true,
      enabled: onTap != null,
      label: ['즐겨찾기 경로', ...routeDescriptionParts].join(', '),
      onTap: onTap,
      child: ColoredBox(
        color: EasySubwayAccessibleColors.surface,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              const DecoratedBox(
                decoration: ShapeDecoration(
                  color: EasySubwayAccessibleColors.surfaceSubtle,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(
                      Radius.circular(EasySubwayRadius.control),
                    ),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: AppSvgIcon.tabler(
                    'route',
                    size: 18,
                    color: EasySubwayAccessibleColors.interactionPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ExcludeSemantics(
                  child: InkWell(
                    onTap: onTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$originName → $destinationName',
                          style: textTheme.bodyLarge?.copyWith(
                            color: EasySubwayAccessibleColors.text,
                            height: 1.25,
                          ),
                        ),
                        if (subtitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: textTheme.bodyMedium?.copyWith(
                              color: EasySubwayAccessibleColors.mutedText,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Semantics(
                button: true,
                enabled: true,
                label: [...routeDescriptionParts, '즐겨찾기 경로 삭제'].join(', '),
                onTap: onRemove,
                child: ExcludeSemantics(
                  child: IconButton(
                    key: Key(
                      'favoriteRouteRemoveButton-${route.favoriteRouteId}',
                    ),
                    onPressed: onRemove,
                    tooltip: '즐겨찾기 경로 삭제',
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(
                        EasySubwayTouchTarget.general,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: EdgeInsets.zero,
                    ),
                    icon: const AppSvgIcon.tabler(
                      'trash',
                      size: 20,
                      color: EasySubwayAccessibleColors.mutedText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FavoriteHomeFacilityRow extends StatelessWidget {
  const _FavoriteHomeFacilityRow({
    required this.facility,
    required this.onReportTap,
    required this.onRemove,
    this.isRemoving = false,
  });

  final FavoriteFacility facility;
  final VoidCallback? onReportTap;
  final VoidCallback? onRemove;
  final bool isRemoving;

  static String _facilitySvgIconName(String type) {
    return switch (type) {
      'ELEVATOR' => 'elevator',
      'ESCALATOR' => 'escalator',
      'WHEELCHAIR_LIFT' => 'accessible',
      'RAMP' => 'wheelchair',
      'ACCESSIBLE_TOILET' || 'TOILET' => 'toilet-paper',
      'NURSING_ROOM' => 'baby-carriage',
      'CUSTOMER_CENTER' || 'STATION_OFFICE' => 'headset',
      _ => 'info-circle',
    };
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final highContrast = MediaQuery.highContrastOf(context);
    final scaledForStack = MediaQuery.textScalerOf(context).scale(16) >= 24;
    final reportButton = onReportTap == null
        ? null
        : Semantics(
            button: true,
            enabled: true,
            label: '${facility.displayName}, ${facility.stationLabel}, 시설 제보',
            onTap: onReportTap,
            child: ExcludeSemantics(
              child: TextButton(
                key: Key('favoriteFacilityReportButton-${facility.facilityId}'),
                onPressed: onReportTap,
                style: TextButton.styleFrom(
                  foregroundColor: highContrast
                      ? EasySubwayAccessibleColors.highContrastText
                      : EasySubwayAccessibleColors.interactionOnBrand,
                  minimumSize: const Size(
                    EasySubwayTouchTarget.iconOnly,
                    EasySubwayTouchTarget.iconOnly,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('시설 제보'),
              ),
            ),
          );
    final removeButton = onRemove == null
        ? null
        : Semantics(
            button: true,
            enabled: !isRemoving,
            label:
                '${facility.displayName}, ${facility.stationLabel}, 즐겨찾기 시설 삭제',
            onTap: isRemoving ? null : onRemove,
            child: ExcludeSemantics(
              child: IconButton(
                key: Key('favoriteFacilityRemoveButton-${facility.facilityId}'),
                onPressed: isRemoving ? null : onRemove,
                tooltip: '즐겨찾기 시설 삭제',
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(EasySubwayTouchTarget.general),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: EdgeInsets.zero,
                ),
                icon: AppSvgIcon.tabler(
                  'trash',
                  size: 20,
                  color: highContrast
                      ? EasySubwayAccessibleColors.highContrastText
                      : EasySubwayAccessibleColors.mutedText,
                ),
              ),
            ),
          );

    return Material(
      color: EasySubwayAccessibleColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final stackActions = scaledForStack || constraints.maxWidth < 310;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    DecoratedBox(
                      decoration: const ShapeDecoration(
                        color: EasySubwayAccessibleColors.surfaceSubtle,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(
                            Radius.circular(EasySubwayRadius.control),
                          ),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: AppSvgIcon.tabler(
                          _facilitySvgIconName(facility.type),
                          size: 18,
                          color: highContrast
                              ? EasySubwayAccessibleColors.highContrastText
                              : EasySubwayAccessibleColors.contentSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            facility.displayName,
                            style: textTheme.bodyLarge?.copyWith(
                              color: EasySubwayAccessibleColors.text,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            facility.stationLabel,
                            style: textTheme.bodyMedium?.copyWith(
                              color: highContrast
                                  ? EasySubwayAccessibleColors.highContrastText
                                  : EasySubwayAccessibleColors.mutedText,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!stackActions) ...[?reportButton, ?removeButton],
                  ],
                ),
                if (stackActions &&
                    (reportButton != null || removeButton != null)) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [?reportButton, ?removeButton],
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

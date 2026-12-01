// Anchored station action popover ported from:
// - Forui FPopover / FPortalArrowDecoration / FPopoverMenu (MIT License, https://github.com/duobaseio/forui)
// - flutter-shadcn-ui ShadPopover / ShadToggleGroup (MIT License, https://github.com/nank1ro/flutter-shadcn-ui)
// - Tabler Icons (MIT License, https://github.com/tabler/tabler-icons)

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../design_tokens.dart';
import '../../route_draft/domain/route_draft.dart';

/// 역 팝오버 1.0배 전체형 기준 크기.
const Size kStationPopoverDesignSize = Size(232, 150);

/// 말풍선 아래 꼬리 끝(기준 좌표). 누른 역 노드의 앵커점에 닿게 배치한다.
const Offset kStationPopoverTailTip = Offset(116, 150);

const double _arrowWidth = 16.0;
const double _arrowHeight = 8.0;
const double _arrowBaseRadius = 3.0;
const double _arrowTipRadius = 2.0;
const double _bubbleBorderWidth = 1.2;
const double _highContrastBorderWidth = 1.5;

const double _stackedMaxTextScale = 1.45;
const double _compactStackedMaxTextScale = 1.2;
const double _compactHorizontalMaxTextScale = 1.2;
const double _stackedMaxExpandedWidth = 304.0;
const double _compactStackedMaxWidth = 252.0;
const double _compactHorizontalMaxWidth = 300.0;

enum StationPopoverLayoutMode {
  /// 1.0배 및 여유 세로 공간에서의 표준 2단(역할 3열 + 하단 역 동작 바) 배치.
  stacked,

  /// 2.0배 큰 글씨 + 하단 패널 등 중간 높이 제약 시 중복 시각 헤더를 접고
  /// 2단(3열 + 하단 액션 바)과 48dp 터치 영역을 유지하는 배치.
  compactStacked,

  /// 극소 세로 공간(110dp 이하)에서 가로 폭을 넓혀 1행으로 48dp 터치 영역을 지키는 배치.
  compactHorizontal,

  /// 극단적 저높이(90dp 미만)에서 시각 헤더를 접고 48dp 터치 영역만 지키는 배치.
  ultraCompact,
}

class StationPopoverLayoutMetrics {
  const StationPopoverLayoutMetrics({
    required this.width,
    required this.height,
    required this.mode,
    required this.effectiveTextScale,
  });

  final double width;
  final double height;
  final StationPopoverLayoutMode mode;
  final double effectiveTextScale;
}

double _measureSingleLineHeight({
  required double fontSize,
  required double lineHeight,
  required double textScale,
  TextStyle? baseTextStyle,
  FontWeight fontWeight = EasySubwayFontWeight.emphasis,
}) {
  final style = (baseTextStyle ?? const TextStyle()).copyWith(
    fontSize: fontSize,
    fontWeight: fontWeight,
    height: lineHeight,
  );
  final painter = TextPainter(
    text: TextSpan(text: '강남역', style: style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(textScale),
    maxLines: 1,
  )..layout();
  final h = painter.height;
  painter.dispose();
  return h;
}

double _measureTwoLineHeight({
  required double fontSize,
  required double lineHeight,
  required double textScale,
  TextStyle? baseTextStyle,
}) {
  final style = (baseTextStyle ?? const TextStyle()).copyWith(
    fontSize: fontSize,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: lineHeight,
  );
  final painter = TextPainter(
    text: TextSpan(text: '전체\n시간표', style: style),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(textScale),
    maxLines: 2,
  )..layout();
  final h = painter.height;
  painter.dispose();
  return h;
}

/// 팝오버의 가용 폭·높이·글자 배율·표시 구성에 따른 정확한 크기와 레이아웃 모드를 계산한다.
/// 배치 정책([stationPopoverPlacement])과 위젯([StationPopoverMenu])이 같은 계산식을 공유한다.
StationPopoverLayoutMetrics stationPopoverLayoutMetrics({
  required double maxWidth,
  double? maxHeight,
  double textScale = 1.0,
  bool hasStationName = true,
  bool hasRealtime = true,
  bool hasTimetable = true,
  TextStyle? baseTextStyle,
}) {
  final safeMaxWidth = math.max(0.0, maxWidth);
  final clampedInputScale = textScale.isFinite && textScale > 0
      ? textScale
      : 1.0;
  final hasStationActions = hasRealtime || hasTimetable;

  final stackedScale = clampedInputScale.clamp(1.0, _stackedMaxTextScale);
  final stackedTargetWidth = clampedInputScale <= 1.0
      ? kStationPopoverDesignSize.width
      : math.min(
          _stackedMaxExpandedWidth,
          kStationPopoverDesignSize.width * (1.0 + (stackedScale - 1.0) * 0.7),
        );
  final stackedWidth = math.min(safeMaxWidth, stackedTargetWidth);

  final stackedHeaderTextH = hasStationName
      ? _measureSingleLineHeight(
          fontSize: 13.0,
          lineHeight: 1.2,
          textScale: stackedScale,
          baseTextStyle: baseTextStyle,
        )
      : 0.0;
  final stackedHeaderSectionH = hasStationName
      ? stackedHeaderTextH +
            14.0 +
            1.0 // 7 top + 7 bottom + divider
      : 0.0;

  final stackedRoleTextH = _measureSingleLineHeight(
    fontSize: 11.5,
    lineHeight: 1.15,
    textScale: stackedScale,
    baseTextStyle: baseTextStyle,
  );
  final stackedRoleIconSize = 16.0 * (1.0 + (stackedScale - 1.0) * 0.35);
  final stackedRoleTileH = math.max(
    EasySubwayTouchTarget.iconOnly,
    stackedRoleIconSize + 3.0 + stackedRoleTextH + 12.0,
  );
  final stackedRoleSectionH = stackedRoleTileH + 12.0; // outer vertical 6+6

  final stackedActionTextH = hasStationActions
      ? _measureSingleLineHeight(
          fontSize: 13.0,
          lineHeight: 1.15,
          textScale: stackedScale,
          baseTextStyle: baseTextStyle,
        )
      : 0.0;
  final stackedActionSectionH = hasStationActions
      ? 1.0 +
            math.max(EasySubwayTouchTarget.iconOnly, stackedActionTextH + 12.0)
      : 0.0;

  final stackedHeight =
      stackedHeaderSectionH +
      stackedRoleSectionH +
      stackedActionSectionH +
      _arrowHeight;

  final availableHeight = maxHeight;
  if (availableHeight == null || availableHeight >= stackedHeight - 0.5) {
    return StationPopoverLayoutMetrics(
      width: stackedWidth,
      height: stackedHeight,
      mode: StationPopoverLayoutMode.stacked,
      effectiveTextScale: stackedScale,
    );
  }

  // 중간 세로 제약(예: 2.0x 큰 글씨 + 하단 패널)에서 하단 액션 바가 있을 때는
  // 중복 역명 헤더만 접어 2단 구조와 충분한 버튼 폭을 유지한다.
  if (hasStationActions && hasStationName) {
    final compactStackedScale = clampedInputScale.clamp(
      1.0,
      _compactStackedMaxTextScale,
    );
    final compactStackedTargetWidth = clampedInputScale <= 1.0
        ? kStationPopoverDesignSize.width
        : math.min(
            _compactStackedMaxWidth,
            kStationPopoverDesignSize.width *
                (1.0 + (compactStackedScale - 1.0) * 0.5),
          );
    final compactStackedWidth = math.min(
      safeMaxWidth,
      compactStackedTargetWidth,
    );
    final compactStackedRoleTextH = _measureSingleLineHeight(
      fontSize: 11.5,
      lineHeight: 1.15,
      textScale: compactStackedScale,
      baseTextStyle: baseTextStyle,
    );
    final compactStackedRoleTileH = math.max(
      EasySubwayTouchTarget.iconOnly,
      16.0 + 2.0 + compactStackedRoleTextH + 8.0,
    );
    final compactStackedRoleSectionH = compactStackedRoleTileH + 8.0;
    final compactStackedActionTextH = _measureSingleLineHeight(
      fontSize: 13.0,
      lineHeight: 1.15,
      textScale: compactStackedScale,
      baseTextStyle: baseTextStyle,
    );
    final compactStackedActionSectionH =
        1.0 +
        math.max(
          EasySubwayTouchTarget.iconOnly,
          compactStackedActionTextH + 10.0,
        );
    final compactStackedHeight =
        compactStackedRoleSectionH +
        compactStackedActionSectionH +
        _arrowHeight;
    if (availableHeight >= compactStackedHeight - 0.5) {
      return StationPopoverLayoutMetrics(
        width: compactStackedWidth,
        height: compactStackedHeight,
        mode: StationPopoverLayoutMode.compactStacked,
        effectiveTextScale: compactStackedScale,
      );
    }
  }

  // 극소 세로 공간(예: 분할 화면)에서는 1행 가로 확장 모드로 전환해
  // 모든 버튼의 최소 48dp 터치 영역과 1.0x 이상 글자 가독성을 함께 지킨다.
  final compactScale = clampedInputScale.clamp(
    1.0,
    _compactHorizontalMaxTextScale,
  );
  final compactWidth = hasStationActions
      ? math.min(safeMaxWidth, _compactHorizontalMaxWidth)
      : stackedWidth;

  final compactHeaderTextH = hasStationName
      ? _measureSingleLineHeight(
          fontSize: 13.0,
          lineHeight: 1.2,
          textScale: compactScale,
          baseTextStyle: baseTextStyle,
        )
      : 0.0;
  final compactHeaderSectionH = hasStationName
      ? compactHeaderTextH +
            8.0 +
            1.0 // 4 top + 4 bottom + divider
      : 0.0;

  final compactTileTextH = hasStationActions
      ? _measureTwoLineHeight(
          fontSize: 11.5,
          lineHeight: 1.15,
          textScale: compactScale,
          baseTextStyle: baseTextStyle,
        )
      : _measureSingleLineHeight(
          fontSize: 11.5,
          lineHeight: 1.15,
          textScale: compactScale,
          baseTextStyle: baseTextStyle,
        );
  final compactTileH = math.max(
    EasySubwayTouchTarget.iconOnly,
    15.0 + 2.0 + compactTileTextH + 8.0,
  );
  final compactRowSectionH = compactTileH + 8.0; // outer vertical 4+4
  final compactWithHeaderH =
      compactHeaderSectionH + compactRowSectionH + _arrowHeight;

  if (availableHeight >= compactWithHeaderH - 0.5 || !hasStationName) {
    return StationPopoverLayoutMetrics(
      width: compactWidth,
      height: compactWithHeaderH,
      mode: StationPopoverLayoutMode.compactHorizontal,
      effectiveTextScale: compactScale,
    );
  }

  final ultraHeight = compactRowSectionH + _arrowHeight;
  return StationPopoverLayoutMetrics(
    width: compactWidth,
    height: ultraHeight,
    mode: StationPopoverLayoutMode.ultraCompact,
    effectiveTextScale: compactScale,
  );
}

class _RoleTileSpec {
  const _RoleTileSpec({
    required this.slot,
    required this.iconName,
    required this.idleLabel,
    required this.clearLabel,
    required this.idleVerb,
    required this.clearVerb,
    required this.idleIconInk,
    required this.selectedFill,
    required this.selectedInk,
    required this.selectedEdge,
  });

  final RouteDraftSlot slot;
  final String iconName;
  final String idleLabel;
  final String clearLabel;
  final String idleVerb;
  final String clearVerb;
  final Color idleIconInk;
  final Color selectedFill;
  final Color selectedInk;
  final Color selectedEdge;
}

const List<_RoleTileSpec> _roleSpecs = [
  _RoleTileSpec(
    slot: RouteDraftSlot.origin,
    iconName: 'map-pin',
    idleLabel: '출발',
    clearLabel: '출발 해제',
    idleVerb: '출발역으로 설정',
    clearVerb: '출발역 해제',
    idleIconInk: EasySubwayFanMenuColors.pinEdgeDeparture,
    selectedFill: EasySubwayFanMenuColors.departure,
    selectedInk: EasySubwayAccessibleColors.interactionOnPrimary,
    selectedEdge: EasySubwayFanMenuColors.pinEdgeDeparture,
  ),
  _RoleTileSpec(
    slot: RouteDraftSlot.waypoint,
    iconName: 'route',
    idleLabel: '경유',
    clearLabel: '경유 해제',
    idleVerb: '경유지로 추가',
    clearVerb: '경유지 해제',
    idleIconInk: EasySubwayAccessibleColors.statusWarningContent,
    selectedFill: EasySubwayFanMenuColors.waypoint,
    selectedInk: EasySubwayFanMenuColors.ink,
    selectedEdge: EasySubwayFanMenuColors.pinEdgeWaypoint,
  ),
  _RoleTileSpec(
    slot: RouteDraftSlot.destination,
    iconName: 'flag',
    idleLabel: '도착',
    clearLabel: '도착 해제',
    idleVerb: '도착역으로 설정',
    clearVerb: '도착역 해제',
    idleIconInk: EasySubwayFanMenuColors.pinEdgeArrival,
    selectedFill: EasySubwayFanMenuColors.arrival,
    selectedInk: EasySubwayAccessibleColors.interactionOnPrimary,
    selectedEdge: EasySubwayFanMenuColors.pinEdgeArrival,
  ),
];

/// 노선도에서 역을 누르면 그 역 바로 위에 뜨는 앵커드 액션 팝오버.
class StationPopoverMenu extends StatelessWidget {
  const StationPopoverMenu({
    required this.width,
    required this.selectedSlots,
    required this.disabledSlots,
    required this.onAction,
    required this.onClose,
    this.onRealtime,
    this.onTimetable,
    this.stationName,
    this.maxHeight,
    this.arrowCenterX,
    super.key,
  });

  final double width;
  final Set<RouteDraftSlot> selectedSlots;
  final Set<RouteDraftSlot> disabledSlots;
  final ValueChanged<RouteDraftSlot> onAction;
  final VoidCallback onClose;
  final VoidCallback? onRealtime;
  final VoidCallback? onTimetable;
  final String? stationName;
  final double? maxHeight;
  final double? arrowCenterX;

  static const _headerStyle = TextStyle(
    fontSize: 13.0,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: 1.2,
  );

  static const _slotLabelStyle = TextStyle(
    fontSize: 11.5,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: 1.15,
  );

  static const _actionLabelStyle = TextStyle(
    fontSize: 13.0,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: 1.15,
  );

  @override
  Widget build(BuildContext context) {
    final name = stationName?.trim() ?? '';
    final hasStationName = name.isNotEmpty;
    final realtime = onRealtime;
    final timetable = onTimetable;
    final hasStationActions = realtime != null || timetable != null;
    final highContrast = MediaQuery.highContrastOf(context);
    final rawTextScale = MediaQuery.textScalerOf(context).scale(1.0);
    final baseTextStyle = DefaultTextStyle.of(context).style;
    final metrics = stationPopoverLayoutMetrics(
      maxWidth: width,
      maxHeight: maxHeight,
      textScale: rawTextScale,
      hasStationName: hasStationName,
      hasRealtime: realtime != null,
      hasTimetable: timetable != null,
      baseTextStyle: baseTextStyle,
    );
    final mode = metrics.mode;
    final showVisualHeader =
        hasStationName &&
        mode != StationPopoverLayoutMode.compactStacked &&
        mode != StationPopoverLayoutMode.ultraCompact;
    final isCompactStacked = mode == StationPopoverLayoutMode.compactStacked;

    final borderColor = highContrast
        ? EasySubwayAccessibleColors.highContrastText
        : EasySubwayAccessibleColors.interactionSecondaryBorder;
    final borderWidth = highContrast
        ? _highContrastBorderWidth
        : _bubbleBorderWidth;
    final dividerColor = highContrast
        ? EasySubwayAccessibleColors.highContrastText
        : EasySubwayAccessibleColors.borderSubtle;
    final primaryInk = highContrast
        ? EasySubwayAccessibleColors.highContrastText
        : EasySubwayAccessibleColors.contentPrimary;

    final Widget cardContent;
    if (mode == StationPopoverLayoutMode.stacked || isCompactStacked) {
      final roleIconSize = isCompactStacked
          ? 16.0
          : 16.0 * (1.0 + (metrics.effectiveTextScale - 1.0) * 0.35);
      cardContent = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showVisualHeader) ...[
            _buildHeader(name, primaryInk, verticalPadding: 7),
            Divider(height: 1, thickness: 1, color: dividerColor),
          ],
          Padding(
            padding: EdgeInsets.all(isCompactStacked ? 4 : 6),
            child: Row(
              children: [
                for (var i = 0; i < _roleSpecs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: _buildRoleTile(
                      _roleSpecs[i],
                      highContrast: highContrast,
                      iconSize: roleIconSize,
                      compactMode: isCompactStacked,
                      allowTwoLines: false,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (hasStationActions) ...[
            Divider(height: 1, thickness: 1, color: dividerColor),
            _buildStationActionRow(
              realtime: realtime,
              timetable: timetable,
              dividerColor: dividerColor,
              primaryInk: primaryInk,
              highContrast: highContrast,
            ),
          ],
        ],
      );
    } else {
      cardContent = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showVisualHeader) ...[
            _buildHeader(name, primaryInk, verticalPadding: 4),
            Divider(height: 1, thickness: 1, color: dividerColor),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: _buildCompactHorizontalStrip(
              highContrast: highContrast,
              primaryInk: primaryInk,
              realtime: realtime,
              timetable: timetable,
            ),
          ),
        ],
      );
    }

    return Semantics(
      container: true,
      liveRegion: true,
      label: hasStationName ? '$name 메뉴' : null,
      onDismiss: onClose,
      child: SizedBox(
        width: width,
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(metrics.effectiveTextScale)),
          child: Material(
            type: MaterialType.transparency,
            elevation: 0,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    onTap: onClose,
                    child: const SizedBox.expand(),
                  ),
                ),
                ClipPath(
                  clipper: _ForuiPopoverClipper(arrowCenterX: arrowCenterX),
                  child: GestureDetector(
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    onTap: () {},
                    child: CustomPaint(
                      painter: _ForuiPopoverFillPainter(
                        fillColor: EasySubwayAccessibleColors.surfaceDefault,
                        arrowCenterX: arrowCenterX,
                      ),
                      foregroundPainter: _ForuiPopoverBorderPainter(
                        borderColor: borderColor,
                        borderWidth: borderWidth,
                        arrowCenterX: arrowCenterX,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: _arrowHeight),
                        child: ClipRRect(
                          borderRadius: const BorderRadius.all(
                            Radius.circular(EasySubwayRadius.card),
                          ),
                          child: cardContent,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    String name,
    Color primaryInk, {
    required double verticalPadding,
  }) {
    return ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: verticalPadding,
        ),
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: _headerStyle.copyWith(color: primaryInk),
        ),
      ),
    );
  }

  Widget _buildCompactHorizontalStrip({
    required bool highContrast,
    required Color primaryInk,
    required VoidCallback? realtime,
    required VoidCallback? timetable,
  }) {
    final items = <Widget>[
      for (final spec in _roleSpecs)
        Expanded(
          flex: 9,
          child: _buildRoleTile(
            spec,
            highContrast: highContrast,
            iconSize: 15.0,
            compactMode: true,
            allowTwoLines: true,
          ),
        ),
      if (realtime != null)
        Expanded(
          flex: 10,
          child: _buildCompactActionTile(
            iconName: 'clock',
            label: '실시간',
            onTap: realtime,
            highContrast: highContrast,
            primaryInk: primaryInk,
          ),
        ),
      if (timetable != null)
        Expanded(
          flex: 14,
          child: _buildCompactActionTile(
            iconName: 'calendar',
            label: '전체 시간표',
            onTap: timetable,
            highContrast: highContrast,
            primaryInk: primaryInk,
          ),
        ),
    ];

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            items[i],
          ],
        ],
      ),
    );
  }

  Widget _buildRoleTile(
    _RoleTileSpec spec, {
    required bool highContrast,
    required double iconSize,
    required bool compactMode,
    required bool allowTwoLines,
  }) {
    final selected = selectedSlots.contains(spec.slot);
    final disabled = disabledSlots.contains(spec.slot);
    final label = selected ? spec.clearLabel : spec.idleLabel;
    final spoken = selected ? spec.clearVerb : spec.idleVerb;
    final palette = _RoleTilePalette.resolve(
      spec,
      selected: selected,
      disabled: disabled,
      highContrast: highContrast,
    );

    final tileVisual = Material(
      color: palette.fillColor,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(
          Radius.circular(EasySubwayRadius.control),
        ),
        side: BorderSide(
          color: palette.borderColor,
          width: palette.borderWidth,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        onTap: disabled ? null : () => onAction(spec.slot),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: EasySubwayTouchTarget.iconOnly,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 2,
              vertical: compactMode ? 4 : 6,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppSvgIcon.tabler(
                  spec.iconName,
                  size: iconSize,
                  color: palette.iconColor,
                ),
                SizedBox(height: compactMode ? 2 : 3),
                _fittedLabel(
                  label,
                  style: _slotLabelStyle.copyWith(color: palette.textColor),
                  maxLines: allowTwoLines ? 2 : 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Semantics(
      button: true,
      enabled: !disabled,
      label: spoken,
      onTap: disabled ? null : () => onAction(spec.slot),
      excludeSemantics: true,
      child: disabled
          ? Opacity(
              opacity: EasySubwayFanMenuColors.disabledOpacity,
              child: tileVisual,
            )
          : tileVisual,
    );
  }

  Widget _buildCompactActionTile({
    required String iconName,
    required String label,
    required VoidCallback onTap,
    required bool highContrast,
    required Color primaryInk,
  }) {
    final borderColor = highContrast
        ? EasySubwayAccessibleColors.highContrastText
        : EasySubwayAccessibleColors.borderSubtle;
    final iconColor = highContrast
        ? EasySubwayAccessibleColors.highContrastText
        : EasySubwayAccessibleColors.interactionOnBrand;

    return Semantics(
      button: true,
      enabled: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: EasySubwayAccessibleColors.surfaceDefault,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(EasySubwayRadius.control),
          ),
          side: BorderSide(
            color: borderColor,
            width: highContrast ? _highContrastBorderWidth : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: EasySubwayTouchTarget.iconOnly,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppSvgIcon.tabler(iconName, size: 15, color: iconColor),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: _slotLabelStyle.copyWith(color: primaryInk),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStationActionRow({
    required VoidCallback? realtime,
    required VoidCallback? timetable,
    required Color dividerColor,
    required Color primaryInk,
    required bool highContrast,
  }) {
    return ColoredBox(
      color: EasySubwayAccessibleColors.surfaceDefault,
      child: IntrinsicHeight(
        child: Row(
          children: [
            if (realtime != null)
              Expanded(
                child: _buildStationAction(
                  iconName: 'clock',
                  label: '실시간',
                  onTap: realtime,
                  primaryInk: primaryInk,
                  highContrast: highContrast,
                ),
              ),
            if (realtime != null && timetable != null)
              VerticalDivider(
                width: 1,
                thickness: 1,
                indent: 10,
                endIndent: 10,
                color: dividerColor,
              ),
            if (timetable != null)
              Expanded(
                child: _buildStationAction(
                  iconName: 'calendar',
                  label: '전체 시간표',
                  onTap: timetable,
                  primaryInk: primaryInk,
                  highContrast: highContrast,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStationAction({
    required String iconName,
    required String label,
    required VoidCallback onTap,
    required Color primaryInk,
    required bool highContrast,
  }) {
    return Semantics(
      button: true,
      enabled: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        elevation: 0,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: EasySubwayTouchTarget.iconOnly,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: EasySubwaySpacing.xs,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppSvgIcon.tabler(
                    iconName,
                    size: 15,
                    color: highContrast
                        ? EasySubwayAccessibleColors.highContrastText
                        : EasySubwayAccessibleColors.interactionOnBrand,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: _fittedLabel(
                      label,
                      style: _actionLabelStyle.copyWith(color: primaryInk),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fittedLabel(
    String label, {
    required TextStyle style,
    int maxLines = 1,
  }) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        label,
        maxLines: maxLines,
        textAlign: TextAlign.center,
        style: style,
      ),
    );
  }
}

/// Builds a closed continuous path matching Forui's `FPortalArrowDecoration`
/// (MIT License): rounded card body merged seamlessly with a bottom
/// filleted arrow whose tip touches `(centerX, size.height)`.
Path _buildForuiArrowBubblePath(Size size, {double? arrowCenterX}) {
  final w = size.width;
  final b = math.max(0.0, size.height - _arrowHeight);
  final r = math.min(EasySubwayRadius.card, math.min(w, b) / 2);

  final half = _arrowWidth / 2;
  final h = _arrowHeight;
  final hyp = math.sqrt(half * half + h * h);

  final baseTangent = _arrowBaseRadius * h / (hyp + half);
  final minCenterX = r + half + baseTangent;
  final maxCenterX = w - r - half - baseTangent;
  final rawCenterX = arrowCenterX ?? (w / 2);
  final centerX = maxCenterX >= minCenterX
      ? rawCenterX.clamp(minCenterX, maxCenterX).toDouble()
      : w / 2;

  // Unit vector pointing down-right from base-left (-half, 0) to apex (0, h).
  final down = Offset(half / hyp, h / hyp);
  final apex = Offset(centerX, b + h);

  final tipTangent = _arrowTipRadius * h / half;
  final tipLeft = apex - down * tipTangent;
  final tipRight = Offset(2 * centerX - tipLeft.dx, tipLeft.dy);

  final baseLeft = Offset(centerX - half, b) + down * baseTangent;
  final baseRight = Offset(2 * centerX - baseLeft.dx, baseLeft.dy);

  final edgeLeftX = math.max(r, centerX - half - baseTangent);
  final edgeRightX = math.min(w - r, centerX + half + baseTangent);

  return Path()
    ..moveTo(r, 0)
    ..lineTo(w - r, 0)
    ..arcToPoint(Offset(w, r), radius: Radius.circular(r), clockwise: true)
    ..lineTo(w, b - r)
    ..arcToPoint(Offset(w - r, b), radius: Radius.circular(r), clockwise: true)
    ..lineTo(edgeRightX, b)
    ..arcToPoint(
      baseRight,
      radius: const Radius.circular(_arrowBaseRadius),
      clockwise: false,
    )
    ..lineTo(tipRight.dx, tipRight.dy)
    ..arcToPoint(
      tipLeft,
      radius: const Radius.circular(_arrowTipRadius),
      clockwise: true,
    )
    ..lineTo(baseLeft.dx, baseLeft.dy)
    ..arcToPoint(
      Offset(edgeLeftX, b),
      radius: const Radius.circular(_arrowBaseRadius),
      clockwise: false,
    )
    ..lineTo(r, b)
    ..arcToPoint(Offset(0, b - r), radius: Radius.circular(r), clockwise: true)
    ..lineTo(0, r)
    ..arcToPoint(Offset(r, 0), radius: Radius.circular(r), clockwise: true)
    ..close();
}

class _ForuiPopoverClipper extends CustomClipper<Path> {
  const _ForuiPopoverClipper({this.arrowCenterX});

  final double? arrowCenterX;

  @override
  Path getClip(Size size) =>
      _buildForuiArrowBubblePath(size, arrowCenterX: arrowCenterX);

  @override
  bool shouldReclip(_ForuiPopoverClipper oldClipper) =>
      oldClipper.arrowCenterX != arrowCenterX;
}

class _ForuiPopoverFillPainter extends CustomPainter {
  _ForuiPopoverFillPainter({required Color fillColor, this.arrowCenterX})
    : _fillPaint = Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill;

  final Paint _fillPaint;
  final double? arrowCenterX;
  Size? _cachedSize;
  double? _cachedArrowCenterX;
  Path? _cachedPath;

  Path _pathFor(Size size) {
    if (_cachedSize == size &&
        _cachedArrowCenterX == arrowCenterX &&
        _cachedPath != null) {
      return _cachedPath!;
    }
    _cachedSize = size;
    _cachedArrowCenterX = arrowCenterX;
    return _cachedPath = _buildForuiArrowBubblePath(
      size,
      arrowCenterX: arrowCenterX,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    canvas.drawPath(_pathFor(size), _fillPaint);
  }

  @override
  bool shouldRepaint(_ForuiPopoverFillPainter oldDelegate) =>
      oldDelegate._fillPaint.color != _fillPaint.color ||
      oldDelegate.arrowCenterX != arrowCenterX;
}

class _ForuiPopoverBorderPainter extends CustomPainter {
  _ForuiPopoverBorderPainter({
    required Color borderColor,
    required double borderWidth,
    this.arrowCenterX,
  }) : _strokePaint = Paint()
         ..color = borderColor
         ..style = PaintingStyle.stroke
         ..strokeWidth = borderWidth * 2;

  final Paint _strokePaint;
  final double? arrowCenterX;
  Size? _cachedSize;
  double? _cachedArrowCenterX;
  Path? _cachedPath;

  Path _pathFor(Size size) {
    if (_cachedSize == size &&
        _cachedArrowCenterX == arrowCenterX &&
        _cachedPath != null) {
      return _cachedPath!;
    }
    _cachedSize = size;
    _cachedArrowCenterX = arrowCenterX;
    return _cachedPath = _buildForuiArrowBubblePath(
      size,
      arrowCenterX: arrowCenterX,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final outline = _pathFor(size);
    // Clip to outline and stroke at 2x width for an exact inside-aligned
    // border (Forui FPortalArrowDecoration technique).
    canvas
      ..save()
      ..clipPath(outline)
      ..drawPath(outline, _strokePaint)
      ..restore();
  }

  @override
  bool shouldRepaint(_ForuiPopoverBorderPainter oldDelegate) =>
      oldDelegate._strokePaint.color != _strokePaint.color ||
      oldDelegate._strokePaint.strokeWidth != _strokePaint.strokeWidth ||
      oldDelegate.arrowCenterX != arrowCenterX;
}

class _RoleTilePalette {
  const _RoleTilePalette({
    required this.fillColor,
    required this.borderColor,
    required this.borderWidth,
    required this.textColor,
    required this.iconColor,
  });

  final Color fillColor;
  final Color borderColor;
  final double borderWidth;
  final Color textColor;
  final Color iconColor;

  factory _RoleTilePalette.resolve(
    _RoleTileSpec spec, {
    required bool selected,
    required bool disabled,
    required bool highContrast,
  }) {
    final borderWidth = highContrast
        ? _highContrastBorderWidth
        : (selected ? 1.2 : 1.0);
    if (disabled) {
      return _RoleTilePalette(
        fillColor: EasySubwayAccessibleColors.surfaceSubtle,
        borderColor: EasySubwayAccessibleColors.borderSubtle,
        borderWidth: borderWidth,
        textColor: EasySubwayAccessibleColors.contentMuted,
        iconColor: EasySubwayAccessibleColors.contentMuted,
      );
    }
    if (selected) {
      return _RoleTilePalette(
        fillColor: spec.selectedFill,
        borderColor: highContrast
            ? EasySubwayAccessibleColors.highContrastText
            : spec.selectedEdge,
        borderWidth: borderWidth,
        textColor: spec.selectedInk,
        iconColor: spec.selectedInk,
      );
    }
    return _RoleTilePalette(
      fillColor: highContrast
          ? EasySubwayAccessibleColors.surfaceDefault
          : EasySubwayAccessibleColors.surfaceSubtle,
      borderColor: highContrast
          ? EasySubwayAccessibleColors.highContrastText
          : EasySubwayAccessibleColors.borderSubtle,
      borderWidth: borderWidth,
      textColor: highContrast
          ? EasySubwayAccessibleColors.highContrastText
          : EasySubwayAccessibleColors.contentPrimary,
      iconColor: highContrast
          ? EasySubwayAccessibleColors.highContrastText
          : spec.idleIconInk,
    );
  }
}

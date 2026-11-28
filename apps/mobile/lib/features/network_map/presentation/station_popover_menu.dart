// Anchored station action popover ported from:
// - Forui FPopover / FPortalArrowDecoration / FPopoverMenu (MIT License, https://github.com/duobaseio/forui)
// - flutter-shadcn-ui ShadPopover / ShadToggleGroup (MIT License, https://github.com/nank1ro/flutter-shadcn-ui)
// - Tabler Icons (MIT License, https://github.com/tabler/tabler-icons)

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../core/ui/line_mark.dart';
import '../../../design_tokens.dart';
import '../../route_draft/domain/route_draft.dart';

/// 역 팝오버 설계 기준 크기. 뷰포트 폭이 좁으면 이 비율 그대로 줄어든다.
const Size kStationPopoverDesignSize = Size(232, 150);

/// 말풍선 아래 꼬리 끝(설계 좌표). 누른 역 노드의 앵커점에 닿게 배치한다.
const Offset kStationPopoverTailTip = Offset(116, 150);

const double _arrowWidth = 16.0;
const double _arrowHeight = 8.0;
const double _arrowBaseRadius = 3.0;
const double _arrowTipRadius = 2.0;
const double _bubbleBorderWidth = 1.2;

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

  static const _headerStyle = TextStyle(
    color: EasySubwayAccessibleColors.contentPrimary,
    fontSize: 13,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: 1.2,
  );

  static const _slotLabelStyle = TextStyle(
    fontSize: 11.5,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: 1.15,
  );

  static const _actionLabelStyle = TextStyle(
    color: EasySubwayAccessibleColors.contentPrimary,
    fontSize: 13,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: 1.15,
  );

  @override
  Widget build(BuildContext context) {
    const design = kStationPopoverDesignSize;
    final name = stationName?.trim() ?? '';
    final hasStationName = name.isNotEmpty;
    final realtime = onRealtime;
    final timetable = onTimetable;
    final hasStationActions = realtime != null || timetable != null;

    return Semantics(
      container: true,
      liveRegion: true,
      label: hasStationName ? '$name 메뉴' : null,
      onDismiss: onClose,
      child: SizedBox(
        width: width,
        height: width * design.height / design.width,
        child: FittedBox(
          child: SizedBox.fromSize(
            size: design,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: lineMarkFixedChromeMaxTextScale,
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
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: CustomPaint(
                        painter: _ForuiPopoverFillPainter(
                          fillColor: EasySubwayAccessibleColors.surfaceDefault,
                        ),
                        foregroundPainter: _ForuiPopoverBorderPainter(
                          borderColor: EasySubwayAccessibleColors
                              .interactionSecondaryBorder,
                          borderWidth: _bubbleBorderWidth,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: _arrowHeight),
                          child: ClipRRect(
                            borderRadius: const BorderRadius.all(
                              Radius.circular(EasySubwayRadius.card),
                            ),
                            child: GestureDetector(
                              excludeFromSemantics: true,
                              behavior: HitTestBehavior.opaque,
                              onTap: () {},
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (hasStationName) ...[
                                    ExcludeSemantics(
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          12,
                                          6,
                                          12,
                                          5,
                                        ),
                                        child: Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: _headerStyle,
                                        ),
                                      ),
                                    ),
                                    const Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: EasySubwayAccessibleColors
                                          .borderSubtle,
                                    ),
                                  ],
                                  Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Row(
                                      children: [
                                        for (
                                          var i = 0;
                                          i < _roleSpecs.length;
                                          i++
                                        ) ...[
                                          if (i > 0) const SizedBox(width: 5),
                                          Expanded(
                                            child: _buildRoleTile(
                                              _roleSpecs[i],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  if (hasStationActions) ...[
                                    const Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: EasySubwayAccessibleColors
                                          .borderSubtle,
                                    ),
                                    _buildStationActionRow(
                                      realtime: realtime,
                                      timetable: timetable,
                                    ),
                                  ],
                                ],
                              ),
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
        ),
      ),
    );
  }

  Widget _buildRoleTile(_RoleTileSpec spec) {
    final selected = selectedSlots.contains(spec.slot);
    final disabled = disabledSlots.contains(spec.slot);
    final label = selected ? spec.clearLabel : spec.idleLabel;
    final spoken = selected ? spec.clearVerb : spec.idleVerb;
    final fillColor = disabled
        ? EasySubwayAccessibleColors.surfaceDefault
        : selected
        ? spec.selectedFill
        : EasySubwayAccessibleColors.surfaceSubtle;
    final borderColor = disabled
        ? EasySubwayAccessibleColors.borderSubtle
        : selected
        ? spec.selectedEdge
        : EasySubwayAccessibleColors.borderSubtle;
    final textColor = disabled
        ? EasySubwayAccessibleColors.contentMuted
        : selected
        ? spec.selectedInk
        : EasySubwayAccessibleColors.contentPrimary;
    final iconColor = disabled
        ? EasySubwayAccessibleColors.contentMuted
        : selected
        ? spec.selectedInk
        : spec.idleIconInk;

    return Semantics(
      button: true,
      enabled: !disabled,
      label: spoken,
      onTap: disabled ? null : () => onAction(spec.slot),
      excludeSemantics: true,
      child: Material(
        color: fillColor,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(EasySubwayRadius.control),
          ),
          side: BorderSide(color: borderColor, width: selected ? 1.2 : 1.0),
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
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppSvgIcon.tabler(spec.iconName, size: 16, color: iconColor),
                  const SizedBox(height: 3),
                  _fittedLabel(
                    label,
                    style: _slotLabelStyle.copyWith(color: textColor),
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
                ),
              ),
            if (realtime != null && timetable != null)
              const VerticalDivider(
                width: 1,
                thickness: 1,
                indent: 10,
                endIndent: 10,
                color: EasySubwayAccessibleColors.borderSubtle,
              ),
            if (timetable != null)
              Expanded(
                child: _buildStationAction(
                  iconName: 'calendar',
                  label: '전체 시간표',
                  onTap: timetable,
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
                    color: EasySubwayAccessibleColors.interactionOnBrand,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: _fittedLabel(label, style: _actionLabelStyle),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _fittedLabel(String label, {required TextStyle style}) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(label, maxLines: 1, style: style),
    );
  }
}

/// Builds a closed continuous path matching Forui's `FPortalArrowDecoration`
/// (MIT License): rounded card body merged seamlessly with a bottom-center
/// filleted arrow whose tip touches `(size.width / 2, size.height)`.
Path _buildForuiArrowBubblePath(Size size) {
  final w = size.width;
  final b = math.max(0.0, size.height - _arrowHeight);
  final r = math.min(EasySubwayRadius.card, math.min(w, b) / 2);

  final centerX = w / 2;
  final half = _arrowWidth / 2;
  final h = _arrowHeight;
  final hyp = math.sqrt(half * half + h * h);

  // Unit vector pointing down-right from base-left (-half, 0) to apex (0, h).
  final down = Offset(half / hyp, h / hyp);
  final apex = Offset(centerX, b + h);

  final tipTangent = _arrowTipRadius * h / half;
  final tipLeft = apex - down * tipTangent;
  final tipRight = Offset(2 * centerX - tipLeft.dx, tipLeft.dy);

  final baseTangent = _arrowBaseRadius * h / (hyp + half);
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

class _ForuiPopoverFillPainter extends CustomPainter {
  _ForuiPopoverFillPainter({required Color fillColor})
    : _fillPaint = Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill;

  final Paint _fillPaint;
  Size? _cachedSize;
  Path? _cachedPath;

  Path _pathFor(Size size) {
    if (_cachedSize == size && _cachedPath != null) {
      return _cachedPath!;
    }
    _cachedSize = size;
    return _cachedPath = _buildForuiArrowBubblePath(size);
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
      oldDelegate._fillPaint.color != _fillPaint.color;
}

class _ForuiPopoverBorderPainter extends CustomPainter {
  _ForuiPopoverBorderPainter({
    required Color borderColor,
    required double borderWidth,
  }) : _strokePaint = Paint()
         ..color = borderColor
         ..style = PaintingStyle.stroke
         ..strokeWidth = borderWidth * 2;

  final Paint _strokePaint;
  Size? _cachedSize;
  Path? _cachedPath;

  Path _pathFor(Size size) {
    if (_cachedSize == size && _cachedPath != null) {
      return _cachedPath!;
    }
    _cachedSize = size;
    return _cachedPath = _buildForuiArrowBubblePath(size);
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
      oldDelegate._strokePaint.strokeWidth != _strokePaint.strokeWidth;
}

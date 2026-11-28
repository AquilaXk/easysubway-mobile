// Signature fan-shaped station action popover combining radial role arcs
// (departure / waypoint / arrival) with a central station hub, docked
// station-action row, and speech-bubble tail tip, using vendored Tabler Icons
// (MIT License).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../core/ui/line_mark.dart';
import '../../../design_tokens.dart';
import '../../route_draft/domain/route_draft.dart';

/// 부채꼴 역 메뉴 설계 기준 크기. 뷰포트 폭이 좁으면 이 비율 그대로 줄어든다.
const Size kStationPopoverDesignSize = Size(232, 168);

/// 말풍선 아래 꼬리 끝(설계 좌표). 누른 역 노드의 앵커점에 닿게 배치한다.
const Offset kStationPopoverTailTip = Offset(116, 168);

const Offset _fanPivot = Offset(116, 114);
const Offset _compactFanPivot = Offset(116, 126);
const double _outerFanRadius = 108.5;
const double _innerFanRadius = 53.5;
const double _outerBubbleRadius = 113;
const double _wedgeCornerRadius = 5.0;
const double _hubTop = 105;
const double _hubBottom = 152;
const double _hubLeft = 3.4;
const double _hubRight = 228.6;
const double _tailHalfBase = 12;
const double _hitBoxWidth = 54;
const double _hitBoxHeight = 50;

double _degToRad(double degrees) => degrees * (math.pi / 180.0);

Offset _polar(Offset center, double radius, double angleRad) => Offset(
  center.dx + radius * math.cos(angleRad),
  center.dy + radius * math.sin(angleRad),
);

class _FanSlotSpec {
  const _FanSlotSpec({
    required this.slot,
    required this.iconName,
    required this.idleLabel,
    required this.clearLabel,
    required this.idleVerb,
    required this.clearVerb,
    required this.startDeg,
    required this.sweepDeg,
    required this.idleFill,
    required this.idleInk,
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
  final double startDeg;
  final double sweepDeg;
  final Color idleFill;
  final Color idleInk;
  final Color idleIconInk;
  final Color selectedFill;
  final Color selectedInk;
  final Color selectedEdge;

  double get midRad => _degToRad(startDeg + sweepDeg / 2);

  Offset centerFor(Offset pivot) {
    const midRadius = 83.5;
    return _polar(pivot, midRadius, midRad);
  }

  Path buildWedgePath(Offset pivot) {
    final outerRect = Rect.fromCircle(center: pivot, radius: _outerFanRadius);
    final innerRect = Rect.fromCircle(center: pivot, radius: _innerFanRadius);
    final startRad = _degToRad(startDeg);
    final sweepRad = _degToRad(sweepDeg);
    final endRad = startRad + sweepRad;
    final outerInset = _wedgeCornerRadius / _outerFanRadius;
    final innerInset = _wedgeCornerRadius / _innerFanRadius;

    final pOutStart = _polar(pivot, _outerFanRadius, startRad);
    final pOutStartInset = _polar(
      pivot,
      _outerFanRadius,
      startRad + outerInset,
    );
    final pOutEnd = _polar(pivot, _outerFanRadius, endRad);
    final pOutEndInsetRad = _polar(
      pivot,
      _outerFanRadius - _wedgeCornerRadius,
      endRad,
    );
    final pInEnd = _polar(pivot, _innerFanRadius, endRad);
    final pInEndInset = _polar(pivot, _innerFanRadius, endRad - innerInset);
    final pInEndInsetRad = _polar(
      pivot,
      _innerFanRadius + _wedgeCornerRadius,
      endRad,
    );
    final pInStart = _polar(pivot, _innerFanRadius, startRad);
    final pInStartInsetRad = _polar(
      pivot,
      _innerFanRadius + _wedgeCornerRadius,
      startRad,
    );

    return Path()
      ..moveTo(pOutStartInset.dx, pOutStartInset.dy)
      ..arcTo(
        outerRect,
        startRad + outerInset,
        sweepRad - 2 * outerInset,
        false,
      )
      ..quadraticBezierTo(
        pOutEnd.dx,
        pOutEnd.dy,
        pOutEndInsetRad.dx,
        pOutEndInsetRad.dy,
      )
      ..lineTo(pInEndInsetRad.dx, pInEndInsetRad.dy)
      ..quadraticBezierTo(pInEnd.dx, pInEnd.dy, pInEndInset.dx, pInEndInset.dy)
      ..arcTo(
        innerRect,
        endRad - innerInset,
        -(sweepRad - 2 * innerInset),
        false,
      )
      ..quadraticBezierTo(
        pInStart.dx,
        pInStart.dy,
        pInStartInsetRad.dx,
        pInStartInsetRad.dy,
      )
      ..lineTo(
        _polar(pivot, _outerFanRadius - _wedgeCornerRadius, startRad).dx,
        _polar(pivot, _outerFanRadius - _wedgeCornerRadius, startRad).dy,
      )
      ..quadraticBezierTo(
        pOutStart.dx,
        pOutStart.dy,
        pOutStartInset.dx,
        pOutStartInset.dy,
      )
      ..close();
  }
}

const List<_FanSlotSpec> _fanSlots = [
  _FanSlotSpec(
    slot: RouteDraftSlot.origin,
    iconName: 'map-pin',
    idleLabel: '출발',
    clearLabel: '출발 해제',
    idleVerb: '출발역으로 설정',
    clearVerb: '출발역 해제',
    startDeg: -168,
    sweepDeg: 50,
    idleFill: EasySubwayAccessibleColors.statusInfoSurface,
    idleInk: EasySubwayFanMenuColors.pinEdgeDeparture,
    idleIconInk: EasySubwayFanMenuColors.pinEdgeDeparture,
    selectedFill: EasySubwayFanMenuColors.departure,
    selectedInk: EasySubwayAccessibleColors.interactionOnPrimary,
    selectedEdge: EasySubwayFanMenuColors.pinEdgeDeparture,
  ),
  _FanSlotSpec(
    slot: RouteDraftSlot.waypoint,
    iconName: 'route',
    idleLabel: '경유',
    clearLabel: '경유 해제',
    idleVerb: '경유지로 추가',
    clearVerb: '경유지 해제',
    startDeg: -115,
    sweepDeg: 50,
    idleFill: EasySubwayAccessibleColors.statusWarningSurface,
    idleInk: EasySubwayFanMenuColors.ink,
    idleIconInk: EasySubwayAccessibleColors.statusWarningContent,
    selectedFill: EasySubwayFanMenuColors.waypoint,
    selectedInk: EasySubwayFanMenuColors.ink,
    selectedEdge: EasySubwayFanMenuColors.pinEdgeWaypoint,
  ),
  _FanSlotSpec(
    slot: RouteDraftSlot.destination,
    iconName: 'flag',
    idleLabel: '도착',
    clearLabel: '도착 해제',
    idleVerb: '도착역으로 설정',
    clearVerb: '도착역 해제',
    startDeg: -62,
    sweepDeg: 50,
    idleFill: EasySubwayAccessibleColors.statusDangerSurface,
    idleInk: EasySubwayFanMenuColors.pinEdgeArrival,
    idleIconInk: EasySubwayFanMenuColors.pinEdgeArrival,
    selectedFill: EasySubwayFanMenuColors.arrival,
    selectedInk: EasySubwayAccessibleColors.interactionOnPrimary,
    selectedEdge: EasySubwayFanMenuColors.pinEdgeArrival,
  ),
];

Offset _pivotFor({required bool hasStationActions}) =>
    hasStationActions ? _fanPivot : _compactFanPivot;

void _appendSpeechTail(
  Path path, {
  required double bottomY,
  required double tailCx,
  required double tailTipY,
}) {
  final tailHeight = tailTipY - bottomY;
  path
    ..lineTo(tailCx + _tailHalfBase, bottomY)
    ..cubicTo(
      tailCx + _tailHalfBase * 0.52,
      bottomY,
      tailCx + 3.2,
      bottomY + tailHeight * 0.48,
      tailCx + 0.9,
      tailTipY - 1.1,
    )
    ..quadraticBezierTo(tailCx, tailTipY, tailCx - 0.9, tailTipY - 1.1)
    ..cubicTo(
      tailCx - 3.2,
      bottomY + tailHeight * 0.48,
      tailCx - _tailHalfBase * 0.52,
      bottomY,
      tailCx - _tailHalfBase,
      bottomY,
    );
}

Path _buildUnifiedBubblePath({required bool hasStationActions}) {
  final pivot = _pivotFor(hasStationActions: hasStationActions);
  final outerRect = Rect.fromCircle(center: pivot, radius: _outerBubbleRadius);
  final bgStartDeg = hasStationActions ? -175.0 : -173.0;
  final bgSweepDeg = hasStationActions ? 170.0 : 166.0;
  final startRad = _degToRad(bgStartDeg);
  final sweepRad = _degToRad(bgSweepDeg);
  final endRad = startRad + sweepRad;
  final leftShoulderX = pivot.dx + _outerBubbleRadius * math.cos(startRad);
  final leftShoulderY = pivot.dy + _outerBubbleRadius * math.sin(startRad);
  final rightShoulderX = pivot.dx + _outerBubbleRadius * math.cos(endRad);
  final rightShoulderY = pivot.dy + _outerBubbleRadius * math.sin(endRad);

  final tailCx = kStationPopoverTailTip.dx;
  final tailTipY = kStationPopoverTailTip.dy;
  const dockCornerR = 14.0;

  final path = Path()..arcTo(outerRect, startRad, sweepRad, true);

  if (hasStationActions) {
    path
      ..cubicTo(
        rightShoulderX + 0.1,
        rightShoulderY + 12,
        _hubRight,
        _hubBottom - 20,
        _hubRight,
        _hubBottom - dockCornerR,
      )
      ..quadraticBezierTo(
        _hubRight,
        _hubBottom,
        _hubRight - dockCornerR,
        _hubBottom,
      );
    _appendSpeechTail(
      path,
      bottomY: _hubBottom,
      tailCx: tailCx,
      tailTipY: tailTipY,
    );
    path
      ..lineTo(_hubLeft + dockCornerR, _hubBottom)
      ..quadraticBezierTo(
        _hubLeft,
        _hubBottom,
        _hubLeft,
        _hubBottom - dockCornerR,
      )
      ..cubicTo(
        _hubLeft,
        _hubBottom - 20,
        leftShoulderX - 0.1,
        leftShoulderY + 12,
        leftShoulderX,
        leftShoulderY,
      );
  } else {
    const compactBottom = 148.0;
    const shoulderTangentLead = 28.0;
    path.cubicTo(
      rightShoulderX - math.sin(endRad) * shoulderTangentLead,
      rightShoulderY + math.cos(endRad) * shoulderTangentLead,
      tailCx + _tailHalfBase + 44,
      compactBottom,
      tailCx + _tailHalfBase + 14,
      compactBottom,
    );
    _appendSpeechTail(
      path,
      bottomY: compactBottom,
      tailCx: tailCx,
      tailTipY: tailTipY,
    );
    path
      ..lineTo(tailCx - _tailHalfBase - 14, compactBottom)
      ..cubicTo(
        tailCx - _tailHalfBase - 44,
        compactBottom,
        leftShoulderX + math.sin(startRad) * shoulderTangentLead,
        leftShoulderY - math.cos(startRad) * shoulderTangentLead,
        leftShoulderX,
        leftShoulderY,
      );
  }
  return path..close();
}

/// 노선도에서 역을 누르면 그 역 바로 위에 뜨는 시그니쳐 부채꼴 액션 메뉴.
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

  static const _slotLabelStyle = TextStyle(
    fontSize: 11.5,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: 1.1,
  );

  static const _actionLabelStyle = TextStyle(
    color: EasySubwayAccessibleColors.contentPrimary,
    fontSize: 13.5,
    fontWeight: EasySubwayFontWeight.emphasis,
    height: 1.15,
  );

  @override
  Widget build(BuildContext context) {
    const design = kStationPopoverDesignSize;
    final name = stationName?.trim() ?? '';
    final hasStationName = name.isNotEmpty;
    final hasStationActions = onRealtime != null || onTimetable != null;
    final pivot = _pivotFor(hasStationActions: hasStationActions);
    final bubblePath = _buildUnifiedBubblePath(
      hasStationActions: hasStationActions,
    );
    final wedgePaths = [
      for (final spec in _fanSlots) spec.buildWedgePath(pivot),
    ];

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
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        excludeFromSemantics: true,
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) => _handleBackgroundTap(
                          details.localPosition,
                          bubblePath: bubblePath,
                          wedgePaths: wedgePaths,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _FanMenuPainter(
                            bubblePath: bubblePath,
                            wedgePaths: wedgePaths,
                            selectedSlots: selectedSlots,
                            disabledSlots: disabledSlots,
                            hasStationActions: hasStationActions,
                          ),
                        ),
                      ),
                    ),
                    for (final spec in _fanSlots)
                      _buildFanSlotButton(spec, pivot),
                    if (hasStationName)
                      Positioned(
                        left: pivot.dx - 46,
                        top: hasStationActions ? 76 : 96,
                        width: 92,
                        height: 24,
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: Center(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color:
                                      EasySubwayAccessibleColors.contentPrimary,
                                  fontSize: 13,
                                  fontWeight: EasySubwayFontWeight.emphasis,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (hasStationActions)
                      Positioned(
                        left: _hubLeft + 4,
                        top: _hubTop - 1,
                        width: _hubRight - _hubLeft - 8,
                        height: _hubBottom - _hubTop + 1,
                        child: _buildStationActionRow(),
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

  void _handleBackgroundTap(
    Offset localPosition, {
    required Path bubblePath,
    required List<Path> wedgePaths,
  }) {
    for (var i = 0; i < _fanSlots.length; i++) {
      if (wedgePaths[i].contains(localPosition)) {
        final slot = _fanSlots[i].slot;
        if (!disabledSlots.contains(slot)) {
          onAction(slot);
        }
        return;
      }
    }
    if (!bubblePath.contains(localPosition)) {
      onClose();
    }
  }

  Widget _buildFanSlotButton(_FanSlotSpec spec, Offset pivot) {
    final selected = selectedSlots.contains(spec.slot);
    final disabled = disabledSlots.contains(spec.slot);
    final label = selected ? spec.clearLabel : spec.idleLabel;
    final spoken = selected ? spec.clearVerb : spec.idleVerb;
    final textColor = disabled
        ? EasySubwayAccessibleColors.contentSecondary
        : selected
        ? spec.selectedInk
        : spec.idleInk;
    final iconColor = disabled
        ? EasySubwayAccessibleColors.contentSecondary
        : selected
        ? spec.selectedInk
        : spec.idleIconInk;
    final center = spec.centerFor(pivot);

    return Positioned(
      left: center.dx - _hitBoxWidth / 2,
      top: center.dy - _hitBoxHeight / 2,
      width: _hitBoxWidth,
      height: _hitBoxHeight,
      child: Semantics(
        button: true,
        enabled: !disabled,
        label: spoken,
        onTap: disabled ? null : () => onAction(spec.slot),
        excludeSemantics: true,
        child: InkWell(
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          hoverColor: Colors.transparent,
          customBorder: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(
              Radius.circular(EasySubwayRadius.control),
            ),
          ),
          onTap: disabled ? null : () => onAction(spec.slot),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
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

  Widget _buildStationActionRow() {
    return Row(
      children: [
        Expanded(
          child: _buildStationAction(
            iconName: 'clock',
            label: '실시간',
            onTap: onRealtime,
          ),
        ),
        const VerticalDivider(
          width: 1,
          thickness: 1,
          indent: 10,
          endIndent: 10,
          color: EasySubwayAccessibleColors.borderSubtle,
        ),
        Expanded(
          child: _buildStationAction(
            iconName: 'calendar',
            label: '전체 시간표',
            onTap: onTimetable,
          ),
        ),
      ],
    );
  }

  Widget _buildStationAction({
    required String iconName,
    required String label,
    required VoidCallback? onTap,
  }) {
    final enabled = onTap != null;
    final ink = enabled
        ? EasySubwayAccessibleColors.contentPrimary
        : EasySubwayAccessibleColors.contentSecondary;
    final iconInk = enabled
        ? EasySubwayAccessibleColors.interactionOnBrand
        : EasySubwayAccessibleColors.contentSecondary;

    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        borderRadius: const BorderRadius.all(
          Radius.circular(EasySubwayRadius.control - 2),
        ),
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: EasySubwaySpacing.xs,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppSvgIcon.tabler(iconName, size: 15, color: iconInk),
                const SizedBox(width: 4),
                Flexible(
                  child: _fittedLabel(
                    label,
                    style: _actionLabelStyle.copyWith(color: ink),
                  ),
                ),
              ],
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

class _FanMenuPainter extends CustomPainter {
  const _FanMenuPainter({
    required this.bubblePath,
    required this.wedgePaths,
    required this.selectedSlots,
    required this.disabledSlots,
    required this.hasStationActions,
  });

  final Path bubblePath;
  final List<Path> wedgePaths;
  final Set<RouteDraftSlot> selectedSlots;
  final Set<RouteDraftSlot> disabledSlots;
  final bool hasStationActions;

  @override
  void paint(Canvas canvas, Size size) {
    final bubbleFill = Paint()
      ..color = EasySubwayAccessibleColors.surfaceDefault
      ..style = PaintingStyle.fill;
    final bubbleStroke = Paint()
      ..color = EasySubwayAccessibleColors.interactionSecondaryBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    canvas.drawPath(bubblePath, bubbleFill);

    if (hasStationActions) {
      canvas.save();
      canvas.clipPath(bubblePath);
      canvas.drawRect(
        Rect.fromLTRB(
          0,
          _hubTop,
          kStationPopoverDesignSize.width,
          kStationPopoverDesignSize.height,
        ),
        Paint()
          ..color = EasySubwayAccessibleColors.surfaceSubtle
          ..style = PaintingStyle.fill,
      );
      canvas.drawLine(
        const Offset(0, _hubTop),
        Offset(kStationPopoverDesignSize.width, _hubTop),
        Paint()
          ..color = EasySubwayAccessibleColors.borderSubtle
          ..strokeWidth = 1.0,
      );
      canvas.restore();
    }

    canvas.drawPath(bubblePath, bubbleStroke);

    for (var i = 0; i < _fanSlots.length; i++) {
      final spec = _fanSlots[i];
      final path = wedgePaths[i];
      final disabled = disabledSlots.contains(spec.slot);
      final selected = selectedSlots.contains(spec.slot);

      final fillColor = disabled
          ? EasySubwayAccessibleColors.surfaceSubtle
          : selected
          ? spec.selectedFill
          : spec.idleFill;
      final strokeColor = disabled
          ? EasySubwayAccessibleColors.borderSubtle
          : selected
          ? spec.selectedEdge
          : EasySubwayAccessibleColors.borderSubtle;

      canvas.drawPath(
        path,
        Paint()
          ..color = fillColor
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = strokeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
    }
  }

  @override
  bool shouldRepaint(_FanMenuPainter oldDelegate) =>
      oldDelegate.selectedSlots != selectedSlots ||
      oldDelegate.disabledSlots != disabledSlots ||
      oldDelegate.hasStationActions != hasStationActions;
}

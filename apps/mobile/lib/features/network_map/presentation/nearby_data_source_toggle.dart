// EasySubway-native crisp segmented toggle aligned with Forui (MIT) and
// flutter-shadcn-ui (MIT) border-first tab primitives.

import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../design_tokens.dart';

/// 주변역 패널의 실시간/시간표 전환 세그먼트 토글.
///
/// 8dp(`EasySubwayRadius.control`) 각진 트랙 위에 선택 세그먼트를 연보라
/// 경계(`interactionSecondaryBorder`)와 짙은 잉크(`interactionOnBrand`)로
/// 강조한다. 기본 배율에서는 한 줄로 두고 큰 글씨(약 1.45배 이상)에서는
/// 세로 2행으로 접어 잘림과 겹침을 막는다.
class NearbyDataSourceToggle extends StatelessWidget {
  const NearbyDataSourceToggle({
    required this.isRealtime,
    required this.enabled,
    required this.onToggle,
    super.key,
  });

  static const _trackRadius = BorderRadius.all(
    Radius.circular(EasySubwayRadius.control),
  );
  static const _segmentRadius = BorderRadius.all(
    Radius.circular(EasySubwayRadius.control - 2),
  );

  final bool isRealtime;
  final bool enabled;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final neededWidth = _measureHorizontalWidth(scaler);
        final stackVertically =
            scaler.scale(13) >= 19 ||
            (constraints.hasBoundedWidth && constraints.maxWidth < neededWidth);

        if (stackVertically) {
          final column = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildStackedSegment(
                label: '실시간',
                iconName: 'clock',
                selected: isRealtime,
                showIcon: true,
              ),
              const SizedBox(height: 2),
              _buildStackedSegment(
                label: '시간표',
                iconName: 'calendar',
                selected: !isRealtime,
                showIcon: true,
              ),
            ],
          );
          return Semantics(
            key: const Key('networkMapNearbyDataSourceToggle'),
            container: true,
            child: Container(
              key: const Key('networkMapNearbyDataSourceToggleTrack'),
              width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
              decoration: const ShapeDecoration(
                color: EasySubwayAccessibleColors.surfaceSubtle,
                shape: RoundedRectangleBorder(
                  borderRadius: _trackRadius,
                  side: BorderSide(
                    color: EasySubwayAccessibleColors.borderSubtle,
                  ),
                ),
              ),
              padding: const EdgeInsets.all(2),
              child: constraints.hasBoundedWidth
                  ? column
                  : IntrinsicWidth(child: column),
            ),
          );
        }

        return ConstrainedBox(
          key: const Key('networkMapNearbyDataSourceToggle'),
          constraints: const BoxConstraints(
            minHeight: kMinInteractiveDimension,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                key: const Key('networkMapNearbyDataSourceToggleTrack'),
                decoration: const ShapeDecoration(
                  color: EasySubwayAccessibleColors.surfaceSubtle,
                  shape: RoundedRectangleBorder(
                    borderRadius: _trackRadius,
                    side: BorderSide(
                      color: EasySubwayAccessibleColors.borderSubtle,
                    ),
                  ),
                ),
                padding: const EdgeInsets.all(2),
                child: ExcludeSemantics(
                  child: IntrinsicWidth(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SegmentVisual(
                          segmentKey: const ValueKey(
                            'networkMapNearbyDataSourceToggleSegment-실시간',
                          ),
                          label: '실시간',
                          iconName: 'clock',
                          selected: isRealtime,
                          enabled: enabled,
                          showIcon: true,
                          radius: _segmentRadius,
                        ),
                        _SegmentVisual(
                          segmentKey: const ValueKey(
                            'networkMapNearbyDataSourceToggleSegment-시간표',
                          ),
                          label: '시간표',
                          iconName: 'calendar',
                          selected: !isRealtime,
                          enabled: enabled,
                          showIcon: true,
                          radius: _segmentRadius,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Row(
                  children: [
                    Expanded(
                      child: _buildHitTarget(
                        label: '실시간',
                        selected: isRealtime,
                      ),
                    ),
                    Expanded(
                      child: _buildHitTarget(
                        label: '시간표',
                        selected: !isRealtime,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static double _measureHorizontalWidth(TextScaler scaler) {
    const textStyle = TextStyle(
      fontSize: 13,
      fontWeight: EasySubwayFontWeight.emphasis,
      height: 1.2,
    );
    final iconSize = scaler.scale(14).clamp(14.0, 22.0);
    var total = 6.0; // outer border + track padding
    for (final label in const ['실시간', '시간표']) {
      final painter = TextPainter(
        text: const TextSpan(text: '', style: textStyle),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      );
      painter.text = TextSpan(text: label, style: textStyle);
      painter.layout();
      // segment horizontal padding (20) + icon + icon gap (4) + label
      total += painter.width + iconSize + 24.0;
      painter.dispose();
    }
    return total;
  }

  Widget _buildHitTarget({required String label, required bool selected}) {
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: selected ? '$label 선택됨' : '$label으로 전환',
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: enabled && !selected ? onToggle : null,
        child: const SizedBox.expand(),
      ),
    );
  }

  Widget _buildStackedSegment({
    required String label,
    required String iconName,
    required bool selected,
    required bool showIcon,
  }) {
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: selected ? '$label 선택됨' : '$label으로 전환',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled && !selected ? onToggle : null,
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: _SegmentVisual(
              segmentKey: ValueKey(
                'networkMapNearbyDataSourceToggleSegment-$label',
              ),
              label: label,
              iconName: iconName,
              selected: selected,
              enabled: enabled,
              showIcon: showIcon,
              radius: _segmentRadius,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
          ),
        ),
      ),
    );
  }
}

class _SegmentVisual extends StatelessWidget {
  const _SegmentVisual({
    required this.segmentKey,
    required this.label,
    required this.iconName,
    required this.selected,
    required this.enabled,
    required this.showIcon,
    required this.radius,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  });

  final Key segmentKey;
  final String label;
  final String iconName;
  final bool selected;
  final bool enabled;
  final bool showIcon;
  final BorderRadius radius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final active = selected && enabled;
    final foreground = !enabled
        ? EasySubwayAccessibleColors.mutedText
        : active
        ? EasySubwayAccessibleColors.interactionOnBrand
        : EasySubwayAccessibleColors.contentSecondary;

    return Container(
      key: segmentKey,
      padding: padding,
      decoration: ShapeDecoration(
        color: active
            ? EasySubwayAccessibleColors.surfaceDefault
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: active
              ? const BorderSide(
                  color: EasySubwayAccessibleColors.interactionSecondaryBorder,
                )
              : BorderSide.none,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (showIcon) ...[
            AppSvgIcon.tabler(
              iconName,
              size: MediaQuery.textScalerOf(
                context,
              ).scale(14).clamp(14.0, 22.0),
              color: foreground,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              color: foreground,
              fontSize: 13,
              fontWeight: active
                  ? EasySubwayFontWeight.emphasis
                  : EasySubwayFontWeight.regular,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

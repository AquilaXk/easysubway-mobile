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
    final stackVertically = scaler.scale(13) >= 19;

    if (stackVertically) {
      return Semantics(
        key: const Key('networkMapNearbyDataSourceToggle'),
        container: true,
        child: Container(
          key: const Key('networkMapNearbyDataSourceToggleTrack'),
          decoration: ShapeDecoration(
            color: EasySubwayAccessibleColors.surfaceSubtle,
            shape: RoundedRectangleBorder(
              borderRadius: _trackRadius,
              side: const BorderSide(
                color: EasySubwayAccessibleColors.borderSubtle,
              ),
            ),
          ),
          padding: const EdgeInsets.all(2),
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildStackedSegment(
                  label: '실시간',
                  iconName: 'clock',
                  selected: isRealtime,
                  showIcon: false,
                ),
                const SizedBox(height: 2),
                _buildStackedSegment(
                  label: '시간표',
                  iconName: 'calendar',
                  selected: !isRealtime,
                  showIcon: false,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ConstrainedBox(
      key: const Key('networkMapNearbyDataSourceToggle'),
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            key: const Key('networkMapNearbyDataSourceToggleTrack'),
            decoration: ShapeDecoration(
              color: EasySubwayAccessibleColors.surfaceSubtle,
              shape: RoundedRectangleBorder(
                borderRadius: _trackRadius,
                side: const BorderSide(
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
                  child: _buildHitTarget(label: '실시간', selected: isRealtime),
                ),
                Expanded(
                  child: _buildHitTarget(label: '시간표', selected: !isRealtime),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
            AppSvgIcon.tabler(iconName, size: 13, color: foreground),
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

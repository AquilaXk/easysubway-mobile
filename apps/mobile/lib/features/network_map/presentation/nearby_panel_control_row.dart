import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../design_tokens.dart';

/// 노선 바 아래 줄. 왼쪽에 실시간·시간표 토글, 오른쪽에
/// 실시간 수신 시각과 새로고침 버튼을 둔다. 시각([receivedAtLabel])과
/// 새로고침([onRefresh])은 실시간일 때만 넘어온다.
class NearbyPanelControlRow extends StatelessWidget {
  const NearbyPanelControlRow({
    required this.toggle,
    this.receivedAtLabel,
    this.onRefresh,
    super.key,
  });

  final Widget toggle;
  final ({String visible, String spoken})? receivedAtLabel;
  final VoidCallback? onRefresh;

  static const _timeStyle = TextStyle(
    color: EasySubwayAccessibleColors.contentSecondary,
    fontSize: 14,
    fontWeight: EasySubwayFontWeight.regular,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final time = receivedAtLabel;
    final refresh = onRefresh;
    final timeWidget = time == null
        ? null
        : Semantics(
            label: '${time.spoken} 기준',
            excludeSemantics: true,
            child: Text(
              time.visible,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.end,
              style: _timeStyle,
            ),
          );
    final refreshWidget = refresh == null
        ? null
        : IconButton.outlined(
            tooltip: '새로고침',
            onPressed: refresh,
            style: IconButton.styleFrom(
              minimumSize: const Size(
                kMinInteractiveDimension,
                kMinInteractiveDimension,
              ),
              backgroundColor: EasySubwayAccessibleColors.surfaceDefault,
              side: const BorderSide(
                color: EasySubwayAccessibleColors.borderSubtle,
              ),
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(
                  Radius.circular(EasySubwayRadius.control),
                ),
              ),
              splashFactory: NoSplash.splashFactory,
            ),
            icon: const AppSvgIcon.tabler(
              'refresh',
              size: 18,
              color: EasySubwayAccessibleColors.contentSecondary,
            ),
          );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: EasySubwaySpacing.lg),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isScaledUp = MediaQuery.textScalerOf(context).scale(14) >= 22;
          if (!isScaledUp) {
            return Row(
              children: [
                toggle,
                if (timeWidget != null)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(
                        right: EasySubwaySpacing.sm,
                      ),
                      child: timeWidget,
                    ),
                  )
                else
                  const Spacer(),
                ?refreshWidget,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: toggle),
                  if (refreshWidget != null) ...[
                    const SizedBox(width: EasySubwaySpacing.sm),
                    refreshWidget,
                  ],
                ],
              ),
              if (timeWidget != null)
                Padding(
                  padding: const EdgeInsets.only(top: EasySubwaySpacing.xs),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: timeWidget,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

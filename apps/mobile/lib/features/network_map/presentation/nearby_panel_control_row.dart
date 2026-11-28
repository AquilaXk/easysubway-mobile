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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: EasySubwaySpacing.lg),
      child: Row(
        children: [
          toggle,
          Expanded(
            child: time == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(right: EasySubwaySpacing.sm),
                    child: Semantics(
                      label: '${time.spoken} 기준',
                      excludeSemantics: true,
                      child: Text(
                        time.visible,
                        textAlign: TextAlign.end,
                        style: _timeStyle,
                      ),
                    ),
                  ),
          ),
          if (refresh != null)
            IconButton.outlined(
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
            ),
        ],
      ),
    );
  }
}

// Ported/adapted from flutter-shadcn-ui ShadBadge (MIT License, https://github.com/nank1ro/flutter-shadcn-ui).
import 'package:flutter/widgets.dart';

import '../../accessible_design.dart';
import '../../design_tokens.dart';
import 'app_svg_icon.dart';

/// 상태·우선순위·환승 정보를 간결하게 표시하는 시맨틱 배지.
class SubwayBadge extends StatelessWidget {
  const SubwayBadge({
    super.key,
    required this.label,
    this.iconName,
    this.backgroundColor = EasySubwayAccessibleColors.surfaceSubtle,
    this.foregroundColor = EasySubwayAccessibleColors.contentSecondary,
    this.borderColor = EasySubwayAccessibleColors.borderSubtle,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    this.fontSize = 12,
    this.iconSize = 14,
  });

  const SubwayBadge.primary({
    super.key,
    required this.label,
    this.iconName,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    this.fontSize = 12,
    this.iconSize = 14,
  }) : backgroundColor = EasySubwayAccessibleColors.surfaceBrandChrome,
       foregroundColor = EasySubwayAccessibleColors.interactionPrimary,
       borderColor = EasySubwayAccessibleColors.interactionSecondaryBorder;

  const SubwayBadge.good({
    super.key,
    required this.label,
    this.iconName,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    this.fontSize = 12,
    this.iconSize = 14,
  }) : backgroundColor = EasySubwayAccessibleColors.statusSuccessSurface,
       foregroundColor = EasySubwayAccessibleColors.statusSuccessContent,
       borderColor = EasySubwayAccessibleColors.borderSubtle;

  const SubwayBadge.warn({
    super.key,
    required this.label,
    this.iconName,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    this.fontSize = 12,
    this.iconSize = 14,
  }) : backgroundColor = EasySubwayAccessibleColors.statusWarningSurface,
       foregroundColor = EasySubwayAccessibleColors.statusWarningContent,
       borderColor = EasySubwayAccessibleColors.borderSubtle;

  const SubwayBadge.danger({
    super.key,
    required this.label,
    this.iconName,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    this.fontSize = 12,
    this.iconSize = 14,
  }) : backgroundColor = EasySubwayAccessibleColors.statusDangerSurface,
       foregroundColor = EasySubwayAccessibleColors.statusDangerContent,
       borderColor = EasySubwayAccessibleColors.borderSubtle;

  final String label;
  final String? iconName;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(EasySubwayRadius.control),
          ),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      child: Padding(
        padding: padding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconName != null) ...[
              AppSvgIcon.tabler(
                iconName!,
                size: iconSize,
                color: foregroundColor,
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: EasySubwayFontWeight.emphasis,
                  color: foregroundColor,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

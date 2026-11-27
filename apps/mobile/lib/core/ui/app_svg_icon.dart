// Adapted from Tabler Icons (MIT License, https://github.com/tabler/tabler-icons v3.53.0).
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../accessible_design.dart';

/// Vendored @tabler/icons SVG 자산을 시맨틱 색 토큰과 함께 렌더하는 공용 아이콘 위젯.
class AppSvgIcon extends StatelessWidget {
  const AppSvgIcon(
    this.assetPath, {
    super.key,
    this.size = 20,
    this.color,
    this.semanticLabel,
  });

  const AppSvgIcon.tabler(
    String name, {
    super.key,
    this.size = 20,
    this.color,
    this.semanticLabel,
  }) : assetPath = 'assets/icons/tabler/$name.svg';

  final String assetPath;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final resolvedColor =
        color ??
        IconTheme.of(context).color ??
        EasySubwayAccessibleColors.contentPrimary;
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(resolvedColor, BlendMode.srcIn),
      semanticsLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
  }
}

import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';

class StationDetailInfoRow extends StatelessWidget {
  const StationDetailInfoRow({
    this.icon,
    this.svgIconName,
    required this.text,
    super.key,
  }) : assert(icon != null || svgIconName != null);

  final IconData? icon;
  final String? svgIconName;
  final String text;

  @override
  Widget build(BuildContext context) {
    final leading = svgIconName != null
        ? AppSvgIcon.tabler(
            svgIconName!,
            size: 20,
            color: EasySubwayAccessibleColors.primary,
          )
        : Icon(icon, size: 22, color: EasySubwayAccessibleColors.primary);
    return Row(
      children: [
        leading,
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: EasySubwayAccessibleColors.secondaryText,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

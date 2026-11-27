// Ported/adapted from Forui FTileGroup & FTile (MIT License, https://github.com/duobaseio/forui).
import 'package:flutter/material.dart';

import '../../accessible_design.dart';
import '../../design_tokens.dart';
import 'app_svg_icon.dart';

/// 관련 작업·설정·정보 항목을 1px 테두리와 내부 구분선으로 묶는 그룹 타일.
class SubwayTileGroup extends StatelessWidget {
  const SubwayTileGroup({super.key, this.header, required this.children});

  final String? header;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (header != null)
          Padding(
            padding: const EdgeInsets.only(bottom: EasySubwaySpacing.sm),
            child: Text(
              header!,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: EasySubwayFontWeight.emphasis,
                color: EasySubwayAccessibleColors.contentSecondary,
              ),
            ),
          ),
        Material(
          color: EasySubwayAccessibleColors.surfaceDefault,
          elevation: 0,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(
              Radius.circular(EasySubwayRadius.card),
            ),
            side: BorderSide(
              color: EasySubwayAccessibleColors.borderSubtle,
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0)
                  const Divider(
                    height: 1,
                    thickness: 1,
                    indent: EasySubwaySpacing.lg,
                    endIndent: EasySubwaySpacing.lg,
                    color: EasySubwayAccessibleColors.borderSubtle,
                  ),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// [SubwayTileGroup] 내부의 단일 터치 가능/표시용 타일 행.
class SubwayTile extends StatelessWidget {
  const SubwayTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIconName,
    this.leadingColor,
    this.leadingSurfaceColor,
    this.trailing,
    this.onTap,
    this.showChevron = true,
  });

  final String title;
  final String? subtitle;
  final String? leadingIconName;
  final Color? leadingColor;
  final Color? leadingSurfaceColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final isScaledUp = MediaQuery.textScalerOf(context).scale(15) > 22;
    final horizontalPadding = isScaledUp
        ? EasySubwaySpacing.md
        : EasySubwaySpacing.lg;
    final badgePadding = isScaledUp ? 6.0 : 8.0;
    final leadingGap = isScaledUp ? EasySubwaySpacing.sm : EasySubwaySpacing.md;
    final rowContent = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: EasySubwaySpacing.md,
        ),
        child: Row(
          children: [
            if (leadingIconName != null) ...[
              DecoratedBox(
                decoration: ShapeDecoration(
                  color:
                      leadingSurfaceColor ??
                      EasySubwayAccessibleColors.surfaceSubtle,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(
                      Radius.circular(EasySubwayRadius.control),
                    ),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.all(badgePadding),
                  child: AppSvgIcon.tabler(
                    leadingIconName!,
                    size: 18,
                    color:
                        leadingColor ??
                        EasySubwayAccessibleColors.interactionPrimary,
                  ),
                ),
              ),
              SizedBox(width: leadingGap),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: EasySubwayFontWeight.emphasis,
                      color: EasySubwayAccessibleColors.contentPrimary,
                      height: 1.3,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: EasySubwayFontWeight.regular,
                        color: EasySubwayAccessibleColors.contentSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: EasySubwaySpacing.sm),
              trailing!,
            ] else if (onTap != null && showChevron) ...[
              const SizedBox(width: EasySubwaySpacing.sm),
              const AppSvgIcon.tabler(
                'chevron-right',
                size: 18,
                color: EasySubwayAccessibleColors.contentMuted,
              ),
            ],
          ],
        ),
      ),
    );

    if (onTap == null) {
      return rowContent;
    }

    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        splashFactory: NoSplash.splashFactory,
        child: rowContent,
      ),
    );
  }
}

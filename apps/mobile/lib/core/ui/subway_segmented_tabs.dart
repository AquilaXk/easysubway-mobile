// Ported/adapted from Forui FTabs & flutter-shadcn-ui ShadToggleGroup (MIT License).
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../accessible_design.dart';
import '../../design_tokens.dart';
import 'app_svg_icon.dart';

class SubwaySegmentOption<T> {
  const SubwaySegmentOption({
    required this.value,
    required this.label,
    this.iconName,
    this.itemKey,
    this.semanticsLabel,
  });

  final T value;
  final String label;
  final String? iconName;
  final Key? itemKey;
  final String? semanticsLabel;
}

/// 보행 속도·조회 기준·정렬 등을 선택하는 세그먼트 탭 컨트롤.
class SubwaySegmentedTabs<T> extends StatelessWidget {
  const SubwaySegmentedTabs({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
    this.minHeight = EasySubwayTouchTarget.iconOnly,
  });

  final List<SubwaySegmentOption<T>> options;
  final T selectedValue;
  final ValueChanged<T>? onChanged;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final enforcedMinHeight = math.max(
      minHeight,
      EasySubwayTouchTarget.iconOnly,
    );
    final scaledItemMinWidth = MediaQuery.textScalerOf(context).scale(84);
    final stackVertically = MediaQuery.textScalerOf(context).scale(14) > 20;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: EasySubwayAccessibleColors.surfaceSubtle,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(EasySubwayRadius.control),
          ),
          side: BorderSide(
            color: highContrast
                ? EasySubwayAccessibleColors.highContrastText
                : EasySubwayAccessibleColors.borderSubtle,
            width: highContrast ? 1.5 : 1,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final canFitRow =
                !constraints.hasBoundedWidth ||
                constraints.maxWidth >= options.length * scaledItemMinWidth;
            if (stackVertically && !canFitRow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < options.length; i++) ...[
                    if (i > 0) const SizedBox(height: 4),
                    _buildSegment(
                      options[i],
                      expand: true,
                      effectiveMinHeight: enforcedMinHeight,
                      highContrast: highContrast,
                    ),
                  ],
                ],
              );
            }
            return Row(
              children: [
                for (final option in options)
                  Expanded(
                    child: _buildSegment(
                      option,
                      expand: true,
                      effectiveMinHeight: enforcedMinHeight,
                      highContrast: highContrast,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSegment(
    SubwaySegmentOption<T> option, {
    required bool expand,
    required double effectiveMinHeight,
    required bool highContrast,
  }) {
    final selected = option.value == selectedValue;
    final enabled = onChanged != null;
    final fg = selected
        ? (highContrast
              ? EasySubwayAccessibleColors.highContrastText
              : EasySubwayAccessibleColors.interactionPrimary)
        : (enabled
              ? (highContrast
                    ? EasySubwayAccessibleColors.highContrastText
                    : EasySubwayAccessibleColors.contentSecondary)
              : EasySubwayAccessibleColors.contentMuted);

    return Semantics(
      key: option.itemKey,
      button: true,
      enabled: enabled,
      selected: selected,
      label: option.semanticsLabel ?? option.label,
      excludeSemantics: true,
      onTap: enabled ? () => onChanged!(option.value) : null,
      child: Material(
        color: selected
            ? EasySubwayAccessibleColors.surfaceDefault
            : Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(
            Radius.circular(EasySubwayRadius.control),
          ),
          side: selected
              ? BorderSide(
                  color: highContrast
                      ? EasySubwayAccessibleColors.highContrastText
                      : EasySubwayAccessibleColors.interactionSecondaryBorder,
                  width: highContrast ? 1.5 : 1,
                )
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? () => onChanged!(option.value) : null,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          splashFactory: NoSplash.splashFactory,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: effectiveMinHeight,
              minWidth: expand ? 0 : 88,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  if (option.iconName != null) ...[
                    AppSvgIcon.tabler(option.iconName!, size: 15, color: fg),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      option.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected
                            ? EasySubwayFontWeight.emphasis
                            : EasySubwayFontWeight.regular,
                        color: fg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

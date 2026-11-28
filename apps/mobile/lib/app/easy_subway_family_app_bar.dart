import 'package:flutter/material.dart';

import '../accessible_design.dart';
import '../core/ui/app_svg_icon.dart';

/// 설정·내 제보와 동일한 패밀리룩 AppBar chrome.
///
/// toolbarHeight 60, [EasySubwayAccessibleColors.topBarSurface], 커스텀 back,
/// [EasySubwayHeaderDivider], elevation 0, surfaceTint transparent.
class EasySubwayFamilyAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const EasySubwayFamilyAppBar({
    required this.title,
    this.actions,
    this.leading,
    this.onBack,
    this.backButtonKey,
    this.dividerKey,
    super.key,
  });

  final Widget title;
  final List<Widget>? actions;
  final Widget? leading;
  final VoidCallback? onBack;
  final Key? backButtonKey;
  final Key? dividerKey;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final appBarTheme = Theme.of(context).appBarTheme;
    final backgroundColor = highContrast
        ? (appBarTheme.backgroundColor ??
              EasySubwayAccessibleColors.surfaceDefault)
        : EasySubwayAccessibleColors.primary;
    final foregroundColor = highContrast
        ? (appBarTheme.foregroundColor ??
              EasySubwayAccessibleColors.highContrastText)
        : EasySubwayAccessibleColors.onPrimary;
    final iconTheme = highContrast
        ? (appBarTheme.iconTheme ??
              IconThemeData(color: foregroundColor, size: 26))
        : const IconThemeData(
            color: EasySubwayAccessibleColors.onPrimary,
            size: 26,
          );
    final actionsIconTheme = highContrast
        ? (appBarTheme.actionsIconTheme ??
              IconThemeData(color: foregroundColor, size: 26))
        : const IconThemeData(
            color: EasySubwayAccessibleColors.onPrimary,
            size: 26,
          );
    final fallbackTitleStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
      fontSize: 21,
      fontWeight: EasySubwayFontWeight.emphasis,
      letterSpacing: -0.3,
    );
    final titleTextStyle = (appBarTheme.titleTextStyle ?? fallbackTitleStyle)
        ?.copyWith(color: foregroundColor);

    return AppBar(
      title: title,
      toolbarHeight: 60,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      iconTheme: iconTheme,
      actionsIconTheme: actionsIconTheme,
      titleTextStyle: titleTextStyle,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      automaticallyImplyLeading: false,
      actions: actions,
      leading:
          leading ??
          IconButton(
            key: backButtonKey ?? const Key('easySubwayFamilyAppBarBack'),
            tooltip: '뒤로',
            onPressed: onBack ?? () => Navigator.of(context).maybePop(),
            style: IconButton.styleFrom(
              minimumSize: const Size.square(EasySubwayTouchTarget.general),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: EdgeInsets.zero,
            ),
            icon: AppSvgIcon.tabler(
              'arrow-left',
              size: 26,
              color: iconTheme.color ?? foregroundColor,
            ),
          ),
      flexibleSpace: Align(
        alignment: Alignment.bottomCenter,
        child: highContrast
            ? SizedBox(
                key: dividerKey,
                height: 1,
                width: double.infinity,
                child: const ColoredBox(
                  color: EasySubwayAccessibleColors.highContrastText,
                ),
              )
            : EasySubwayHeaderDivider.mapChrome(key: dividerKey),
      ),
    );
  }
}

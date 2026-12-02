import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../accessible_design.dart';
import '../core/ui/app_svg_icon.dart';
import '../features/favorites/favorite_facility.dart';

const mainPagePadding = EdgeInsets.fromLTRB(20, 20, 20, 32);
const mainListPagePadding = EdgeInsets.fromLTRB(17, 18, 17, 32);
const _appSectionTitlePadding = EdgeInsets.fromLTRB(1, 22, 1, 11);

const mainThemeControlRadius = BorderRadius.all(Radius.circular(8));

class AppSectionTitle extends StatelessWidget {
  // ignore: use_key_in_widget_constructors
  const AppSectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: _appSectionTitlePadding,
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: EasySubwayFontWeight.emphasis,
          color: EasySubwayAccessibleColors.text,
          height: 1.2,
        ),
      ),
    );
  }
}

bool isFacilityAlert(FavoriteFacility facility) {
  return facility.needsAttention;
}

class HomeStateCard extends StatelessWidget {
  const HomeStateCard({
    this.icon,
    this.svgIconName,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.actionSemanticsLabel,
    this.onAction,
    super.key,
  }) : assert(icon != null || svgIconName != null);

  final IconData? icon;
  final String? svgIconName;
  final String title;
  final String subtitle;
  final String? actionLabel;

  /// 같은 화면에 다시 시도 버튼이 여럿일 때 스크린리더가 구분하도록 버튼에 붙이는 라벨.
  final String? actionSemanticsLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final actionLabel = this.actionLabel;
    final actionSemanticsLabel = this.actionSemanticsLabel;
    return AppCard(
      showBorder: true,
      child: AccessibleStateCard(
        icon: icon,
        svgIconName: svgIconName,
        title: title,
        subtitle: subtitle,
        actions: [
          if (actionLabel != null && onAction != null)
            OutlinedButton.icon(
              onPressed: onAction,
              icon: const AppSvgIcon.tabler('refresh', size: 18),
              label: actionSemanticsLabel == null
                  ? Text(actionLabel)
                  : Semantics(
                      label: actionSemanticsLabel,
                      excludeSemantics: true,
                      child: Text(actionLabel),
                    ),
            ),
        ],
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  // ignore: use_key_in_widget_constructors
  const AppCard({
    required this.child,
    this.backgroundColor = EasySubwayAccessibleColors.surfaceDefault,
    this.borderColor = EasySubwayAccessibleColors.line,
    this.showBorder = true,
  });

  final Widget child;
  final Color backgroundColor;
  final Color borderColor;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    // 최소 그림자 원칙: 그림자 대신 얇은 보더로 카드를 구분한다.
    return Card(
      margin: EdgeInsets.zero,
      color: backgroundColor,
      elevation: 0,
      shadowColor: EasySubwayAccessibleColors.cardShadow,
      shape: RoundedRectangleBorder(
        side: showBorder ? BorderSide(color: borderColor) : BorderSide.none,
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class AppInfoRow extends StatelessWidget {
  // ignore: use_key_in_widget_constructors
  const AppInfoRow({
    this.icon,
    this.svgIconName,
    required this.iconColor,
    required this.title,
    this.subtitle,
  }) : assert(icon != null || svgIconName != null);

  final IconData? icon;
  final String? svgIconName;
  final Color iconColor;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final subtitle = this.subtitle;
    final leading = SizedBox(
      width: 32,
      height: 32,
      child: Center(
        child: svgIconName != null
            ? AppSvgIcon.tabler(svgIconName!, color: iconColor, size: 22)
            : Icon(icon, color: iconColor, size: 22),
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: EasySubwayAccessibleColors.text,
            fontSize: 15,
            fontWeight: EasySubwayFontWeight.regular,
            height: 1.25,
          ),
        ),
        if (subtitle != null && subtitle.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              color: EasySubwayAccessibleColors.mutedText,
              fontSize: 12,
              fontWeight: EasySubwayFontWeight.regular,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
    return Row(
      children: [
        leading,
        const SizedBox(width: 12),
        Expanded(child: content),
      ],
    );
  }
}

class FeatureTile extends StatelessWidget {
  const FeatureTile({
    required this.icon,
    required this.title,
    required this.semanticLabel,
    super.key,
  });

  final IconData icon;
  final String title;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return MergeSemantics(
      child: Semantics(
        label: semanticLabel,
        child: ExcludeSemantics(
          child: Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: EasySubwayAccessibleColors.surfaceDefault,
            elevation: 0,
            shape: const RoundedRectangleBorder(
              borderRadius: mainThemeControlRadius,
              side: BorderSide(color: EasySubwayAccessibleColors.line),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(icon, color: colorScheme.primary, size: 32),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: EasySubwayFontWeight.regular,
                        color: EasySubwayAccessibleColors.text,
                        height: 1.35,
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

/// 다국어는 지원하지 않으므로 모든 `MaterialApp` 루트는 한국어 하나로 고정해
/// 기본 위젯의 툴팁·낭독 라벨을 앱 UI 언어와 일치시킨다.
const appLocale = Locale('ko', 'KR');
const appSupportedLocales = [appLocale];
const appLocalizationsDelegates = GlobalMaterialLocalizations.delegates;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../core/ui/subway_tile_group.dart';
import '../../../design_tokens.dart';
import '../../../mobile_error_reporter.dart';
import '../support_access.dart';

class UrlLauncherSupportAccessLauncher implements SupportAccessLauncher {
  const UrlLauncherSupportAccessLauncher();

  @override
  Future<bool> open(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class SupportAccessScreen extends StatelessWidget {
  const SupportAccessScreen({
    required this.accessInfo,
    required this.launcher,
    required this.userDataDeletionAccessItem,
    this.onOpenInquiry,
    this.onOpenServiceInfo,
    super.key,
  });

  final SupportAccessInfo accessInfo;
  final SupportAccessLauncher launcher;
  final Widget? userDataDeletionAccessItem;
  final VoidCallback? onOpenInquiry;
  final VoidCallback? onOpenServiceInfo;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final appBarTheme = Theme.of(context).appBarTheme;
    final appBarBackground = highContrast
        ? (appBarTheme.backgroundColor ??
              EasySubwayAccessibleColors.surfaceDefault)
        : EasySubwayAccessibleColors.primary;
    final appBarForeground = highContrast
        ? (appBarTheme.foregroundColor ??
              EasySubwayAccessibleColors.highContrastText)
        : EasySubwayAccessibleColors.onPrimary;
    final appBarIconTheme = highContrast
        ? (appBarTheme.iconTheme ??
              IconThemeData(color: appBarForeground, size: 26))
        : const IconThemeData(
            color: EasySubwayAccessibleColors.onPrimary,
            size: 26,
          );
    final appBarActionsIconTheme = highContrast
        ? (appBarTheme.actionsIconTheme ??
              IconThemeData(color: appBarForeground, size: 26))
        : const IconThemeData(
            color: EasySubwayAccessibleColors.onPrimary,
            size: 26,
          );
    final fallbackTitleStyle = Theme.of(context).textTheme.titleLarge?.copyWith(
      fontSize: 21,
      fontWeight: EasySubwayFontWeight.emphasis,
      letterSpacing: -0.3,
    );
    final appBarTitleStyle =
        (appBarTheme.titleTextStyle ?? fallbackTitleStyle)?.copyWith(
          color: appBarForeground,
        ) ??
        TextStyle(
          color: appBarForeground,
          fontSize: 21,
          fontWeight: EasySubwayFontWeight.emphasis,
          letterSpacing: -0.3,
        );
    final deletionChildren = <Widget>[
      if (userDataDeletionAccessItem != null)
        userDataDeletionAccessItem!
      else if (buildSupportMailtoUri(
            email: accessInfo.dataDeletionEmail,
            subject: '쉬운 지하철 내 정보 삭제 요청',
          ) !=
          null)
        _SupportAccessItem(
          key: const Key('dataDeletionAccessItem'),
          title: '내 정보 삭제 요청',
          value: accessInfo.dataDeletionEmail,
          displayValue: '이메일 보내기',
          uri: buildSupportMailtoUri(
            email: accessInfo.dataDeletionEmail,
            subject: '쉬운 지하철 내 정보 삭제 요청',
          ),
          launcher: launcher,
        ),
    ];

    final linkChildren = <Widget>[
      if (onOpenInquiry != null)
        _SupportRouteTile(
          key: const Key('supportGuideInquiryItem'),
          iconName: 'send',
          title: '문의하기',
          subtitle: '이용 중 불편한 점이나 의견을 보낼 수 있어요',
          onTap: onOpenInquiry!,
        ),
      if (onOpenServiceInfo != null)
        _SupportRouteTile(
          key: const Key('supportGuideServiceInfoItem'),
          iconName: 'info-circle',
          title: '서비스 정보',
          subtitle: '앱 버전과 이용약관, 안내를 볼 수 있어요',
          onTap: onOpenServiceInfo!,
        ),
    ];

    return Scaffold(
      key: const Key('supportAccessScreen'),
      backgroundColor: EasySubwayAccessibleColors.scaffoldSurface,
      appBar: AppBar(
        key: const Key('supportAccessAppBar'),
        title: Text('도움말', style: appBarTitleStyle),
        toolbarHeight: 60,
        backgroundColor: appBarBackground,
        foregroundColor: appBarForeground,
        iconTheme: appBarIconTheme,
        actionsIconTheme: appBarActionsIconTheme,
        titleTextStyle: appBarTitleStyle,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: IconButton(
          key: const Key('supportAccessBackButton'),
          tooltip: '뒤로',
          onPressed: () => Navigator.of(context).maybePop(),
          style: IconButton.styleFrom(
            minimumSize: const Size.square(EasySubwayTouchTarget.general),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: EdgeInsets.zero,
          ),
          icon: AppSvgIcon.tabler(
            'arrow-left',
            size: 26,
            color: appBarIconTheme.color ?? appBarForeground,
          ),
        ),
        flexibleSpace: Align(
          alignment: Alignment.bottomCenter,
          child: highContrast
              ? const SizedBox(
                  key: Key('supportAccessHeaderDivider'),
                  height: 1,
                  width: double.infinity,
                  child: ColoredBox(
                    color: EasySubwayAccessibleColors.highContrastText,
                  ),
                )
              : const EasySubwayHeaderDivider.mapChrome(
                  key: Key('supportAccessHeaderDivider'),
                ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            const _SupportSettingsSection(
              key: Key('supportSection-guide'),
              title: '주요 기능 안내',
              children: [
                _SupportGuideTile(
                  iconName: 'map',
                  title: '노선도와 역 둘러보기',
                  subtitle: '노선도에서 역을 누르면 실시간 도착, 시간표, 출구 위치를 바로 확인할 수 있어요.',
                ),
                _SupportGuideTile(
                  iconName: 'route',
                  title: '이동 조건 맞춤 길찾기',
                  subtitle: '출발역과 도착역을 고르고 계단 없이 또는 휠체어 이용 조건으로 경로를 찾을 수 있어요.',
                ),
                _SupportGuideTile(
                  iconName: 'alert-circle',
                  title: '고장 시설 제보하기',
                  subtitle: '고장 난 엘리베이터나 리프트를 발견하면 역 화면에서 사진과 함께 알려줄 수 있어요.',
                ),
              ],
            ),
            if (linkChildren.isNotEmpty)
              _SupportSettingsSection(
                key: const Key('supportSection-links'),
                title: '문의와 서비스 안내',
                children: linkChildren,
              ),
            if (deletionChildren.isNotEmpty)
              _SupportSettingsSection(
                key: const Key('supportSection-privacy'),
                title: '내 정보와 개인정보',
                children: deletionChildren,
              ),
          ],
        ),
      ),
    );
  }
}

class _SupportSettingsSection extends StatelessWidget {
  const _SupportSettingsSection({
    required this.title,
    required this.children,
    super.key,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ColoredBox(
          key: Key('supportSectionHeader-$title'),
          color: EasySubwayAccessibleColors.scaffoldSurface,
          child: SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: textTheme.bodyMedium?.copyWith(
                    color: EasySubwayAccessibleColors.secondaryText,
                    fontWeight: EasySubwayFontWeight.emphasis,
                    height: 1.25,
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: EasySubwaySpacing.lg,
            vertical: EasySubwaySpacing.sm,
          ),
          child: SubwayTileGroup(children: children),
        ),
      ],
    );
  }
}

class _SupportAccessItem extends StatelessWidget {
  const _SupportAccessItem({
    required this.title,
    required this.value,
    required this.uri,
    required this.launcher,
    this.displayValue,
    super.key,
  });

  final String title;
  final String value;
  final Uri? uri;
  final SupportAccessLauncher launcher;
  final String? displayValue;

  @override
  Widget build(BuildContext context) {
    final targetUri = uri;
    final targetText = value.trim();
    final displayValue = this.displayValue ?? targetText;
    final semanticLabelParts = [title, displayValue];
    if (targetUri != null && displayValue != targetText) {
      semanticLabelParts.add(targetText);
    }
    final onTap = targetUri == null
        ? null
        : () => unawaited(_openTarget(context, targetUri, targetText));
    return Semantics(
      button: true,
      container: true,
      enabled: targetUri != null,
      label: semanticLabelParts.join(', '),
      onTap: onTap,
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: SubwayTile(
            leadingIconName: 'send',
            leadingColor: EasySubwayAccessibleColors.contentSecondary,
            title: title,
            subtitle: displayValue,
            onTap: onTap,
            showChevron: targetUri != null,
          ),
        ),
      ),
    );
  }

  Future<void> _openTarget(
    BuildContext context,
    Uri uri,
    String targetText,
  ) async {
    bool opened = false;
    try {
      opened = await launcher.open(uri);
    } catch (error, stackTrace) {
      reportMobileError(
        error,
        stackTrace,
        context: '도움말 외부 연결 실행 중 예외가 발생했습니다.',
      );
    }

    if (!context.mounted || opened) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('연결할 수 없습니다. 직접 확인해 주세요: $targetText')),
    );
  }
}

class _SupportGuideTile extends StatelessWidget {
  const _SupportGuideTile({
    required this.iconName,
    required this.title,
    required this.subtitle,
  });

  final String iconName;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final leadingColor = highContrast
        ? EasySubwayAccessibleColors.highContrastText
        : EasySubwayAccessibleColors.interactionOnBrand;
    return Semantics(
      container: true,
      label: '$title, $subtitle',
      child: ExcludeSemantics(
        child: SubwayTile(
          leadingIconName: iconName,
          leadingColor: leadingColor,
          leadingSurfaceColor: EasySubwayAccessibleColors.surfaceBrandChrome,
          title: title,
          subtitle: subtitle,
          showChevron: false,
        ),
      ),
    );
  }
}

class _SupportRouteTile extends StatelessWidget {
  const _SupportRouteTile({
    required this.iconName,
    required this.title,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final String iconName;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final leadingColor = highContrast
        ? EasySubwayAccessibleColors.highContrastText
        : EasySubwayAccessibleColors.interactionOnBrand;
    return Semantics(
      button: true,
      container: true,
      label: '$title, $subtitle',
      onTap: onTap,
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: SubwayTile(
            leadingIconName: iconName,
            leadingColor: leadingColor,
            leadingSurfaceColor: EasySubwayAccessibleColors.surfaceBrandChrome,
            title: title,
            subtitle: subtitle,
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}

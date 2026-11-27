import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../design_tokens.dart';

class NetworkMapMenuPanel extends StatelessWidget {
  const NetworkMapMenuPanel({
    required this.bottomBanner,
    required this.onOpenStationSearch,
    required this.onOpenSavedItems,
    required this.onOpenTrainSearch,
    required this.onOpenServiceNotices,
    required this.onOpenNotificationInbox,
    required this.onOpenSettings,
    super.key,
  });

  final Widget bottomBanner;
  final VoidCallback onOpenStationSearch;
  final VoidCallback? onOpenSavedItems;
  final VoidCallback? onOpenTrainSearch;
  final VoidCallback? onOpenServiceNotices;
  final VoidCallback? onOpenNotificationInbox;
  final VoidCallback? onOpenSettings;

  void _runAction(BuildContext context, VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        key: const Key('networkMapMenuPanel'),
        elevation: 0,
        color: EasySubwayAccessibleColors.surfaceDefault,
        child: SizedBox(
          width: 256,
          height: double.infinity,
          child: Column(
            children: [
              Expanded(
                child: Column(
                  children: [
                    const _NetworkMapMenuHeader(),
                    const EasySubwayHeaderDivider.mapChrome(
                      key: Key('networkMapMenuHeaderDivider'),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                          vertical: EasySubwaySpacing.sm,
                        ),
                        children: [
                          _NetworkMapMenuTile(
                            key: const Key('networkMapMenuStationSearchButton'),
                            svgIconName: 'search',
                            label: '역 검색',
                            onTap: () =>
                                _runAction(context, onOpenStationSearch),
                          ),
                          // #1933 요구 3: 별도 길찾기 폼 페이지를 없앴다. 길찾기 진입은
                          // 노선도 역 탭(팝오버 출발/도착)·상단바 변신으로만 하므로,
                          // 폼으로 보내던 좌측 메뉴 "길찾기" 항목을 제거한다.
                          if (onOpenTrainSearch != null)
                            _NetworkMapMenuTile(
                              key: const Key('networkMapMenuTrainSearchButton'),
                              svgIconName: 'train',
                              label: '기차 조회',
                              onTap: () =>
                                  _runAction(context, onOpenTrainSearch!),
                            ),
                          if (onOpenSavedItems != null ||
                              onOpenNotificationInbox != null ||
                              onOpenSettings != null) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: EasySubwaySpacing.lg,
                                vertical: EasySubwaySpacing.sm,
                              ),
                              child: Divider(
                                height: 1,
                                color: EasySubwayAccessibleColors.borderSubtle,
                              ),
                            ),
                            if (onOpenSavedItems != null)
                              _NetworkMapMenuTile(
                                key: const Key('networkMapMenuSavedButton'),
                                svgIconName: 'star',
                                label: '즐겨찾기',
                                onTap: () =>
                                    _runAction(context, onOpenSavedItems!),
                              ),
                            // 알림 바는 새 알림이 있을 때만 보이므로, 알림함은 이
                            // 메뉴 항목으로 언제든 연다.
                            if (onOpenNotificationInbox != null)
                              _NetworkMapMenuTile(
                                key: const Key(
                                  'networkMapMenuNotificationsButton',
                                ),
                                svgIconName: 'bell',
                                label: '알림',
                                onTap: () => _runAction(
                                  context,
                                  onOpenNotificationInbox!,
                                ),
                              ),
                            if (onOpenSettings != null)
                              _NetworkMapMenuTile(
                                key: const Key('networkMapMenuSettingsButton'),
                                svgIconName: 'settings',
                                label: '설정',
                                onTap: () =>
                                    _runAction(context, onOpenSettings!),
                              ),
                          ],
                          if (onOpenServiceNotices != null) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: EasySubwaySpacing.lg,
                                vertical: EasySubwaySpacing.sm,
                              ),
                              child: Divider(
                                height: 1,
                                color: EasySubwayAccessibleColors.borderSubtle,
                              ),
                            ),
                            _NetworkMapMenuTile(
                              key: const Key(
                                'networkMapMenuServiceNoticesButton',
                              ),
                              svgIconName: 'info-circle',
                              label: '공지사항',
                              onTap: () =>
                                  _runAction(context, onOpenServiceNotices!),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // 패널 최하단 고정 광고 슬롯(항목 스크롤과 분리, release는 collapse).
              SafeArea(top: false, child: bottomBanner),
            ],
          ),
        ),
      ),
    );
  }
}

class _NetworkMapMenuHeader extends StatelessWidget {
  const _NetworkMapMenuHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: EasySubwayAccessibleColors.primary,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          key: const Key('networkMapMenuHeader'),
          height: easySubwayTopBarContentHeight,
          child: const Padding(
            padding: EdgeInsets.only(left: 24, right: 20),
            child: Row(
              children: [
                Image(
                  key: Key('networkMapMenuAppIcon'),
                  image: AssetImage('assets/branding/app_icon/app_icon.png'),
                  width: 44,
                  height: 44,
                  excludeFromSemantics: true,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '쉬운 지하철',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: EasySubwayAccessibleColors.onPrimary,
                      fontSize: 21,
                      fontWeight: EasySubwayFontWeight.emphasis,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NetworkMapMenuTile extends StatelessWidget {
  const _NetworkMapMenuTile({
    required this.svgIconName,
    required this.label,
    required this.onTap,
    super.key,
  });

  final String svgIconName;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          splashFactory: NoSplash.splashFactory,
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: EasySubwaySpacing.lg,
                vertical: EasySubwaySpacing.sm,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 34,
                    height: 34,
                    child: DecoratedBox(
                      decoration: const ShapeDecoration(
                        color: EasySubwayAccessibleColors.surfaceSubtle,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.all(
                            Radius.circular(EasySubwayRadius.control),
                          ),
                        ),
                      ),
                      child: Center(
                        child: AppSvgIcon.tabler(
                          svgIconName,
                          size: 18,
                          color: EasySubwayAccessibleColors.contentSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: EasySubwayAccessibleColors.listRowText,
                        fontSize: 16,
                        fontWeight: EasySubwayFontWeight.emphasis,
                      ),
                    ),
                  ),
                  const AppSvgIcon.tabler(
                    'chevron-right',
                    size: 18,
                    color: EasySubwayAccessibleColors.disclosure,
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

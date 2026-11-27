import '../../../core/format/date_time_labels.dart';
import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../app/app_components.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../design_tokens.dart';
import '../data/notice_repository.dart';
import '../domain/service_notice.dart';
import 'notice_controller.dart';

/// 좌측 메뉴 "공지사항"에서 여는 목록 화면. 활성 공지 전체(info·disruption)를
/// 보여주고, 오프라인 강등이면 마지막 수신 시각을 함께 알린다.
class ServiceNoticeListScreen extends StatelessWidget {
  const ServiceNoticeListScreen({
    required this.controller,
    this.now = DateTime.now,
    super.key,
  });

  final NoticeController controller;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EasySubwayAccessibleColors.surface,
      appBar: AppBar(
        key: const Key('serviceNoticeAppBar'),
        title: const Text(
          '공지사항',
          style: TextStyle(
            color: EasySubwayAccessibleColors.onPrimary,
            fontSize: 21,
            fontWeight: EasySubwayFontWeight.emphasis,
            letterSpacing: -0.3,
          ),
        ),
        toolbarHeight: 60,
        backgroundColor: EasySubwayAccessibleColors.primary,
        foregroundColor: EasySubwayAccessibleColors.onPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: const Align(
          alignment: Alignment.bottomCenter,
          child: EasySubwayHeaderDivider(
            key: Key('serviceNoticeHeaderDivider'),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final notices = controller.notices;
          final staleLabel = controller.staleLabel(now());
          final state = controller.result?.state;
          if (controller.loading && controller.result == null) {
            return const Center(
              key: Key('serviceNoticeLoadingState'),
              child: CircularProgressIndicator(),
            );
          }
          if (state == NoticeResultState.unavailable ||
              state == NoticeResultState.invalidData) {
            return _UnavailableNotices(onRetry: controller.refresh);
          }
          if (notices.isEmpty) {
            return RefreshIndicator(
              onRefresh: controller.refresh,
              child: _EmptyNotices(staleLabel: staleLabel),
            );
          }
          // stale 바는 리스트 항목이 아니라 헤더로 둔다 — 항목 인덱스가 notices와
          // 1:1이라 offset 산술이 사라진다.
          return RefreshIndicator(
            onRefresh: controller.refresh,
            child: Column(
              children: [
                if (staleLabel != null) _StaleBar(label: staleLabel),
                Expanded(
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: notices.length,
                    separatorBuilder: (context, index) => const Divider(
                      height: 1,
                      indent: 20,
                      endIndent: 20,
                      color: EasySubwayAccessibleColors.line,
                    ),
                    itemBuilder: (context, index) =>
                        _NoticeItem(notice: notices[index], now: now),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _UnavailableNotices extends StatelessWidget {
  const _UnavailableNotices({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const Key('serviceNoticeUnavailableState'),
      padding: const EdgeInsets.all(20),
      child: HomeStateCard(
        svgIconName: 'alert-circle',
        title: '공지사항을 불러오지 못했어요',
        subtitle: '잠시 후 다시 시도해 주세요.',
        actionLabel: '다시 시도',
        onAction: onRetry,
      ),
    );
  }
}

class _StaleBar extends StatelessWidget {
  const _StaleBar({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('serviceNoticeStaleBar'),
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: EasySubwayAccessibleColors.scaffoldSurface,
        borderRadius: BorderRadius.circular(EasySubwayRadius.control),
      ),
      child: Row(
        children: [
          const AppSvgIcon.tabler(
            'cloud-off',
            size: 18,
            color: EasySubwayAccessibleColors.mutedText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '오프라인 · $label',
              style: const TextStyle(
                color: EasySubwayAccessibleColors.mutedText,
                fontSize: 13,
                fontWeight: EasySubwayFontWeight.regular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeItem extends StatelessWidget {
  const _NoticeItem({required this.notice, required this.now});

  final ServiceNotice notice;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) {
    final isDisruption = notice.isDisruption;
    final accent = isDisruption
        ? EasySubwayAccessibleColors.amber
        : EasySubwayAccessibleColors.primary;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isDisruption ? '운행 장애' : '안내',
                style: TextStyle(
                  color: accent,
                  fontSize: 13,
                  fontWeight: EasySubwayFontWeight.emphasis,
                  letterSpacing: 0.1,
                ),
              ),
              // 큰 글자에서 발행일이 줄바꿈되도록 남는 폭을 차지한다.
              Expanded(
                child: Text(
                  formatListDateTime(notice.publishedAt, now: now()),
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: EasySubwayAccessibleColors.mutedText,
                    fontSize: 12,
                    fontWeight: EasySubwayFontWeight.regular,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            notice.title,
            style: const TextStyle(
              color: EasySubwayAccessibleColors.text,
              fontSize: 16,
              fontWeight: EasySubwayFontWeight.regular,
              height: 1.3,
            ),
          ),
          if (notice.body.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              notice.body,
              style: const TextStyle(
                color: EasySubwayAccessibleColors.secondaryText,
                fontSize: 14,
                fontWeight: EasySubwayFontWeight.regular,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyNotices extends StatelessWidget {
  const _EmptyNotices({this.staleLabel});

  final String? staleLabel;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        if (staleLabel != null)
          SliverToBoxAdapter(child: _StaleBar(label: staleLabel!)),
        SliverFillRemaining(
          key: const Key('serviceNoticeEmptyFill'),
          hasScrollBody: false,
          child: Align(
            key: const Key('serviceNoticeEmptyContent'),
            alignment: const Alignment(0, -0.28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/illustrations/empty_notices.png',
                  key: const Key('serviceNoticeEmptyImage'),
                  width: 80,
                  height: 80,
                  color: EasySubwayAccessibleColors.brandSignature,
                  colorBlendMode: BlendMode.srcIn,
                  excludeFromSemantics: true,
                ),
                const SizedBox(height: 16),
                const Text(
                  '지금은 공지사항이 없어요',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: EasySubwayAccessibleColors.text,
                    fontSize: 22,
                    fontWeight: EasySubwayFontWeight.emphasis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

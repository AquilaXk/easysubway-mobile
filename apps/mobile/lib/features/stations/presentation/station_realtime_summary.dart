import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../design_tokens.dart';
import '../../realtime/realtime_repository.dart';

const _stationRealtimeSummaryRadius = BorderRadius.all(
  Radius.circular(EasySubwayRadius.card),
);

class StationRealtimeSummary extends StatelessWidget {
  const StationRealtimeSummary({
    required this.snapshot,
    required this.onRetry,
    this.previousStation,
    this.nextStation,
    super.key,
  });

  final RealtimeSnapshot snapshot;
  final VoidCallback onRetry;
  final String? previousStation;
  final String? nextStation;

  @override
  Widget build(BuildContext context) {
    final title = switch (snapshot.status) {
      RealtimeSnapshotStatus.fresh => '도착 정보',
      RealtimeSnapshotStatus.stale => '최근 도착 정보',
      RealtimeSnapshotStatus.unsupported => '시간표 기준',
      RealtimeSnapshotStatus.unavailable => '실시간 정보 확인 불가',
      RealtimeSnapshotStatus.loading => '실시간 정보 확인 중',
    };
    // 실시간 조회가 실패로 끝난 경우에만 다시 시도를 권한다. 미지원 노선은
    // 재시도해도 결과가 같으므로 버튼을 노출하지 않는다.
    final canRetry = snapshot.status == RealtimeSnapshotStatus.unavailable;
    final summary = snapshot.summaryText.trim().isEmpty
        ? '역 정보와 경로 검색은 계속 이용할 수 있습니다.'
        : snapshot.summaryText.trim();
    final updatedLabel = snapshot.receivedAt.trim().isEmpty
        ? ''
        : '마지막 갱신 ${snapshot.receivedAt}';
    final semanticParts = [
      '실시간 열차',
      title,
      summary,
      if (updatedLabel.isNotEmpty) updatedLabel,
      if (canRetry) '다시 시도할 수 있어요',
    ];
    final groups = snapshot.arrivals.isEmpty
        ? const <_RealtimeGroup>[]
        : _groupRealtimeArrivals(
            snapshot.arrivals,
            previousStation: previousStation,
            nextStation: nextStation,
          );

    return Semantics(
      container: true,
      label: semanticParts.join(', '),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(EasySubwaySpacing.lg),
        decoration: ShapeDecoration(
          color: EasySubwayAccessibleColors.surfaceDefault,
          shape: RoundedRectangleBorder(
            borderRadius: _stationRealtimeSummaryRadius,
            side: const BorderSide(color: EasySubwayAccessibleColors.line),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const AppSvgIcon.tabler(
                        'clock',
                        color: EasySubwayAccessibleColors.primary,
                        size: 21,
                      ),
                      const SizedBox(width: EasySubwaySpacing.sm),
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                fontWeight: EasySubwayFontWeight.emphasis,
                                color: EasySubwayAccessibleColors.text,
                                height: 1.25,
                              ),
                        ),
                      ),
                    ],
                  ),
                  if (groups.isNotEmpty) ...[
                    const SizedBox(height: EasySubwaySpacing.sm),
                    for (var g = 0; g < groups.length; g++) ...[
                      if (g > 0)
                        const Divider(
                          height: EasySubwaySpacing.lg,
                          color: EasySubwayAccessibleColors.line,
                        )
                      else
                        const Divider(
                          height: EasySubwaySpacing.md,
                          color: EasySubwayAccessibleColors.borderSubtle,
                        ),
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: EasySubwaySpacing.xs,
                        ),
                        child: Text(
                          groups[g].direction,
                          style: const TextStyle(
                            color: EasySubwayAccessibleColors.secondaryText,
                            fontSize: 13,
                            fontWeight: EasySubwayFontWeight.emphasis,
                          ),
                        ),
                      ),
                      for (var i = 0; i < groups[g].arrivals.length; i++) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            color: EasySubwayAccessibleColors.borderSubtle,
                          ),
                        _StationRealtimeRow(arrival: groups[g].arrivals[i]),
                      ],
                    ],
                  ] else ...[
                    const SizedBox(height: EasySubwaySpacing.sm),
                    Text(
                      summary,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: EasySubwayAccessibleColors.text,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (updatedLabel.isNotEmpty) ...[
                    const SizedBox(height: EasySubwaySpacing.sm),
                    Text(
                      updatedLabel,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: EasySubwayAccessibleColors.mutedText,
                        height: 1.3,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (canRetry) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('stationRealtimeRetryButton'),
                  onPressed: onRetry,
                  icon: const AppSvgIcon.tabler(
                    'refresh',
                    size: 19,
                    color: EasySubwayAccessibleColors.primary,
                  ),
                  label: const Text('다시 시도'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RealtimeGroup {
  const _RealtimeGroup({required this.direction, required this.arrivals});
  final String direction;
  final List<RealtimeArrival> arrivals;
}

List<_RealtimeGroup> _groupRealtimeArrivals(
  List<RealtimeArrival> arrivals, {
  String? previousStation,
  String? nextStation,
}) {
  final map = <String, List<RealtimeArrival>>{};
  final prev = previousStation?.trim();
  final next = nextStation?.trim();

  for (final arrival in arrivals) {
    final rawDir = arrival.direction.trim();
    final dest = arrival.destination.trim();

    final isDown = rawDir.contains('하행') || rawDir.contains('외선');
    final isUp = rawDir.contains('상행') || rawDir.contains('내선');

    final cleanRaw =
        (!rawDir.contains('상행') &&
            !rawDir.contains('하행') &&
            rawDir.endsWith('행'))
        ? rawDir.substring(0, rawDir.length - 1)
        : rawDir;
    final cleanDest = dest.endsWith('행')
        ? dest.substring(0, dest.length - 1)
        : dest;

    String dir;
    if (isDown && !isUp) {
      if (next != null && next.isNotEmpty) {
        dir = '$next 방면';
      } else {
        dir = cleanRaw.endsWith('방면') ? cleanRaw : '$cleanRaw 방면';
      }
    } else if (isUp && !isDown) {
      if (prev != null && prev.isNotEmpty) {
        dir = '$prev 방면';
      } else {
        dir = cleanRaw.endsWith('방면') ? cleanRaw : '$cleanRaw 방면';
      }
    } else if (prev != null &&
        prev.isNotEmpty &&
        (rawDir.contains(prev) || dest.contains(prev))) {
      dir = '$prev 방면';
    } else if (next != null &&
        next.isNotEmpty &&
        (rawDir.contains(next) || dest.contains(next))) {
      dir = '$next 방면';
    } else if (cleanRaw.isNotEmpty) {
      dir = cleanRaw.endsWith('방면') ? cleanRaw : '$cleanRaw 방면';
    } else if (cleanDest.isNotEmpty) {
      dir = cleanDest.endsWith('방면') ? cleanDest : '$cleanDest 방면';
    } else {
      dir = '열차 도착';
    }
    map.putIfAbsent(dir, () => []).add(arrival);
  }
  return [
    for (final entry in map.entries)
      _RealtimeGroup(direction: entry.key, arrivals: entry.value),
  ];
}

class _StationRealtimeRow extends StatelessWidget {
  const _StationRealtimeRow({required this.arrival});
  final RealtimeArrival arrival;

  @override
  Widget build(BuildContext context) {
    final eta = arrival.etaSeconds;
    final pos = arrival.positionMessage.trim();
    final msg = arrival.message.trim();

    final String etaText;
    final bool isSoon;
    if (eta != null && eta > 0) {
      if (eta < 60) {
        etaText = '곧 도착';
        isSoon = true;
      } else if (eta <= 3600) {
        final minutes = (eta / 60).round();
        if (minutes <= 0) {
          etaText = '곧 도착';
          isSoon = true;
        } else {
          etaText = '$minutes분 뒤 도착';
          isSoon = false;
        }
      } else {
        final hours = eta ~/ 3600;
        final minutes = (eta % 3600) ~/ 60;
        etaText = minutes == 0 ? '$hours시간 뒤 도착' : '$hours시간 $minutes분 뒤 도착';
        isSoon = false;
      }
    } else if (msg == '곧 도착' ||
        msg.contains('당역') ||
        (!msg.contains('전역') && (msg.contains('도착') || msg.contains('진입')))) {
      etaText = '곧 도착';
      isSoon = true;
    } else if (msg.contains('전역')) {
      etaText = msg.isNotEmpty ? msg : (pos.isNotEmpty ? pos : '전역 도착');
      isSoon = false;
    } else if (pos.isNotEmpty) {
      etaText = pos;
      isSoon = false;
    } else {
      etaText = msg.isNotEmpty ? msg : '곧 도착';
      isSoon = etaText == '곧 도착';
    }

    final cleanDest = arrival.destination.trim().isNotEmpty
        ? arrival.destination.trim()
        : arrival.direction.replaceAll('방면', '').trim();
    final destination = cleanDest.isEmpty
        ? '열차'
        : (cleanDest.endsWith('행') ? cleanDest : '$cleanDest행');

    final isWarning =
        !isSoon &&
        (etaText == '1분 뒤 도착' ||
            etaText == '2분 뒤 도착' ||
            etaText == '3분 뒤 도착' ||
            etaText.startsWith('1분') ||
            etaText.startsWith('2분') ||
            etaText.startsWith('3분') ||
            (eta != null && eta > 0 && eta <= 180));
    final isPrevStation =
        !isSoon &&
        !isWarning &&
        (etaText.contains('전역') || pos.contains('전역') || msg.contains('전역'));
    final Color badgeBg;
    final Color badgeBorder;
    final Color badgeText;
    if (isSoon) {
      badgeBg = EasySubwayColorPrimitives.statusDangerSoft;
      badgeBorder = EasySubwayColorPrimitives.statusDanger;
      badgeText = EasySubwayColorPrimitives.statusDanger;
    } else if (isWarning) {
      badgeBg = EasySubwayAccessibleColors.statusWarningSurface;
      badgeBorder = EasySubwayAccessibleColors.amberBorder;
      badgeText = EasySubwayAccessibleColors.amber;
    } else if (isPrevStation) {
      badgeBg = EasySubwayAccessibleColors.surfaceBrandChrome;
      badgeBorder = EasySubwayAccessibleColors.brandSignatureMedium;
      badgeText = EasySubwayAccessibleColors.primary;
    } else {
      badgeBg = EasySubwayAccessibleColors.surfaceDefault;
      badgeBorder = EasySubwayAccessibleColors.line;
      badgeText = EasySubwayAccessibleColors.text;
    }

    final statusSubtext = pos.isNotEmpty
        ? (msg.isNotEmpty && msg != pos && !msg.contains('도착')
              ? '$pos ($msg)'
              : pos)
        : (msg.isNotEmpty && msg != etaText ? msg : '');
    final isScaledUp = MediaQuery.textScalerOf(context).scale(15) > 20;

    final destinationBlock = Row(
      mainAxisSize: isScaledUp ? MainAxisSize.min : MainAxisSize.max,
      children: [
        AppSvgIcon.tabler(
          'train',
          size: 18,
          color: isSoon
              ? EasySubwayColorPrimitives.statusDanger
              : (isWarning
                    ? EasySubwayAccessibleColors.amber
                    : EasySubwayAccessibleColors.primary),
        ),
        const SizedBox(width: EasySubwaySpacing.sm),
        Flexible(
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: EasySubwaySpacing.sm,
            runSpacing: 2,
            children: [
              Text(
                destination,
                style: const TextStyle(
                  color: EasySubwayAccessibleColors.text,
                  fontSize: 15,
                  fontWeight: EasySubwayFontWeight.regular,
                ),
              ),
              if (statusSubtext.isNotEmpty)
                Text(
                  statusSubtext,
                  style: const TextStyle(
                    color: EasySubwayAccessibleColors.secondaryText,
                    fontSize: 13,
                    fontWeight: EasySubwayFontWeight.regular,
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    final badge = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: EasySubwaySpacing.sm,
        vertical: EasySubwaySpacing.xs,
      ),
      decoration: ShapeDecoration(
        color: badgeBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(EasySubwayRadius.control),
          side: BorderSide(color: badgeBorder),
        ),
      ),
      child: Text(
        etaText,
        style: TextStyle(
          color: badgeText,
          fontSize: 13,
          fontWeight: EasySubwayFontWeight.emphasis,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: isScaledUp
          ? SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: EasySubwaySpacing.sm,
                runSpacing: 6,
                children: [destinationBlock, badge],
              ),
            )
          : Row(
              children: [
                Expanded(child: destinationBlock),
                const SizedBox(width: EasySubwaySpacing.sm),
                badge,
              ],
            ),
    );
  }
}

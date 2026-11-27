import 'package:flutter/material.dart';

import '../../../accessible_design.dart';
import '../../../core/format/station_name_format.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../core/ui/subway_badge.dart';
import '../../../design_tokens.dart';
import '../application/facility_report_state.dart';
import '../domain/facility_report_result.dart';
import '../domain/facility_report_target.dart';
import '../domain/facility_report_type.dart';
import 'facility_report_result_labels.dart';
import 'facility_report_type_options.dart';

const facilityReportCardRadius = BorderRadius.all(
  Radius.circular(EasySubwayRadius.control),
);

const _facilityReportFailureNextAction = '내용을 확인한 뒤 네트워크 상태를 보고 다시 보내 주세요.';

Color facilityReportStatusColor(String status) {
  return switch (status) {
    'SUBMITTED' => EasySubwayAccessibleColors.statusInfoContent,
    'UNDER_REVIEW' => EasySubwayAccessibleColors.amber,
    'ACCEPTED' || 'RESOLVED' => EasySubwayAccessibleColors.mintDark,
    'REJECTED' => EasySubwayAccessibleColors.red,
    'DUPLICATE' => EasySubwayAccessibleColors.mutedText,
    _ => EasySubwayAccessibleColors.mutedText,
  };
}

class FacilityReportStatusPanel extends StatelessWidget {
  const FacilityReportStatusPanel({
    required this.result,
    required this.isLoading,
    required this.onRefresh,
    super.key,
  });

  final FacilityReportResult result;
  final bool isLoading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: EasySubwayAccessibleColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: facilityReportCardRadius,
          side: const BorderSide(color: EasySubwayAccessibleColors.line),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              // 제보 번호와 상태를 한 문장으로 묶어 스크린리더가 상태 변화를 읽게 한다.
              label:
                  '제보 번호 ${result.displayReceiptCode}, 현재 상태 ${result.statusLabel}',
              liveRegion: true,
              child: ExcludeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FacilityReportStatusRow(
                      label: '제보 번호',
                      value: result.displayReceiptCode,
                    ),
                    const SizedBox(height: 10),
                    _FacilityReportStatusRow(
                      label: '진행 상황',
                      value: result.statusLabel,
                      valueColor: facilityReportStatusColor(result.status),
                      emphasized: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              key: const Key('facilityReportRefreshButton'),
              onPressed: isLoading ? null : onRefresh,
              icon: const AppSvgIcon.tabler('refresh', size: 18),
              label: Text(isLoading ? '확인 중' : '진행 상황 확인'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilityReportStatusRow extends StatelessWidget {
  const _FacilityReportStatusRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.labelLarge?.copyWith(
            fontWeight: EasySubwayFontWeight.regular,
            color: EasySubwayAccessibleColors.mutedText,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            fontWeight: emphasized
                ? EasySubwayFontWeight.emphasis
                : EasySubwayFontWeight.regular,
            color: valueColor ?? EasySubwayAccessibleColors.text,
            height: 1.25,
          ),
        ),
      ],
    );
  }
}

class FacilityReportHeader extends StatelessWidget {
  const FacilityReportHeader({required this.target, super.key});

  final FacilityReportTarget target;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final stationDisplayName = formatKoreanStationName(target.stationName);

    return Semantics(
      label:
          '$stationDisplayName, ${target.facilityName}, ${target.facilityTypeLabel}, 현재 ${target.facilityStatusLabel}',
      child: ExcludeSemantics(
        child: DecoratedBox(
          decoration: const ShapeDecoration(
            color: EasySubwayAccessibleColors.surfaceDefault,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(
                Radius.circular(EasySubwayRadius.card),
              ),
              side: BorderSide(color: EasySubwayAccessibleColors.borderSubtle),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(EasySubwaySpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stationDisplayName,
                  style: textTheme.bodyLarge?.copyWith(
                    color: EasySubwayAccessibleColors.text,
                    fontWeight: EasySubwayFontWeight.emphasis,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  target.facilityName,
                  style: textTheme.bodyLarge?.copyWith(
                    color: EasySubwayAccessibleColors.text,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    SubwayBadge(label: target.facilityTypeLabel),
                    SubwayBadge.primary(label: target.facilityStatusLabel),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FacilityReportSectionTitle extends StatelessWidget {
  const FacilityReportSectionTitle({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: EasySubwaySpacing.sm),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: EasySubwayFontWeight.emphasis,
            color: EasySubwayAccessibleColors.contentSecondary,
            height: 1.25,
          ),
        ),
      ),
    );
  }
}

class FacilityReportTypeRow extends StatelessWidget {
  const FacilityReportTypeRow({
    required this.option,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final FacilityReportTypeOption option;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textColor = selected
        ? EasySubwayAccessibleColors.primary
        : EasySubwayAccessibleColors.text;
    final enabled = onTap != null;
    final stateLabel = !enabled ? '선택 불가' : (selected ? '선택됨' : '선택 가능');
    final semanticsLabel = '${option.label} $stateLabel';
    final isLargeScale = MediaQuery.textScalerOf(context).scale(16) > 22;

    return Semantics(
      label: semanticsLabel,
      button: true,
      enabled: enabled,
      selected: selected,
      onTap: onTap,
      child: ExcludeSemantics(
        child: ListTile(
          key: Key('facilityReportType-${option.reportType}'),
          onTap: onTap,
          enabled: onTap != null,
          minTileHeight: EasySubwayTouchTarget.iconOnly,
          minVerticalPadding: 10,
          horizontalTitleGap: isLargeScale ? 8 : 12,
          contentPadding: EdgeInsets.symmetric(
            horizontal: isLargeScale ? 12 : 16,
          ),
          tileColor: selected
              ? EasySubwayAccessibleColors.surfaceBrandChrome
              : EasySubwayAccessibleColors.surface,
          leading: SizedBox(
            width: 34,
            height: 34,
            child: DecoratedBox(
              decoration: ShapeDecoration(
                color: selected
                    ? EasySubwayAccessibleColors.surfaceDefault
                    : EasySubwayAccessibleColors.surfaceSubtle,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(
                    Radius.circular(EasySubwayRadius.control),
                  ),
                ),
              ),
              child: Center(
                child: AppSvgIcon.tabler(
                  option.svgIconName,
                  size: 18,
                  color: textColor,
                ),
              ),
            ),
          ),
          title: Text(
            option.label,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: textColor,
              fontWeight: selected
                  ? EasySubwayFontWeight.emphasis
                  : EasySubwayFontWeight.regular,
              height: 1.25,
            ),
          ),
          trailing: selected
              ? const AppSvgIcon.tabler(
                  'circle-check',
                  size: 20,
                  color: EasySubwayAccessibleColors.primary,
                )
              : const AppSvgIcon.tabler(
                  'circle',
                  size: 20,
                  color: EasySubwayAccessibleColors.disclosure,
                ),
        ),
      ),
    );
  }
}

class FacilityReportMessage extends StatelessWidget {
  const FacilityReportMessage({required this.state, super.key});

  final FacilityReportState state;

  @override
  Widget build(BuildContext context) {
    final isFailure = state.status == FacilityReportViewStatus.failure;
    final color = isFailure
        ? EasySubwayAccessibleColors.red
        : EasySubwayAccessibleColors.primary;
    final svgIconName = isFailure ? 'alert-circle' : 'circle-check';
    final shouldShowNextAction = _shouldShowFailureNextAction(state);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          container: true,
          label: state.message,
          liveRegion: true,
          child: ExcludeSemantics(
            child: Row(
              children: [
                AppSvgIcon.tabler(svgIconName, color: color, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    state.message,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: EasySubwayAccessibleColors.text,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (shouldShowNextAction) ...[
          const SizedBox(height: 8),
          Semantics(
            key: const Key('facilityReportFailureNextAction'),
            container: true,
            excludeSemantics: true,
            liveRegion: true,
            label: '도움말, $_facilityReportFailureNextAction',
            child: Text(
              _facilityReportFailureNextAction,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: EasySubwayAccessibleColors.mutedText,
                height: 1.35,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

bool _shouldShowFailureNextAction(FacilityReportState state) {
  return state.status == FacilityReportViewStatus.failure &&
      state.result == null;
}

class FacilityReportLocationMessage extends StatelessWidget {
  const FacilityReportLocationMessage({
    required this.message,
    required this.isFailure,
    super.key,
  });

  final String message;
  final bool isFailure;

  @override
  Widget build(BuildContext context) {
    final color = isFailure
        ? EasySubwayAccessibleColors.red
        : EasySubwayAccessibleColors.primary;
    final svgIconName = isFailure ? 'alert-circle' : 'circle-check';

    return Semantics(
      label: message,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Row(
          children: [
            AppSvgIcon.tabler(svgIconName, color: color, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: EasySubwayAccessibleColors.text,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

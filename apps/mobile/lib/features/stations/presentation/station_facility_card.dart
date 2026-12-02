import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../accessible_design.dart';
import '../../../core/ui/app_svg_icon.dart';
import '../../../core/ui/subway_badge.dart';
import '../domain/facility_status.dart';
import '../domain/station_models.dart';
import 'station_facility_detail_screen.dart';

class StationFacilityCard extends StatelessWidget {
  const StationFacilityCard({
    required this.facility,
    required this.station,
    required this.onReportTap,
    super.key,
  });

  final StationFacilityInfo facility;
  final StationDetail station;
  final VoidCallback onReportTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final style = _resolveFacilityStyle(facility);
    final isToilet =
        facility.type == 'TOILET' ||
        facility.type == 'ACCESSIBLE_TOILET' ||
        facility.name.contains('화장실');
    final toiletText =
        '${facility.name} ${facility.description} ${facility.floorFrom}'
            .toLowerCase();
    final isInsideGate =
        toiletText.contains('안쪽') ||
        toiletText.contains('내부') ||
        toiletText.contains('운임구역 내') ||
        toiletText.contains('승강장') ||
        toiletText.contains('게이트 안') ||
        toiletText.contains('개찰구 안') ||
        (toiletText.contains(' 안') && !toiletText.contains('안내'));

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: EasySubwayAccessibleColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(
            color: EasySubwayAccessibleColors.line,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              container: true,
              label: facility.semanticLabel,
              button: true,
              child: InkWell(
                key: Key('stationFacilityCard-${facility.id}'),
                onTap: () => _openFacilityDetail(context),
                child: ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: style.iconBgColor,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: style.iconBorderColor,
                              width: 1,
                            ),
                          ),
                          child: Center(
                            child: style.pngAsset != null
                                ? Image.asset(
                                    style.pngAsset!,
                                    key: const Key('facilityCardIcon'),
                                    width: 24,
                                    height: 24,
                                    color: style.iconColor,
                                    colorBlendMode: BlendMode.srcIn,
                                  )
                                : SvgPicture.asset(
                                    style.svgAsset,
                                    key: const Key('facilityCardIcon'),
                                    width: 24,
                                    height: 24,
                                    colorFilter: ColorFilter.mode(
                                      style.iconColor,
                                      BlendMode.srcIn,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      facility.displayName,
                                      style: textTheme.titleMedium?.copyWith(
                                        fontWeight:
                                            EasySubwayFontWeight.emphasis,
                                        color: EasySubwayAccessibleColors.text,
                                        height: 1.25,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const AppSvgIcon.tabler(
                                    'chevron-right',
                                    color: EasySubwayAccessibleColors.mutedText,
                                    size: 18,
                                  ),
                                ],
                              ),
                              if (isToilet || facility.needsAttention) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (isToilet)
                                      isInsideGate
                                          ? const SubwayBadge.primary(
                                              label: '개찰구 안쪽 (운임구역 내)',
                                              fontSize: 11,
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 3,
                                              ),
                                            )
                                          : const SubwayBadge(
                                              label: '개찰구 바깥쪽 (대합실)',
                                              fontSize: 11,
                                              padding: EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 3,
                                              ),
                                            ),
                                    if (facility.needsAttention)
                                      _facilityStatusBadge(facility),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(top: 2),
                                    child: AppSvgIcon.tabler(
                                      'map-pin',
                                      size: 15,
                                      color:
                                          EasySubwayAccessibleColors.mutedText,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      facility.locationLabel,
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: EasySubwayAccessibleColors
                                            .secondaryText,
                                        height: 1.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Divider(
              height: 1,
              thickness: 1,
              color: EasySubwayAccessibleColors.line,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 8, 2),
              child: Row(
                children: [
                  const AppSvgIcon.tabler(
                    'clock',
                    size: 14,
                    color: EasySubwayAccessibleColors.mutedText,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      container: true,
                      child: Text(
                        facility.updatedLabel,
                        style: textTheme.bodySmall?.copyWith(
                          color: EasySubwayAccessibleColors.mutedText,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ),
                  Semantics(
                    container: true,
                    label: '${facility.displayName} 시설 제보',
                    button: true,
                    onTap: onReportTap,
                    child: ExcludeSemantics(
                      child: TextButton.icon(
                        key: Key('facilityReportButton-${facility.id}'),
                        onPressed: onReportTap,
                        style: TextButton.styleFrom(
                          foregroundColor:
                              EasySubwayAccessibleColors.secondaryText,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          minimumSize: const Size(48, 48),
                        ),
                        icon: const AppSvgIcon.tabler(
                          'alert-circle',
                          size: 16,
                          color: EasySubwayAccessibleColors.secondaryText,
                        ),
                        label: const Text(
                          '시설 제보',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: EasySubwayFontWeight.regular,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _facilityStatusBadge(StationFacilityInfo facility) {
    return switch (facility.statusPresentation.severity) {
      FacilityStatusSeverity.blocked => SubwayBadge.danger(
        label: facility.statusTitle,
        iconName: 'alert-triangle',
        fontSize: 11,
        iconSize: 12,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      ),
      FacilityStatusSeverity.caution => SubwayBadge.warn(
        label: facility.statusTitle,
        iconName: 'alert-circle',
        fontSize: 11,
        iconSize: 12,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      ),
      FacilityStatusSeverity.needsInfo => SubwayBadge.primary(
        label: facility.statusTitle,
        iconName: 'info-circle',
        fontSize: 11,
        iconSize: 12,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      ),
      FacilityStatusSeverity.normal => SubwayBadge.good(
        label: facility.statusTitle,
        fontSize: 11,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      ),
    };
  }

  void _openFacilityDetail(BuildContext context) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FacilityDetailScreen(
            station: station,
            facility: facility,
            onReportTap: onReportTap,
          ),
        ),
      ),
    );
  }
}

class _FacilityStyle {
  const _FacilityStyle({
    required this.iconColor,
    required this.iconBgColor,
    required this.iconBorderColor,
    required this.svgAsset,
    this.pngAsset,
  });

  final String svgAsset;
  final String? pngAsset;
  final Color iconColor;
  final Color iconBgColor;
  final Color iconBorderColor;
}

String _resolveFacilitySvg(String type) {
  return switch (type.trim().toUpperCase()) {
    'ELEVATOR' => 'assets/icons/elevator.svg',
    'ESCALATOR' => 'assets/icons/escalator.svg',
    'ACCESSIBLE_TOILET' => 'assets/icons/diabled_toilet.svg',
    'TOILET' => 'assets/icons/toilet.svg',
    'NURSING_ROOM' => 'assets/icons/nursing.svg',
    'LOST_ITEM' || 'LOST_AND_FOUND' => 'assets/icons/lost_item.svg',
    'WHEELCHAIR_CHARGER' || 'CHARGER' || 'CHARGE' => 'assets/icons/charge.svg',
    'CUSTOMER_CENTER' || 'STATION_OFFICE' => 'assets/icons/tabler/headset.svg',
    _ => 'assets/icons/tabler/info-circle.svg',
  };
}

String? _resolveFacilityPng(String type) {
  return switch (type.trim().toUpperCase()) {
    'WHEELCHAIR_LIFT' || 'RAMP' => 'assets/icons/wheelchair.png',
    _ => null,
  };
}

_FacilityStyle _resolveFacilityStyle(StationFacilityInfo facility) {
  final svgAsset = _resolveFacilitySvg(facility.type);
  final pngAsset = _resolveFacilityPng(facility.type);

  return switch (facility.statusPresentation.severity) {
    FacilityStatusSeverity.blocked => _FacilityStyle(
      svgAsset: svgAsset,
      pngAsset: pngAsset,
      iconColor: EasySubwayAccessibleColors.red,
      iconBgColor: EasySubwayAccessibleColors.surfaceSubtle,
      iconBorderColor: EasySubwayAccessibleColors.line,
    ),
    FacilityStatusSeverity.caution => _FacilityStyle(
      svgAsset: svgAsset,
      pngAsset: pngAsset,
      iconColor: EasySubwayAccessibleColors.amber,
      iconBgColor: EasySubwayAccessibleColors.surfaceSubtle,
      iconBorderColor: EasySubwayAccessibleColors.line,
    ),
    FacilityStatusSeverity.needsInfo => _FacilityStyle(
      svgAsset: svgAsset,
      pngAsset: pngAsset,
      iconColor: EasySubwayAccessibleColors.needsInfo,
      iconBgColor: EasySubwayAccessibleColors.surfaceSubtle,
      iconBorderColor: EasySubwayAccessibleColors.line,
    ),
    FacilityStatusSeverity.normal => _FacilityStyle(
      svgAsset: svgAsset,
      pngAsset: pngAsset,
      iconColor: EasySubwayAccessibleColors.primary,
      iconBgColor: EasySubwayAccessibleColors.surfaceBrandChrome,
      iconBorderColor: EasySubwayAccessibleColors.line,
    ),
  };
}

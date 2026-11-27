/// 보행 프리셋 선택 공용 컴포넌트.
///
/// 온보딩 step0와 설정·길찾기 진입점이 같은 행 위젯(`MobilityPresetRow`)과
/// 바텀시트(`showMobilityPresetSheet`)를 공유한다. 무채색만 사용하고 Card·그림자·
/// gradient·리플을 두지 않는다(#1703 디자인 제약).
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../accessible_design.dart';
import '../../core/ui/selectable_option_row.dart';
import '../../design_tokens.dart';
import 'mobility_preset_labels.dart';
import 'mobility_profile_policy.dart';

/// 프리셋 선택 바텀시트. 다른 프리셋을 고르면 그 프리셋을 반환하고, 취소·재선택이
/// 없으면 null을 반환한다.
Future<MobilityPreset?> showMobilityPresetSheet(
  BuildContext context, {
  required MobilityPreset current,
}) {
  return showModalBottomSheet<MobilityPreset>(
    context: context,
    isScrollControlled: true,
    backgroundColor: EasySubwayAccessibleColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(EasySubwayRadius.control),
      ),
    ),
    builder: (sheetContext) {
      final textTheme = Theme.of(sheetContext).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: EasySubwaySpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  key: const Key('presetSheetDragHandle'),
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: EasySubwaySpacing.sm),
                  decoration: const ShapeDecoration(
                    color: EasySubwayAccessibleColors.line,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.all(Radius.circular(2)),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  EasySubwaySpacing.xl,
                  EasySubwaySpacing.sm,
                  EasySubwaySpacing.xl,
                  EasySubwaySpacing.sm,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    '이동 조건',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: EasySubwayFontWeight.emphasis,
                      color: EasySubwayAccessibleColors.text,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (
                        var i = 0;
                        i < mobilityPresetDisplayOrder.length;
                        i++
                      ) ...[
                        if (i != 0)
                          const Divider(
                            height: 1,
                            thickness: 1,
                            color: EasySubwayAccessibleColors.line,
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: EasySubwaySpacing.xl,
                          ),
                          child: MobilityPresetRow(
                            preset: mobilityPresetDisplayOrder[i],
                            selected: mobilityPresetDisplayOrder[i] == current,
                            showDescription: true,
                            onTap: () => Navigator.of(
                              sheetContext,
                            ).pop(mobilityPresetDisplayOrder[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// 단일 프리셋 행. 온보딩·시트가 공유한다. 무채색 라인 아이콘 + 표시명(+부가설명).
/// 선택 시 우측 체크. 리플 방지를 위해 GestureDetector(opaque)를 쓴다.
class MobilityPresetRow extends StatelessWidget {
  const MobilityPresetRow({
    required this.preset,
    required this.selected,
    required this.onTap,
    this.showDescription = false,
    this.showBrandRadio = false,
    super.key,
  });

  final MobilityPreset preset;
  final bool selected;
  final VoidCallback onTap;

  /// true면 표시명 아래 부가설명도 노출한다(온보딩·시트).
  final bool showDescription;

  /// true면 온보딩용 보라색 원형 선택 표시를 쓴다.
  final bool showBrandRadio;

  @override
  Widget build(BuildContext context) {
    return AccessibleSelectableOptionRow(
      controlKey: Key('mobilityPresetRow-${preset.name}'),
      svgIconName: mobilityPresetSvgIcon(preset),
      title: mobilityPresetDisplayName(preset),
      description: mobilityPresetDescription(preset),
      selected: selected,
      onTap: () {
        unawaited(HapticFeedback.selectionClick());
        onTap();
      },
      showDescription: showDescription,
      showBrandRadio: showBrandRadio,
      radioKey: Key('mobilityPresetRadio-${preset.name}'),
      checkKey: Key('mobilityPresetCheck-${preset.name}'),
    );
  }
}

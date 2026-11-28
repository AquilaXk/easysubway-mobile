import 'package:easysubway_mobile/accessible_design.dart';
import 'package:easysubway_mobile/features/support/presentation/support_access_screen.dart';
import 'package:easysubway_mobile/features/support/support_access.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../user_copy_guard.dart';

class _NoopLauncher implements SupportAccessLauncher {
  const _NoopLauncher();

  @override
  Future<bool> open(Uri uri) async => false;
}

void main() {
  testWidgets(
    'SupportAccessScreen은 주요 기능 안내와 문의·서비스 정보 진입을 제공하고 금지 문구를 쓰지 않는다',
    (tester) async {
      var inquiryTapped = false;
      var serviceInfoTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: SupportAccessScreen(
            accessInfo: const SupportAccessInfo(
              privacyPolicyUrl: 'https://easysubway.example/privacy',
              supportEmail: 'support@easysubway.example',
              dataDeletionEmail: 'privacy@easysubway.example',
            ),
            launcher: const _NoopLauncher(),
            userDataDeletionAccessItem: null,
            onOpenInquiry: () => inquiryTapped = true,
            onOpenServiceInfo: () => serviceInfoTapped = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('supportSection-guide')), findsOneWidget);
      expect(find.text('주요 기능 안내'), findsOneWidget);
      expect(find.text('노선도와 역 둘러보기'), findsOneWidget);
      expect(find.text('이동 조건 맞춤 길찾기'), findsOneWidget);
      expect(find.text('고장 시설 제보하기'), findsOneWidget);
      expect(find.byKey(const Key('supportSection-links')), findsOneWidget);
      expect(find.byKey(const Key('supportSection-privacy')), findsOneWidget);

      expectNoForbiddenUserCopy(tester);

      await tester.tap(find.byKey(const Key('supportGuideInquiryItem')));
      await tester.pump();
      expect(inquiryTapped, isTrue);

      await tester.tap(find.byKey(const Key('supportGuideServiceInfoItem')));
      await tester.pump();
      expect(serviceInfoTapped, isTrue);
    },
  );

  testWidgets('SupportAccessScreen AppBar는 고대비 모드에서 고대비 전경·배경을 따른다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          appBarTheme: const AppBarTheme(
            backgroundColor: Colors.white,
            foregroundColor: EasySubwayAccessibleColors.highContrastText,
          ),
        ),
        home: const MediaQuery(
          data: MediaQueryData(highContrast: true),
          child: SupportAccessScreen(
            accessInfo: SupportAccessInfo(
              privacyPolicyUrl: '',
              supportEmail: '',
              dataDeletionEmail: '',
            ),
            launcher: _NoopLauncher(),
            userDataDeletionAccessItem: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final appBar = tester.widget<AppBar>(
      find.byKey(const Key('supportAccessAppBar')),
    );
    expect(appBar.backgroundColor, Colors.white);
    expect(appBar.foregroundColor, EasySubwayAccessibleColors.highContrastText);
  });
}

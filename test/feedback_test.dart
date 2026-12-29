import 'package:domas/features/feedback/feedback.dart';
import 'package:domas/features/auth/application/auth_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  test('Tautan privat tidak disertakan dalam masukan', () {
    expect(feedbackPage(Uri.parse('/guest/bill/secret?email=test')), 'guest');
    expect(feedbackPage(Uri.parse('/teman/private')), 'teman');
    expect(feedbackPage(Uri.parse('/unknown')), 'domas');
  });
  testWidgets('Goyangan membuka satu formulir dan tidak mengirim otomatis', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('DOMAS')),
        ),
      ],
    );
    addTearDown(router.dispose);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [supabaseClientProvider.overrideWithValue(null)],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) =>
              FeedbackListener(router: router, child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    void shake() {
      tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'domas/feedback',
        const StandardMethodCodec().encodeMethodCall(const MethodCall('shake')),
        (_) {},
      );
    }

    shake();
    await tester.pumpAndSettle();
    shake();
    await tester.pumpAndSettle();
    expect(find.text('Beri masukan'), findsOneWidget);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    final left = tester.getCenter(find.text('Masalah'));
    await tester.tap(find.text('Saran'));
    await tester.pumpAndSettle();
    expect(tester.getCenter(find.text('Masalah')), left);
    await tester.tap(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byTooltip('Salin')).dy,
      lessThanOrEqualTo(340),
    );
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Salin'));
    await tester.pumpAndSettle();
    expect(find.text('Tulis masukan terlebih dahulu.'), findsOneWidget);
    await tester.tap(find.byTooltip('Batal'));
    await tester.pumpAndSettle();
    expect(find.text('Beri masukan'), findsNothing);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sport_league/core/router/app_route.dart';

void main() {
  testWidgets('no iPhone, deslizar da borda volta a tela', (tester) async {
    final router = GoRouter(
      routes: [
        AppRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('início')),
          routes: [
            AppRoute(
              path: 'mural',
              builder: (_, _) => const Scaffold(body: Text('mural')),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    router.push('/mural');
    await tester.pumpAndSettle();
    expect(find.text('mural'), findsOneWidget);

    final gesture = await tester.startGesture(const Offset(5, 300));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('mural'), findsNothing);
    expect(find.text('início'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}

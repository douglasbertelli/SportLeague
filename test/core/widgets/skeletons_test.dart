import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'package:sport_league/core/widgets/skeletons.dart';

Widget _app({bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: const Scaffold(
      body: SkeletonList(item: GameCardSkeleton(), count: 2),
    ),
  ),
);

void main() {
  testWidgets('o esqueleto anuncia "Carregando" e brilha', (tester) async {
    await tester.pumpWidget(_app());
    expect(find.bySemanticsLabel('Carregando'), findsOneWidget);
    expect(find.byType(GameCardSkeleton), findsNWidgets(2));
    final zone = tester.widget<Skeletonizer>(
      find.byWidgetPredicate((w) => w is Skeletonizer),
    );
    expect(zone.effect, isA<ShimmerEffect>());
  });

  testWidgets('com "reduzir animações", o esqueleto fica parado', (
    tester,
  ) async {
    await tester.pumpWidget(_app(reduceMotion: true));
    final zone = tester.widget<Skeletonizer>(
      find.byWidgetPredicate((w) => w is Skeletonizer),
    );
    expect(zone.effect, isA<SolidColorEffect>());
    // Sem animação, a tela assenta.
    await tester.pumpAndSettle();
  });
}

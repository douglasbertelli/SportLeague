import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/ads/presentation/ad_banner.dart';

/// Onde ficam os anúncios: índices dos `InlineAd` na lista resultante.
List<int> _adSlots(int items) {
  final result = withInlineAds([
    for (var i = 0; i < items; i++) const SizedBox(),
  ]);
  return [
    for (final (index, widget) in result.indexed)
      if (widget is InlineAd) index,
  ];
}

void main() {
  group('withInlineAds', () {
    test('lista vazia fica sem anúncio', () => expect(_adSlots(0), isEmpty));

    test('lista curta: um anúncio no fim', () {
      expect(_adSlots(1), [1]);
      expect(_adSlots(2), [2]);
    });

    test('depois do 3º item e a cada 8', () {
      expect(_adSlots(3), [3]);
      expect(_adSlots(10), [3]);
      // 3 itens, anúncio, 8 itens, anúncio...
      expect(_adSlots(11), [3, 12]);
      expect(_adSlots(20), [3, 12, 21]);
    });
  });
}

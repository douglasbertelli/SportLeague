import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../data/ads_service.dart';

/// Itens de uma lista com anúncios no meio: um depois do [first]º item (ou
/// no fim, se a lista for menor) e outro a cada [every] itens.
List<Widget> withInlineAds(
  Iterable<Widget> items, {
  int first = 3,
  int every = 8,
}) {
  final list = items.toList();
  if (list.isEmpty) return list;
  return [
    for (var i = 0; i < list.length; i++) ...[
      list[i],
      if (i + 1 == first ||
          (i + 1 > first && (i + 1 - first) % every == 0) ||
          (list.length < first && i == list.length - 1))
        const InlineAd(),
    ],
  ];
}

/// Anúncio no meio do conteúdo da tela (banner adaptativo "inline" do
/// AdMob), como mais um bloco da lista. Só para o plano Gratuito; some para
/// Premium e Vip. Não ocupa espaço até carregar, e não recarrega ao rolar a
/// lista para longe e voltar.
class InlineAd extends ConsumerStatefulWidget {
  const InlineAd({
    super.key,
    this.padding = const EdgeInsets.symmetric(vertical: 8),
  });

  /// Espaço em volta do anúncio (some junto quando não há anúncio).
  final EdgeInsetsGeometry padding;

  @override
  ConsumerState<InlineAd> createState() => _InlineAdState();
}

class _InlineAdState extends ConsumerState<InlineAd>
    with AutomaticKeepAliveClientMixin {
  BannerAd? _ad;
  AdSize? _size;
  int? _width;

  @override
  bool get wantKeepAlive => _ad != null;

  void _drop() {
    _ad?.dispose();
    _ad = null;
    _size = null;
    _width = null;
  }

  Future<void> _load(int width) async {
    _width = width;
    final unitId = Ads.bannerUnitId;
    if (unitId == null || width <= 0) return;
    if (!await Ads.ensureReady() || !mounted || _width != width) return;

    final ad = BannerAd(
      adUnitId: unitId,
      size: AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(width),
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) async {
          // A altura do inline só se sabe depois de carregar.
          final size = await (ad as BannerAd).getPlatformAdSize();
          debugPrint(
            'AdMob inline: carregado (${size?.width}x${size?.height})',
          );
          if (!mounted || !identical(_ad, ad) || size == null) return;
          setState(() => _size = size);
          updateKeepAlive();
        },
        onAdFailedToLoad: (ad, error) {
          debugPrint('AdMob inline: ${error.message}');
          ad.dispose();
          if (mounted && identical(_ad, ad)) setState(_drop);
        },
      ),
    );
    _ad?.dispose();
    _ad = ad;
    _size = null;
    await ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (!ref.watch(showAdsProvider)) {
      // Assinou (ou saiu da conta): o anúncio vai embora.
      if (_ad != null) _drop();
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.truncate();
        if (width != _width) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && width != _width) _load(width);
          });
        }
        final ad = _ad;
        final size = _size;
        if (ad == null || size == null) return const SizedBox.shrink();
        final theme = Theme.of(context);
        return Padding(
          padding: widget.padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Publicidade',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: size.width.toDouble(),
                  height: size.height.toDouble(),
                  child: AdWidget(ad: ad),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

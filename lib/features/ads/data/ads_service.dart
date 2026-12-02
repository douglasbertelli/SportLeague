import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../../core/config/env.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../plans/data/plan_repository.dart';
import '../../plans/presentation/billing_visibility.dart';
import '../../profile/domain/profile.dart';

/// Anúncios do AdMob, só no app das lojas e só para o plano Gratuito.
/// Premium e Vip (e qualquer plano pago que vier) ficam sem anúncios.
abstract final class Ads {
  /// Blocos de teste do Google (banner adaptativo).
  static const _testAndroidBanner = 'ca-app-pub-3940256099942544/9214589741';
  static const _testIosBanner = 'ca-app-pub-3940256099942544/2435281174';

  /// Bloco do banner deste aparelho, ou nulo se não há (web, desktop ou
  /// release sem o ID no env.json).
  static String? get bannerUnitId {
    if (!isStoreApp) return null;
    final configured = Platform.isIOS
        ? Env.admobIosBannerId
        : Env.admobAndroidBannerId;
    if (configured.isNotEmpty) return configured;
    if (kReleaseMode) return null;
    return Platform.isIOS ? _testIosBanner : _testAndroidBanner;
  }

  static Future<bool>? _ready;

  /// Pede o consentimento (UMP: LGPD/GDPR e, no iPhone, o aviso de
  /// rastreamento, conforme as mensagens configuradas no AdMob) e liga o
  /// SDK. `true` se já pode pedir anúncios. Roda uma vez por abertura.
  static Future<bool> ensureReady() => _ready ??= _init();

  static Future<bool> _init() async {
    try {
      final updated = Completer<void>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        ConsentRequestParameters(),
        updated.complete,
        (error) {
          debugPrint('AdMob consentimento: ${error.message}');
          updated.complete();
        },
      );
      await updated.future;
      await ConsentForm.loadAndShowConsentFormIfRequired((error) {
        if (error != null) debugPrint('AdMob formulário: ${error.message}');
      });
      if (!await ConsentInformation.instance.canRequestAds()) return false;
      await MobileAds.instance.initialize();
      return true;
    } catch (error) {
      debugPrint('AdMob: $error');
      _ready = null;
      return false;
    }
  }
}

/// Mostra anúncios para quem está logado no Gratuito. Enquanto o plano
/// carrega (ou dá erro), não mostra: quem paga nunca vê um anúncio piscar.
/// Durante o teste do Premium o plano que vale é o Premium, sem anúncios.
final showAdsProvider = Provider<bool>((ref) {
  if (Ads.bannerUnitId == null) return false;
  if (ref.watch(currentUserIdProvider) == null) return false;
  return ref.watch(planStatusProvider).value?.plan == SubscriptionPlan.free;
});

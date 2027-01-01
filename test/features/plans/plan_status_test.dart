import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/fundraisers/domain/fundraiser.dart'
    show formatMoney;
import 'package:sport_league/features/plans/domain/plan_status.dart';
import 'package:sport_league/features/profile/domain/profile.dart';

void main() {
  final free = PlanStatus.fromMap({
    'plan': 'free',
    'quotas': {
      'teams': 1,
      'championships': 1,
      'dues': 0,
      // Funcionalidade que esta versão do app não conhece (ou que saiu): ignorada.
      'advanced_formats': 0,
    },
    'usage': {'teams': 1, 'championships': 0},
  });

  test('lê o plano, os limites e o uso', () {
    expect(free.plan, SubscriptionPlan.free);
    expect(free.quota(PlanFeature.teams), 1);
    expect(free.quotas.length, 3);
  });

  test('limite zero bloqueia; limite atingido impede criar mais', () {
    expect(free.has(PlanFeature.dues), isFalse);
    expect(free.has(PlanFeature.teams), isTrue);
    expect(free.canAdd(PlanFeature.teams), isFalse);
    expect(free.canAdd(PlanFeature.championships), isTrue);
  });

  test('sem limite (nulo ou sem linha) libera tudo', () {
    final premium = PlanStatus.fromMap({
      'plan': 'premium',
      'quotas': {'teams': 5, 'championships': null},
      'usage': {'teams': 4, 'championships': 30},
    });
    expect(premium.canAdd(PlanFeature.teams), isTrue);
    expect(premium.canAdd(PlanFeature.championships), isTrue);
    expect(premium.has(PlanFeature.dues), isTrue);
    expect(PlanStatus.unrestricted.canAdd(PlanFeature.teams), isTrue);
  });

  test('Vip: lê o plano, libera tudo e ignora teste que sobrou', () {
    final elite = PlanStatus.fromMap({
      'plan': 'elite',
      'paid_plan': 'elite',
      'trial_ends_at': '2099-11-21T20:47:30.821108+00:00',
      'trial_available': false,
      'quotas': <String, dynamic>{},
      'usage': {'teams': 4, 'championships': 1},
    });
    expect(elite.plan, SubscriptionPlan.elite);
    expect(elite.plan.label, 'Vip');
    expect(elite.onTrial, isFalse);
    for (final feature in PlanFeature.values) {
      expect(elite.has(feature), isTrue);
      expect(elite.canAdd(feature), isTrue);
    }
  });

  test('Premium com teste que sobrou não está "em teste"', () {
    final premium = PlanStatus.fromMap({
      'plan': 'premium',
      'paid_plan': 'premium',
      'trial_ends_at': '2099-11-21T20:47:30.821108+00:00',
    });
    expect(premium.onTrial, isFalse);
  });

  test('de onde vem a assinatura (loja, site ou nenhuma)', () {
    PlanStatus read(Object? source) => PlanStatus.fromMap({
      'plan': 'premium',
      'paid_plan': 'premium',
      'billing_source': source,
    });
    expect(read('store').billingSource, BillingSource.store);
    expect(read('asaas').billingSource, BillingSource.asaas);
    expect(read(null).billingSource, isNull);
    expect(read('outra').billingSource, isNull);
  });

  test('teste em andamento no Gratuito continua aparecendo', () {
    final trial = PlanStatus.fromMap({
      'plan': 'premium',
      'paid_plan': 'free',
      'trial_ends_at': '2099-11-21T20:47:30Z',
    });
    expect(trial.onTrial, isTrue);
  });

  test('plano que esta versão não conhece vira Gratuito em vez de travar', () {
    expect(SubscriptionPlan.fromName('platinum'), SubscriptionPlan.free);
    expect(SubscriptionPlan.fromName('premium'), SubscriptionPlan.premium);
    expect(SubscriptionPlan.fromName('elite'), SubscriptionPlan.elite);
  });

  test('descreve os limites', () {
    expect(describeQuota(PlanFeature.teams, 1), '1 time');
    expect(describeQuota(PlanFeature.teams, 5), '5 times');
    expect(describeQuota(PlanFeature.championships, null), 'Ilimitados');
    expect(
      describeQuota(PlanFeature.teams, null, extraTeamCents: 1000),
      '+ ${formatMoney(1000)}\npor time',
    );
    expect(describeQuota(PlanFeature.teams, null), 'Ilimitados');
    expect(describeQuota(PlanFeature.dues, 0), 'Não incluso');
    expect(describeQuota(PlanFeature.dues, null), 'Incluso');
  });

  test('reconhece o erro de limite do banco', () {
    expect(
      planLimitFeature('PostgrestException(message: plan_limit:dues, ...)'),
      PlanFeature.dues,
    );
    expect(
      planLimitFeature('plan_limit:championships'),
      PlanFeature.championships,
    );
    expect(planLimitFeature('outro erro'), isNull);
  });

  test('teste do Premium: vale o Premium, assinado o Gratuito', () {
    final trial = PlanStatus.fromMap({
      'plan': 'premium',
      'paid_plan': 'free',
      'trial_ends_at': '2026-11-20T12:00:00Z',
      'trial_available': false,
      'quotas': {'dues': null},
    });
    expect(trial.plan, SubscriptionPlan.premium);
    expect(trial.paidPlan, SubscriptionPlan.free);
    expect(trial.onTrial, isTrue);
    expect(trial.has(PlanFeature.dues), isTrue);
    expect(free.onTrial, isFalse);
    expect(free.trialAvailable, isFalse);
  });

  test('preço: R\$ 30 com 1 time e R\$ 10 por time a mais', () {
    final premium = PlanPrice.fromMap({
      'plan': 'premium',
      'monthly_cents': 3000,
      'extra_team_cents': 1000,
      'trial_days': 15,
    });
    expect(premium.totalFor(0), 3000);
    expect(premium.totalFor(1), 3000);
    expect(premium.totalFor(4), 6000);
    expect(premium.trialDays, 15);
    expect(premium.isFree, isFalse);
    expect(
      PlanPrice.fromMap({
        'plan': 'free',
        'monthly_cents': 0,
        'extra_team_cents': 0,
        'trial_days': null,
      }).isFree,
      isTrue,
    );
  });

  test('campeonato bloqueado no Gratuito', () {
    const blocked = PlanStatus(
      plan: SubscriptionPlan.free,
      quotas: {PlanFeature.championships: 0},
    );
    expect(blocked.canAdd(PlanFeature.championships), isFalse);
    expect(describeQuota(PlanFeature.championships, 0), 'Não incluso');
    expect(
      planLimitMessage(PlanFeature.championships, 0),
      allOf(startsWith('Organizar campeonatos'), contains('mata-mata')),
    );
    expect(
      planLimitMessage(PlanFeature.championships, 2),
      contains('2 campeonatos em andamento'),
    );
  });

  test('lê o texto do item por plano', () {
    final row = PlanFeatureRow.fromMap({
      'plan': 'free',
      'feature': 'teams',
      'quota': 1,
      'description': '1 time completo.',
    });
    expect(row.description, '1 time completo.');
    expect(
      PlanFeatureRow.fromMap({
        'plan': 'premium',
        'feature': 'dues',
        'quota': null,
        'description': null,
      }).description,
      isNull,
    );
  });
}

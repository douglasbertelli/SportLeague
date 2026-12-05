import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/core/router/routes.dart';
import 'package:sport_league/features/profile/domain/profile.dart';
import 'package:sport_league/features/release_notes/domain/release_note.dart';

/// Novidades (tabela `release_notes`) no app.
void main() {
  group('link do site para a tela do app', () {
    test('telas que existem no app', () {
      expect(appRouteForSitePath('/caixa'), Routes.cash);
      expect(appRouteForSitePath('/times/buscar'), Routes.teamSearch);
      expect(appRouteForSitePath('/mural/'), Routes.board);
      expect(appRouteForSitePath('/vaquinha?aba=abertas'), Routes.fundraisers);
      expect(appRouteForSitePath('/convites#codigo'), Routes.teamInvites);
    });

    test('sem tela no app ou de pagamento: sem botão', () {
      expect(appRouteForSitePath(null), isNull);
      expect(appRouteForSitePath('/conta'), isNull);
      expect(appRouteForSitePath('/conta/financeiro'), isNull);
      expect(appRouteForSitePath('/jogos'), isNull);
      expect(appRouteForSitePath('/'), isNull);
    });
  });

  test('público: jogador vê só "todos"; administrador pago vê tudo', () {
    Profile profile(UserRole role, SubscriptionPlan plan) =>
        Profile(id: 'u1', fullName: 'Ana', role: role, plan: plan);

    expect(
      releaseNoteAudiences(profile(UserRole.player, SubscriptionPlan.free)),
      ['all'],
    );
    expect(
      releaseNoteAudiences(profile(UserRole.coach, SubscriptionPlan.free)),
      ['all'],
    );
    expect(
      releaseNoteAudiences(profile(UserRole.admin, SubscriptionPlan.free)),
      ['all', 'admin'],
    );
    expect(
      releaseNoteAudiences(profile(UserRole.admin, SubscriptionPlan.premium)),
      ['all', 'admin', 'paid'],
    );
    expect(
      releaseNoteAudiences(profile(UserRole.admin, SubscriptionPlan.elite)),
      ['all', 'admin', 'paid'],
    );
  });

  test('lê a linha do banco', () {
    final note = ReleaseNote.fromMap({
      'id': 'n1',
      'title': 'Caixa do time',
      'items': ['Entradas e saídas', 'Saldo do mês'],
      'link_href': '/caixa',
      'link_label': 'Abrir o caixa',
      'published_at': '2026-12-05T16:09:13.091247+00:00',
    });
    expect(note.items, ['Entradas e saídas', 'Saldo do mês']);
    expect(
      note.publishedAt.toUtc(),
      DateTime.utc(2026, 12, 5, 16, 9, 13, 91, 247),
    );
    expect(note.appRoute, Routes.cash);

    final plain = ReleaseNote.fromMap({
      'id': 'n2',
      'title': 'Ajustes',
      'items': null,
      'link_href': '/conta',
      'link_label': 'Ver plano',
      'published_at': '2026-12-05T16:09:13+00:00',
    });
    expect(plain.items, isEmpty);
    expect(plain.appRoute, isNull);
  });
}

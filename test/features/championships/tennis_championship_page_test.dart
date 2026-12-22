import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sport_league/core/supabase/supabase_providers.dart';
import 'package:sport_league/features/championships/data/championship_repository.dart';
import 'package:sport_league/features/championships/domain/championship.dart';
import 'package:sport_league/features/championships/presentation/championship_form_page.dart';
import 'package:sport_league/features/championships/presentation/championship_page.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';
import 'package:sport_league/features/teams/domain/team.dart';

import 'championship_page_test.dart' show FakeChampionshipRepository;

/// Etapa 5 da Fase 4: as telas do campeonato do tênis.
class _Repository extends FakeChampionshipRepository {
  _Repository(super.championship, super.teams);

  Championship? updated;

  @override
  Future<void> update(Championship championship) async =>
      updated = championship;
}

Championship _championship(
  ChampionshipFormat format, {
  Modality modality = Modality.tennisSingles,
}) => Championship(
  id: 'c1',
  ownerId: 'u1',
  name: 'Aberto do Clube',
  modality: modality,
  format: format,
  matchFormat: modality.sport == Sport.tennis
      ? MatchFormat.superTieBreak
      : null,
);

List<ChampionshipTeam> _entries(int count) => [
  for (var i = 1; i <= count; i++)
    ChampionshipTeam(
      id: 'e$i',
      championshipId: 'c1',
      guestTeamId: 'g$i',
      name: 'Tenista $i',
      status: EntryStatus.accepted,
    ),
];

Future<void> _pump(
  WidgetTester tester,
  _Repository repository,
  Widget page,
) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: '/page',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('Início')),
        routes: [GoRoute(path: 'page', builder: (_, _) => page)],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserIdProvider.overrideWithValue('u1'),
        championshipRepositoryProvider.overrideWithValue(repository),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  testWidgets('formulário: escolhe o formato da partida e o no-ad', (
    tester,
  ) async {
    final championship = _championship(ChampionshipFormat.knockout);
    final repository = _Repository(championship, []);
    await _pump(
      tester,
      repository,
      ChampionshipFormPage(championship: championship),
    );
    expect(find.textContaining('Recomendado: pontos corridos'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<MatchFormat>));
    await tester.pumpAndSettle();
    final other = MatchFormat.values.last;
    await tester.tap(find.text(other.label).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sem vantagem (no-ad)'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(FilledButton),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(repository.updated?.matchFormat, other);
    expect(repository.updated?.noAd, isTrue);
    expect(find.text('Início'), findsOneWidget);
  });

  testWidgets('formulário do futebol não fala do formato da partida', (
    tester,
  ) async {
    final championship = _championship(
      ChampionshipFormat.knockout,
      modality: Modality.society,
    );
    await _pump(
      tester,
      _Repository(championship, []),
      ChampionshipFormPage(championship: championship),
    );
    expect(find.text('Formato das partidas'), findsNothing);
    expect(find.textContaining('Recomendado'), findsNothing);
  });

  testWidgets('mata-mata com 5: avisa as folgas e gera 4 jogos', (
    tester,
  ) async {
    final repository = _Repository(
      _championship(ChampionshipFormat.knockout),
      _entries(5),
    );
    await _pump(
      tester,
      repository,
      const ChampionshipPage(championshipId: 'c1'),
    );
    expect(
      find.textContaining(MatchFormat.superTieBreak.label),
      findsOneWidget,
    );
    expect(find.textContaining('o recomendado é'), findsNothing);
    await tester.tap(find.text('Gerar tabela'));
    await tester.pumpAndSettle();
    expect(find.textContaining('3 folgas'), findsOneWidget);
    await tester.tap(find.text('Gerar tabela').last);
    await tester.pumpAndSettle();
    expect(repository.matches, hasLength(4));
  });

  testWidgets('mata-mata com 4: sugere pontos corridos', (tester) async {
    await _pump(
      tester,
      _Repository(_championship(ChampionshipFormat.knockout), _entries(4)),
      const ChampionshipPage(championshipId: 'c1'),
    );
    expect(find.textContaining('o recomendado é pontos'), findsOneWidget);
  });
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sport_league/core/supabase/supabase_providers.dart';
import 'package:sport_league/features/ads/data/ads_service.dart';
import 'package:sport_league/features/blocks/data/block_repository.dart';
import 'package:sport_league/features/blocks/presentation/blocked_people_page.dart';
import 'package:sport_league/features/board/data/board_repository.dart';
import 'package:sport_league/features/board/domain/board_post.dart';
import 'package:sport_league/features/board/presentation/post_page.dart';
import 'package:sport_league/features/invites/data/invite_repository.dart';
import 'package:sport_league/features/reports/domain/content_report.dart';
import 'package:sport_league/features/teams/data/team_rating_repository.dart';
import 'package:sport_league/features/teams/data/team_repository.dart';
import 'package:sport_league/features/teams/domain/team.dart';
import 'package:sport_league/features/teams/presentation/team_ratings.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _team = Team(
  id: 't1',
  ownerId: 'dono',
  name: 'Lakers',
  modalities: {Modality.society},
);

class _FakeBlocks implements BlockRepository {
  _FakeBlocks({this.people = const [], this.error});

  List<BlockedPerson> people;
  final Object? error;
  final blocked = <(ReportTarget, String)>[];

  @override
  Future<void> block(ReportTarget target, String targetId) async {
    if (error case final error?) throw error;
    blocked.add((target, targetId));
  }

  @override
  Future<List<BlockedPerson>> list() async => people;

  @override
  Future<void> unblock(String personId) async =>
      people = people.where((person) => person.id != personId).toList();
}

class _FakeRatings implements TeamRatingRepository {
  @override
  Future<bool> isActiveAthlete(String teamId, String profileId) async => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBoard implements BoardRepository {
  int commentLoads = 0;

  @override
  Future<TeamBoard> fetch(String teamId) async => TeamBoard.fromMap({
    'can_manage': false,
    'posts': [
      {
        'id': 'p1',
        'kind': 'notice',
        'body': 'Treino às 20h',
        'created_at': '2026-12-01T10:00:00Z',
        'author': {'id': 'dono', 'name': 'Carlos'},
        'read_by_me': true,
      },
    ],
  });

  @override
  Future<List<PostComment>> comments(String postId) async {
    commentLoads++;
    return [
      PostComment(
        id: 'c1',
        body: 'Ofensa',
        createdAt: DateTime(2026, 12),
        authorName: 'Bruno',
      ),
      PostComment(
        id: 'c2',
        body: 'Eu vou',
        createdAt: DateTime(2026, 12),
        authorName: 'Eu',
        mine: true,
        canDelete: true,
      ),
    ];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pump(
  WidgetTester tester,
  _FakeBlocks blocks,
  Widget home, {
  _FakeBoard? board,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        currentUserIdProvider.overrideWithValue('eu'),
        showAdsProvider.overrideWithValue(false),
        blockRepositoryProvider.overrideWithValue(blocks),
        teamRatingRepositoryProvider.overrideWithValue(_FakeRatings()),
        if (board != null) boardRepositoryProvider.overrideWithValue(board),
      ],
      child: MaterialApp(home: home),
    ),
  );
  await tester.pumpAndSettle();
}

/// Cliente que responde às tabelas com [tables].
SupabaseClient _client(
  Map<String, List<Map<String, dynamic>>> tables, {
  bool blocksFail = false,
}) => SupabaseClient(
  'http://localhost',
  'anon',
  authOptions: const AuthClientOptions(autoRefreshToken: false),
  httpClient: MockClient((request) async {
    final table = request.url.pathSegments.last;
    if (table == 'user_blocks' && blocksFail) {
      return http.Response('{"message":"x"}', 404, request: request);
    }
    return http.Response(
      jsonEncode(tables[table] ?? const []),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
      request: request,
    );
  }),
);

Map<String, dynamic> _teamRow(String id, String owner) => {
  'id': id,
  'owner_id': owner,
  'name': 'Time $id',
  'sport': 'football',
  'modalities': ['society'],
};

void main() {
  Future<void> openTeamBlock(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Mais opções'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloquear quem administra'));
    await tester.pumpAndSettle();
  }

  final menuPage = Scaffold(
    appBar: AppBar(actions: const [TeamMenuButton(team: _team)]),
  );

  testWidgets('bloquear pelo time pede confirmação', (tester) async {
    final blocks = _FakeBlocks();
    await _pump(tester, blocks, menuPage);

    await openTeamBlock(tester);
    expect(find.text('Bloquear quem administra o Lakers?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(blocks.blocked, isEmpty);

    await openTeamBlock(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Bloquear'));
    await tester.pumpAndSettle();
    expect(blocks.blocked, [(ReportTarget.team, 't1')]);
    expect(find.text('Pessoa bloqueada.'), findsOneWidget);
  });

  testWidgets('falha ao bloquear mostra a mensagem do banco', (tester) async {
    final blocks = _FakeBlocks(
      error: const PostgrestException(
        message: 'Este atleta não tem conta no app.',
        code: 'P0001',
      ),
    );
    await _pump(tester, blocks, menuPage);
    await openTeamBlock(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Bloquear'));
    await tester.pumpAndSettle();
    expect(find.text('Este atleta não tem conta no app.'), findsOneWidget);
  });

  testWidgets('comentário de outra pessoa: bloquear recarrega a conversa', (
    tester,
  ) async {
    final blocks = _FakeBlocks();
    final board = _FakeBoard();
    await _pump(
      tester,
      blocks,
      const PostPage(team: _team, postId: 'p1'),
      board: board,
    );

    // No próprio comentário, só apagar.
    await tester.ensureVisible(find.byTooltip('Opções do comentário').last);
    await tester.tap(find.byTooltip('Opções do comentário').last);
    await tester.pumpAndSettle();
    expect(find.text('Apagar'), findsOneWidget);
    expect(find.text('Denunciar'), findsNothing);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Opções do comentário').first);
    await tester.pumpAndSettle();
    expect(find.text('Denunciar'), findsOneWidget);
    expect(find.text('Apagar'), findsNothing);
    await tester.tap(find.text('Bloquear quem comentou'));
    await tester.pumpAndSettle();
    expect(find.text('Bloquear Bruno?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Bloquear'));
    await tester.pumpAndSettle();
    expect(blocks.blocked, [(ReportTarget.comment, 'c1')]);
    expect(board.commentLoads, 2);
  });

  testWidgets('o atleta denuncia e bloqueia pelo aviso, sem gerenciar', (
    tester,
  ) async {
    final blocks = _FakeBlocks();
    await _pump(
      tester,
      blocks,
      const PostPage(team: _team, postId: 'p1'),
      board: _FakeBoard(),
    );
    await tester.tap(find.byTooltip('Opções'));
    await tester.pumpAndSettle();
    expect(find.text('Fixar no topo'), findsNothing);
    expect(find.text('Denunciar'), findsOneWidget);
    await tester.tap(find.text('Bloquear quem publicou'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Bloquear'));
    await tester.pumpAndSettle();
    expect(blocks.blocked, [(ReportTarget.post, 'p1')]);
  });

  testWidgets('a lista de bloqueados desbloqueia', (tester) async {
    final blocks = _FakeBlocks(people: [(id: 'b1', name: 'Bruno')]);
    await _pump(tester, blocks, const BlockedPeoplePage());
    expect(find.text('Bruno'), findsOneWidget);
    await tester.tap(find.text('Desbloquear'));
    await tester.pumpAndSettle();
    expect(find.text('Bruno'), findsNothing);
    expect(find.textContaining('Você não bloqueou ninguém'), findsOneWidget);
  });

  group('buscas', () {
    final tables = {
      'teams': [_teamRow('a', 'bloqueado'), _teamRow('b', 'outro')],
      'profiles': [
        {'id': 'bloqueado', 'full_name': 'Bruno', 'avatar_url': null},
        {'id': 'outro', 'full_name': 'Ana', 'avatar_url': null},
      ],
      'user_blocks': [
        {'blocked_id': 'bloqueado'},
      ],
    };

    test('escondem os times e o perfil de quem foi bloqueado', () async {
      final client = _client(tables);
      final teams = await TeamRepository(client).search('');
      expect([for (final team in teams) team.id], ['b']);
      final players = await InviteRepository(client).searchPlayers('a');
      expect([for (final player in players) player.id], ['outro']);
    });

    test('continuam funcionando se os bloqueios não carregarem', () async {
      final client = _client(tables, blocksFail: true);
      expect(await TeamRepository(client).search(''), hasLength(2));
    });
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sport_league/features/athletes/data/athlete_repository.dart';
import 'package:sport_league/features/availability/data/availability_repository.dart';
import 'package:sport_league/features/championships/data/championship_repository.dart';
import 'package:sport_league/features/fundraisers/data/fundraiser_repository.dart';
import 'package:sport_league/features/games/data/opponent_repository.dart';
import 'package:sport_league/features/invites/data/invite_repository.dart';
import 'package:sport_league/features/sports/domain/sport_rules.dart';
import 'package:sport_league/features/teams/data/team_repository.dart';
import 'package:sport_league/features/venues/data/venue_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// No Dart, `.order('coluna')` sem `ascending` traz do maior para o menor (Z a
/// A), ao contrário do SQL. Aqui se confere o pedido que sai para o banco.
void main() {
  late List<Uri> requests;
  late SupabaseClient client;

  setUp(() {
    requests = [];
    client = SupabaseClient(
      'https://teste.supabase.co',
      'chave',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request.url);
        return http.Response(
          '[]',
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
  });
  tearDown(() => client.dispose());

  List<String?> orders() => [
    // Os bloqueios só filtram as buscas: não têm ordem.
    for (final url in requests)
      if (url.pathSegments.last != 'user_blocks') url.queryParameters['order'],
  ];

  const byName = 'name.asc.nullslast';

  test('atletas de A a Z', () async {
    await AthleteRepository(client).fetchByTeam('t');
    expect(orders(), [byName]);
  });

  test('times de A a Z', () async {
    final teams = TeamRepository(client);
    await teams.fetchByOwner('u');
    await teams.fetchCoached('u');
    await teams.fetchPlayed('u');
    await teams.search('');
    expect(orders(), [byName, byName, byName, byName]);
  });

  test('locais, adversários e jogadores de A a Z', () async {
    await VenueRepository(client).search('');
    final opponents = OpponentRepository(client);
    await opponents.search(
      teamId: 't',
      ownerId: 'u',
      modality: availableModalities.first,
      query: '',
    );
    await opponents.fetchGuests('u');
    expect(orders(), [byName, byName, byName, byName]);

    requests.clear();
    await InviteRepository(client).searchPlayers('ana');
    expect(orders(), ['full_name.asc.nullslast']);
  });

  test('vaquinhas abertas primeiro, as mais novas no topo', () async {
    await FundraiserRepository(client).fetchTeam('t');
    expect(orders(), ['closed.asc.nullslast,created_at.desc.nullslast']);
  });

  test('campeonato na ordem de inscrição e da tabela', () async {
    final championships = ChampionshipRepository(client);
    await championships.fetchTeams('c');
    await championships.fetchMatches('c');
    expect(orders(), [
      'created_at.asc.nullslast',
      'stage.asc.nullslast,round.asc.nullslast,slot.asc.nullslast',
    ]);
  });

  test('horários do mais cedo ao mais tarde', () async {
    await AvailabilityRepository(client).fetchByTeam('t');
    expect(orders(), [
      'starts_at.asc.nullslast,weekday.asc.nullslast,start_time.asc.nullslast',
    ]);
  });

  test('toda consulta diz se a ordem é crescente ou decrescente', () {
    final missing = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final match in RegExp(
            r'\.order\(([^)]*)\)',
          ).allMatches(file.readAsStringSync()))
            if (!match[1]!.contains('ascending:')) '${file.path}: ${match[0]}',
    ];
    expect(missing, isEmpty);
  });
}

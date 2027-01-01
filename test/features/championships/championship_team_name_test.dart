import 'package:flutter_test/flutter_test.dart';
import 'package:sport_league/features/championships/domain/championship.dart';

void main() {
  const entry = {
    'id': 'e1',
    'championship_id': 'c1',
    'name': 'Nome na inscrição',
    'status': 'accepted',
  };

  test('time da plataforma aparece com o nome atual', () {
    final team = ChampionshipTeam.fromMap({
      ...entry,
      'team_id': 't1',
      'team': {'name': 'Nome novo', 'logo_url': null, 'owner_id': 'u1'},
    });
    expect(team.name, 'Nome novo');
  });

  test('sem o time, vale o nome guardado na inscrição', () {
    final team = ChampionshipTeam.fromMap({
      ...entry,
      'guest_team_id': 'g1',
      'team': null,
    });
    expect(team.name, 'Nome na inscrição');
  });
}

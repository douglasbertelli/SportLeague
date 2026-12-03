import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../domain/team_rating.dart';

/// Avaliações dos times e a saída do jogador do time (o menu do perfil do
/// time).
class TeamRatingRepository {
  TeamRatingRepository(this._client);

  final SupabaseClient _client;

  /// Avaliações do time, das mais recentes para as mais antigas.
  Future<List<TeamRating>> list(String teamId) async {
    final rows = await _client.rpc<List<dynamic>>(
      'team_ratings_list',
      params: {'p_team': teamId},
    );
    return [
      for (final row in rows) TeamRating.fromMap(row as Map<String, dynamic>),
    ];
  }

  /// Cria ou muda a avaliação de [profileId] (o banco só aceita atleta ativo
  /// do time).
  Future<void> save({
    required String teamId,
    required String profileId,
    required Map<RatingCriterion, int> scores,
    String? comment,
  }) => _client.from('team_ratings').upsert({
    'team_id': teamId,
    'profile_id': profileId,
    for (final MapEntry(key: criterion, value: score) in scores.entries)
      criterion.column: score,
    'comment': switch (comment?.trim()) {
      final text? when text.isNotEmpty => text,
      _ => null,
    },
  });

  /// Se [profileId] é atleta ativo do time (quem pode avaliar e sair).
  Future<bool> isActiveAthlete(String teamId, String profileId) async {
    final row = await _client
        .from('team_players')
        .select('id')
        .eq('team_id', teamId)
        .eq('profile_id', profileId)
        .isFilter('inactive_at', null)
        .maybeSingle();
    return row != null;
  }

  /// O jogador logado sai do time: fica inativo, sem a conta, e o dono e os
  /// técnicos são avisados.
  Future<void> leave(String teamId) =>
      _client.rpc<void>('leave_team', params: {'p_team': teamId});
}

final teamRatingRepositoryProvider = Provider<TeamRatingRepository>(
  (ref) => TeamRatingRepository(ref.watch(supabaseClientProvider)),
);

/// Avaliações do time.
final teamRatingsProvider = FutureProvider.autoDispose
    .family<List<TeamRating>, String>(
      (ref, teamId) => ref.watch(teamRatingRepositoryProvider).list(teamId),
    );

/// Se o usuário logado é atleta ativo do time.
final isActiveAthleteProvider = FutureProvider.autoDispose.family<bool, String>(
  (ref, teamId) async {
    final userId = ref.watch(currentUserIdProvider);
    if (userId == null) return false;
    return ref
        .watch(teamRatingRepositoryProvider)
        .isActiveAthlete(teamId, userId);
  },
);

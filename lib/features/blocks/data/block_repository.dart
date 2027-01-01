import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../reports/domain/content_report.dart';

/// Pessoa bloqueada, como quem bloqueou a conhece (nome dela ou do time).
typedef BlockedPerson = ({String id, String name});

/// Ids de quem o usuário bloqueou, para tirar das buscas. Se a consulta
/// falhar, a busca continua sem o filtro; o banco barra o contato do mesmo
/// jeito.
Future<Set<String>> fetchBlockedIds(SupabaseClient client) async {
  try {
    final rows = await client.from('user_blocks').select('blocked_id');
    return {for (final row in rows) row['blocked_id'] as String};
  } catch (error) {
    debugPrint('Bloqueios: $error');
    return const {};
  }
}

/// Bloqueio de pessoas: quem administra um time, um atleta com conta ou o
/// autor de um aviso ou comentário do mural.
class BlockRepository {
  BlockRepository(this._client);

  final SupabaseClient _client;

  /// Bloqueia a pessoa por trás do conteúdo (função do banco, que também tira
  /// os convites pendentes e o "seguir" entre os dois).
  Future<void> block(ReportTarget target, String targetId) => _client.rpc<void>(
    'block_person',
    params: {'p_target_type': target.name, 'p_target_id': targetId},
  );

  /// Quem o usuário bloqueou, em ordem alfabética.
  Future<List<BlockedPerson>> list() async {
    final rows = await _client
        .from('user_blocks')
        .select('blocked_id, name')
        .order('name', ascending: true);
    return [
      for (final row in rows)
        (id: row['blocked_id'] as String, name: row['name'] as String),
    ];
  }

  Future<void> unblock(String personId) =>
      _client.from('user_blocks').delete().eq('blocked_id', personId);
}

final blockRepositoryProvider = Provider<BlockRepository>(
  (ref) => BlockRepository(ref.watch(supabaseClientProvider)),
);

final blockedPeopleProvider = FutureProvider.autoDispose<List<BlockedPerson>>(
  (ref) => ref.watch(blockRepositoryProvider).list(),
);

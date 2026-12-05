import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../profile/data/profile_repository.dart';
import '../../profile/domain/profile.dart';
import '../domain/release_note.dart';

/// Quantas cabem no aviso ao abrir; as outras ficam na tela Novidades.
const releaseNotesSheetLimit = 3;

class ReleaseNoteRepository {
  ReleaseNoteRepository(this._client);

  final SupabaseClient _client;

  static const _columns =
      'id, title, items, link_href, link_label, published_at';

  /// Novidades do app para [profile], mais novas primeiro. Com [after], só
  /// as publicadas depois. A RLS só entrega as publicadas.
  Future<List<ReleaseNote>> list(
    Profile profile, {
    DateTime? after,
    int limit = 50,
  }) async {
    var query = _client
        .from('release_notes')
        .select(_columns)
        .inFilter('platform', ['all', 'app'])
        .inFilter('audience', releaseNoteAudiences(profile));
    if (after != null) {
      query = query.gt('published_at', after.toUtc().toIso8601String());
    }
    final rows = await query
        .order('published_at', ascending: false)
        .limit(limit);
    return rows.map(ReleaseNote.fromMap).toList();
  }

  /// Até quando a pessoa já viu as novidades (vale para o site e o app).
  Future<DateTime?> lastSeen(String profileId) async {
    final row = await _client
        .from('profiles')
        .select('last_seen_release_at')
        .eq('id', profileId)
        .maybeSingle();
    final value = row?['last_seen_release_at'] as String?;
    return value == null ? null : DateTime.parse(value);
  }

  /// O que [profile] ainda não viu, para o aviso ao abrir: até
  /// [releaseNotesSheetLimit] e se há mais. Vazio em qualquer erro (sem rede,
  /// por exemplo): o aviso só não aparece.
  Future<({List<ReleaseNote> notes, bool more})> unseen(Profile profile) async {
    const empty = (notes: <ReleaseNote>[], more: false);
    try {
      final seen = await lastSeen(profile.id);
      if (seen == null) return empty;
      final notes = await list(
        profile,
        after: seen,
        limit: releaseNotesSheetLimit + 1,
      );
      return (
        notes: notes.take(releaseNotesSheetLimit).toList(),
        more: notes.length > releaseNotesSheetLimit,
      );
    } catch (_) {
      return empty;
    }
  }

  /// O que foi publicado até agora fica visto (a hora vem do banco).
  Future<void> markSeen() => _client.rpc('mark_release_notes_seen');
}

final releaseNoteRepositoryProvider = Provider<ReleaseNoteRepository>(
  (ref) => ReleaseNoteRepository(ref.watch(supabaseClientProvider)),
);

/// O histórico (tela Novidades).
final releaseNotesProvider = FutureProvider.autoDispose<List<ReleaseNote>>((
  ref,
) async {
  final profile = await ref.watch(currentProfileProvider.future);
  if (profile == null) return const [];
  return ref.read(releaseNoteRepositoryProvider).list(profile);
});

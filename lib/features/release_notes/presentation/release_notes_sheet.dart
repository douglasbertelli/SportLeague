import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../profile/data/profile_repository.dart';
import '../data/release_note_repository.dart';
import 'release_note_view.dart';

/// Ao abrir o app: mostra num bottom sheet as novidades que a pessoa ainda
/// não viu (no site ou no app). Fechar de qualquer jeito marca como visto.
Future<void> offerReleaseNotes(BuildContext context, WidgetRef ref) async {
  // Lidos antes de esperar: a tela pode sair enquanto o aviso está aberto.
  final repository = ref.read(releaseNoteRepositoryProvider);
  final profile = ref.read(currentProfileProvider).value;
  if (profile == null) return;
  final unseen = await repository.unseen(profile);
  if (unseen.notes.isEmpty || !context.mounted) return;
  final router = GoRouter.of(context);
  final next = await showAppSheet<String>(
    context,
    builder: (context) => AppSheet(
      title: 'O que mudou no SportLeague',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, note) in unseen.notes.indexed) ...[
            if (index > 0) const SizedBox(height: 20),
            ReleaseNoteView(
              note: note,
              onOpen: (route) => Navigator.of(context).pop(route),
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Entendi'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(Routes.releaseNotes),
          child: Text(
            unseen.more ? 'Ver todas as novidades' : 'Histórico de novidades',
          ),
        ),
      ],
    ),
  );
  // Uma falha só faz o aviso voltar na próxima vez.
  try {
    await repository.markSeen();
  } catch (_) {}
  // Abre a tela escolhida só depois de o aviso fechar.
  if (next != null) router.push(next);
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/skeletons.dart';
import '../data/release_note_repository.dart';
import 'release_note_view.dart';

/// Histórico das novidades do SportLeague (menu lateral).
class ReleaseNotesPage extends ConsumerWidget {
  const ReleaseNotesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(releaseNotesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Novidades')),
      body: notes.when(
        loading: () => const SkeletonList(
          item: SkeletonBlock(height: 120),
          spacing: 12,
          count: 4,
        ),
        error: (_, _) => Center(
          child: TextButton.icon(
            onPressed: () => ref.invalidate(releaseNotesProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Erro ao carregar. Tentar novamente'),
          ),
        ),
        data: (notes) => notes.isEmpty
            ? const EmptyState(
                icon: Icons.auto_awesome_outlined,
                title: 'Nenhuma novidade ainda',
                message: 'As melhorias do SportLeague aparecem aqui.',
              )
            : RefreshIndicator(
                onRefresh: () => ref.refresh(releaseNotesProvider.future),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: notes.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, index) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: ReleaseNoteView(note: notes[index]),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

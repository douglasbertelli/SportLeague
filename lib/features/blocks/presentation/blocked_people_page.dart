import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../data/block_repository.dart';

/// Quem o usuário bloqueou, com a opção de desbloquear.
class BlockedPeoplePage extends ConsumerStatefulWidget {
  const BlockedPeoplePage({super.key});

  @override
  ConsumerState<BlockedPeoplePage> createState() => _BlockedPeoplePageState();
}

class _BlockedPeoplePageState extends ConsumerState<BlockedPeoplePage> {
  String? _busyId;

  Future<void> _unblock(BlockedPerson person) async {
    setState(() => _busyId = person.id);
    try {
      await ref.read(blockRepositoryProvider).unblock(person.id);
      if (!mounted) return;
      ref.invalidate(blockedPeopleProvider);
      showErrorSnackBar(context, '${person.name} foi desbloqueado(a).');
    } catch (error) {
      if (mounted) showErrorSnackBar(context, friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Pessoas bloqueadas')),
      body: ref
          .watch(blockedPeopleProvider)
          .when(
            skipLoadingOnRefresh: true,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => Center(
              child: TextButton.icon(
                onPressed: () => ref.invalidate(blockedPeopleProvider),
                icon: const Icon(Icons.refresh),
                label: const Text('Erro ao carregar. Tentar novamente'),
              ),
            ),
            data: (people) => people.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        'Você não bloqueou ninguém. Para bloquear, abra o '
                        'perfil do time ou do atleta e toque em Mais opções.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final person in people)
                        ListTile(
                          leading: const Icon(Icons.block),
                          title: Text(person.name),
                          trailing: TextButton(
                            onPressed: _busyId == null
                                ? () => _unblock(person)
                                : null,
                            child: const Text('Desbloquear'),
                          ),
                        ),
                    ],
                  ),
          ),
    );
  }
}

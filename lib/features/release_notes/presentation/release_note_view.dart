import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../domain/release_note.dart';

/// Uma novidade: título, data, tópicos e o botão para a tela nova (se ela
/// existir no app). Com [onOpen], o botão entrega a rota em vez de abrir
/// (o aviso fecha e abre depois).
class ReleaseNoteView extends StatelessWidget {
  const ReleaseNoteView({super.key, required this.note, this.onOpen});

  final ReleaseNote note;
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final route = note.appRoute;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(note.title, style: theme.textTheme.titleMedium),
        Text(
          DateFormat("d 'de' MMMM 'de' y", 'pt_BR').format(note.publishedAt),
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        for (final item in note.items)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7, right: 10),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    item,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ),
              ],
            ),
          ),
        if (route != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: OutlinedButton(
              onPressed: () =>
                  onOpen != null ? onOpen!(route) : context.push(route),
              child: Text(note.linkLabel!),
            ),
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/loading_button.dart';
import '../../blocks/presentation/block_action.dart';
import '../../invites/data/invite_repository.dart';
import '../../notifications/domain/app_notification.dart' show timeAgo;
import '../../reports/domain/content_report.dart';
import '../../reports/presentation/report_sheet.dart';
import '../data/team_rating_repository.dart';
import '../data/team_repository.dart';
import '../domain/team.dart';
import '../domain/team_rating.dart';
import 'team_logo.dart' show initialOf;

/// Botão ⋮ do perfil do time (quem não administra o time): abre as opções
/// num bottom sheet. O atleta do time avalia ou sai; todos podem
/// denunciar e bloquear.
class TeamMenuButton extends ConsumerWidget {
  const TeamMenuButton({super.key, required this.team});

  final Team team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      tooltip: 'Mais opções',
      icon: const Icon(Icons.more_vert),
      onPressed: () => _open(context, ref),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final teamId = team.id!;
    // Já carregado ao abrir o perfil; se falhar, só a denúncia aparece.
    final athlete = await ref
        .read(isActiveAthleteProvider(teamId).future)
        .catchError((_) => false);
    if (!context.mounted) return;
    final option = await showAppSheet<_TeamOption>(
      context,
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        return AppSheet(
          title: team.name,
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (athlete) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.star_outline),
                  title: const Text('Avaliar time'),
                  subtitle: const Text('Organização, pontualidade e fair play'),
                  onTap: () => Navigator.pop(context, _TeamOption.rate),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.logout),
                  iconColor: colors.error,
                  textColor: colors.error,
                  title: const Text('Sair do time'),
                  onTap: () => Navigator.pop(context, _TeamOption.leave),
                ),
              ],
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Denunciar time'),
                onTap: () => Navigator.pop(context, _TeamOption.report),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.block),
                title: const Text('Bloquear quem administra'),
                onTap: () => Navigator.pop(context, _TeamOption.block),
              ),
            ],
          ),
        );
      },
    );
    if (option == null || !context.mounted) return;
    switch (option) {
      case _TeamOption.rate:
        await showTeamRatingSheet(context, team: team);
      case _TeamOption.leave:
        await _leave(context, ref);
      case _TeamOption.report:
        await showReportSheet(
          context,
          target: ReportTarget.team,
          targetId: teamId,
        );
      case _TeamOption.block:
        await confirmAndBlock(
          context,
          ref,
          target: ReportTarget.team,
          targetId: teamId,
          name: team.name,
        );
    }
  }

  Future<void> _leave(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Sair do ${team.name}?',
      message:
          'Você deixa de ver os jogos, o mural e o caixa do time. Seus '
          'números e presenças continuam no histórico do time, e o '
          'administrador é avisado. Para voltar, é preciso um novo convite.',
      confirmLabel: 'Sair do time',
      confirmIcon: Icons.logout,
      cancelLabel: 'Ficar',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await ref.read(teamRatingRepositoryProvider).leave(team.id!);
      ref
        ..invalidate(isActiveAthleteProvider(team.id!))
        ..invalidate(myPlayerTeamsProvider)
        ..invalidate(myTeamsProvider)
        ..invalidate(selectedTeamProvider);
      if (context.mounted) {
        showErrorSnackBar(context, 'Você saiu do ${team.name}.');
      }
    } catch (error) {
      if (context.mounted) {
        showErrorSnackBar(context, friendlyErrorMessage(error));
      }
    }
  }
}

enum _TeamOption { rate, leave, report, block }

/// Abre a avaliação do time (a do usuário, se já avaliou, vem preenchida).
Future<void> showTeamRatingSheet(
  BuildContext context, {
  required Team team,
}) async {
  final saved = await showAppSheet<bool>(
    context,
    builder: (_) => TeamRatingSheet(team: team),
  );
  if (saved == true && context.mounted) {
    showErrorSnackBar(context, 'Avaliação salva. Obrigado!');
  }
}

/// Estrelas de cada critério, comentário opcional e Salvar.
class TeamRatingSheet extends ConsumerStatefulWidget {
  const TeamRatingSheet({super.key, required this.team});

  final Team team;

  @override
  ConsumerState<TeamRatingSheet> createState() => _TeamRatingSheetState();
}

class _TeamRatingSheetState extends ConsumerState<TeamRatingSheet> {
  final _comment = TextEditingController();
  final _scores = <RatingCriterion, int>{};
  bool _filled = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  /// A avaliação que o usuário já deu, uma vez, quando as avaliações chegam.
  void _fill(List<TeamRating> ratings) {
    if (_filled) return;
    _filled = true;
    final userId = ref.read(currentUserIdProvider);
    final mine = ratings.where((r) => r.profileId == userId).firstOrNull;
    if (mine == null) return;
    _scores.addAll(mine.scores);
    _comment.text = mine.comment ?? '';
  }

  Future<void> _save() async {
    if (_scores.length < RatingCriterion.values.length) {
      setState(() => _error = 'Dê as estrelas dos três critérios.');
      return;
    }
    final userId = ref.read(currentUserIdProvider);
    if (userId == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(teamRatingRepositoryProvider)
          .save(
            teamId: widget.team.id!,
            profileId: userId,
            scores: Map.of(_scores),
            comment: _comment.text,
          );
      ref.invalidate(teamRatingsProvider(widget.team.id!));
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = friendlyErrorMessage(error);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ratings = ref.watch(teamRatingsProvider(widget.team.id!));
    if (ratings.value case final list?) _fill(list);
    final error = _error;
    return AppSheet(
      title: 'Avaliar ${widget.team.name}',
      message: 'Sua avaliação aparece no perfil do time, com o seu nome.',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final criterion in RatingCriterion.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      criterion.label,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  StarPicker(
                    label: criterion.label,
                    value: _scores[criterion],
                    onChanged: _saving
                        ? null
                        : (value) => setState(() {
                            _scores[criterion] = value;
                            _error = null;
                          }),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _comment,
            enabled: !_saving,
            maxLength: 500,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Comentário (opcional)',
              alignLabelWithHint: true,
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
        ],
      ),
      actions: [
        LoadingButton(
          loading: _saving,
          onPressed: _save,
          label: 'Salvar avaliação',
        ),
        const SheetBackButton(),
      ],
    );
  }
}

/// Cinco estrelas para tocar; [value] nulo, nenhuma marcada.
class StarPicker extends StatelessWidget {
  const StarPicker({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int? value;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final value = this.value ?? 0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var star = 1; star <= 5; star++)
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: '$label: $star de 5',
            isSelected: star <= value,
            onPressed: onChanged == null ? null : () => onChanged!(star),
            icon: Icon(
              star <= value ? Icons.star_rounded : Icons.star_outline_rounded,
              color: star <= value ? Colors.amber : colors.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

/// Estrelas só para ver, com meia estrela (ex.: 4,5).
class StarsView extends StatelessWidget {
  const StarsView({super.key, required this.value, this.size = 18});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final empty = Theme.of(context).colorScheme.onSurfaceVariant;
    return ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var star = 1; star <= 5; star++)
            Icon(
              value >= star
                  ? Icons.star_rounded
                  : value >= star - 0.5
                  ? Icons.star_half_rounded
                  : Icons.star_outline_rounded,
              size: size,
              color: value >= star - 0.5 ? Colors.amber : empty,
            ),
        ],
      ),
    );
  }
}

/// Avaliações no perfil do time: a média geral, a de cada critério e os
/// comentários com o nome de quem avaliou. O atleta do time avalia dali
/// também.
class TeamRatingsSection extends ConsumerWidget {
  const TeamRatingsSection({super.key, required this.team});

  final Team team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamId = team.id!;
    final ratings = ref.watch(teamRatingsProvider(teamId)).value;
    // Sem as avaliações (carregando ou erro), a seção não aparece.
    if (ratings == null) return const SizedBox.shrink();
    final athlete = ref.watch(isActiveAthleteProvider(teamId)).value ?? false;
    final userId = ref.watch(currentUserIdProvider);
    final rated = ratings.any((r) => r.profileId == userId);
    final summary = TeamRatingSummary(ratings);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text('Avaliações', style: theme.textTheme.titleMedium),
              ),
              if (athlete)
                TextButton.icon(
                  onPressed: () => showTeamRatingSheet(context, team: team),
                  icon: Icon(rated ? Icons.edit_outlined : Icons.star_outline),
                  label: Text(rated ? 'Mudar a minha' : 'Avaliar'),
                ),
            ],
          ),
        ),
        if (summary.overall case final overall?) ...[
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Semantics(
                    label:
                        'Nota ${formatRating(overall)} de 5, '
                        '${summary.count} '
                        '${summary.count == 1 ? 'avaliação' : 'avaliações'}',
                    child: ExcludeSemantics(
                      child: Column(
                        children: [
                          Text(
                            formatRating(overall),
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          StarsView(value: overall),
                          const SizedBox(height: 4),
                          Text(
                            '${summary.count} '
                            '${summary.count == 1 ? 'avaliação' : 'avaliações'}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      children: [
                        for (final criterion in RatingCriterion.values)
                          CriterionBar(
                            label: criterion.label,
                            value: summary.averageOf(criterion)!,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final rating in ratings) _RatingTile(rating: rating),
        ] else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              athlete
                  ? 'Ainda sem avaliações. Seja o primeiro a avaliar o time.'
                  : 'Ainda sem avaliações.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// "Organização ▬▬▬▬▭ 4,2".
class CriterionBar extends StatelessWidget {
  const CriterionBar({super.key, required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$label: ${formatRating(value)} de 5',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                child: Text(label, style: theme.textTheme.bodySmall),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: value / 5,
                    minHeight: 6,
                    color: Colors.amber,
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatRating(value),
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Uma avaliação: quem avaliou, as estrelas (média dos critérios), quando e
/// o comentário.
class _RatingTile extends StatelessWidget {
  const _RatingTile({required this.rating});

  final TeamRating rating;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatarUrl = rating.avatarUrl;
    final updatedAt = rating.updatedAt;
    final comment = rating.comment;
    return ListTile(
      leading: CircleAvatar(
        backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
        child: avatarUrl == null ? Text(initialOf(rating.author) ?? '?') : null,
      ),
      title: Row(
        children: [
          Flexible(child: Text(rating.author, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 8),
          Semantics(
            label: '${formatRating(rating.average)} de 5',
            child: StarsView(value: rating.average, size: 14),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (comment != null) ...[
            const SizedBox(height: 4),
            Text(comment, style: theme.textTheme.bodyMedium),
          ],
          if (updatedAt != null) ...[
            const SizedBox(height: 4),
            Text(timeAgo(updatedAt), style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}

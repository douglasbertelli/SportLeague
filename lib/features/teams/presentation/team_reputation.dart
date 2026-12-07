import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/loading_button.dart';
import '../../notifications/domain/app_notification.dart' show timeAgo;
import '../data/opponent_rating_repository.dart';
import '../domain/opponent_rating.dart';
import '../domain/team.dart';
import '../domain/team_rating.dart';
import 'team_logo.dart';
import 'team_ratings.dart' show CriterionBar, StarPicker, StarsView;

/// Círculo da reputação: o progresso vai de 0 a 10 e a nota fica no meio.
/// Sem nota (nenhuma avaliação), o círculo fica vazio com um traço.
class ReputationRing extends StatelessWidget {
  const ReputationRing({super.key, required this.score, this.size = 96});

  /// De 0 a 10; nula sem avaliações.
  final double? score;
  final double size;

  /// Verde de 8 para cima, amarelo de 5 a 8 e vermelho abaixo de 5.
  static Color colorOf(double score, ColorScheme colors) => switch (score) {
    >= 8 => Colors.green,
    >= 5 => Colors.amber,
    _ => colors.error,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final score = this.score;
    return Semantics(
      label: score == null
          ? 'Reputação: sem avaliações'
          : 'Reputação ${formatRating(score)} de 10',
      child: ExcludeSemantics(
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: (score ?? 0) / 10,
                strokeWidth: size / 12,
                strokeCap: StrokeCap.round,
                color: score == null ? null : colorOf(score, colors),
                backgroundColor: colors.surfaceContainerHighest,
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      score == null ? '–' : formatRating(score),
                      style:
                          (size >= 80
                                  ? theme.textTheme.headlineMedium
                                  : theme.textTheme.titleMedium)
                              ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    if (size >= 80)
                      Text(
                        'de 10',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reputação no perfil do time: o círculo de 0 a 10, a média de cada
/// critério e as avaliações dos adversários depois dos jogos.
class TeamReputationSection extends ConsumerWidget {
  const TeamReputationSection({super.key, required this.team});

  final Team team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ratings = ref.watch(teamReputationProvider(team.id!)).value;
    // Sem as avaliações (carregando ou erro), a seção não aparece.
    if (ratings == null) return const SizedBox.shrink();
    final reputation = TeamReputation(ratings);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = reputation.count;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: Text('Reputação', style: theme.textTheme.titleMedium),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Column(
                  children: [
                    ReputationRing(score: reputation.score),
                    const SizedBox(height: 8),
                    Text(
                      switch (count) {
                        0 => 'Sem avaliações',
                        1 => '1 avaliação',
                        _ => '$count avaliações',
                      },
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: count == 0
                      ? Text(
                          'Depois de cada jogo, o adversário avalia a '
                          'organização, a pontualidade e o fair play do time.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        )
                      : Column(
                          children: [
                            for (final criterion in RatingCriterion.values)
                              CriterionBar(
                                label: criterion.label,
                                value: reputation.averageOf(criterion)!,
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final rating in ratings) _OpponentRatingTile(rating: rating),
      ],
    );
  }
}

/// Uma avaliação de adversário: o time, as estrelas, o comentário e quando
/// foi o jogo. Tocar abre o perfil do time que avaliou.
class _OpponentRatingTile extends StatelessWidget {
  const _OpponentRatingTile({required this.rating});

  final OpponentRating rating;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final comment = rating.comment;
    final playedAt = rating.playedAt;
    final updatedAt = rating.updatedAt;
    return ListTile(
      leading: TeamLogo.url(
        logoUrl: rating.raterLogoUrl,
        name: rating.raterName,
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(rating.raterName, overflow: TextOverflow.ellipsis),
          ),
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
          const SizedBox(height: 4),
          Text(
            [
              if (playedAt != null) 'Jogo de ${_date(playedAt)}',
              if (updatedAt != null) timeAgo(updatedAt),
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
      onTap: () => context.push(Routes.teamProfile, extra: rating.raterTeamId),
    );
  }

  static String _date(DateTime at) =>
      '${at.day.toString().padLeft(2, '0')}/'
      '${at.month.toString().padLeft(2, '0')}/${at.year}';
}

/// Abre a avaliação do adversário de um jogo e avisa quando salvar.
Future<void> showOpponentRatingSheet(
  BuildContext context, {
  required String gameId,
  required String raterTeamId,
  required String ratedTeamId,
  required String ratedName,
}) async {
  final saved = await showAppSheet<bool>(
    context,
    builder: (_) => OpponentRatingSheet(
      gameId: gameId,
      raterTeamId: raterTeamId,
      ratedTeamId: ratedTeamId,
      ratedName: ratedName,
    ),
  );
  if (saved == true && context.mounted) {
    showErrorSnackBar(context, 'Avaliação salva. Obrigado!');
  }
}

/// Avaliação do adversário depois do jogo: as estrelas de cada critério e
/// um comentário opcional. Vem preenchida se o time já avaliou.
class OpponentRatingSheet extends ConsumerStatefulWidget {
  const OpponentRatingSheet({
    super.key,
    required this.gameId,
    required this.raterTeamId,
    required this.ratedTeamId,
    required this.ratedName,
  });

  final String gameId;
  final String raterTeamId;
  final String ratedTeamId;
  final String ratedName;

  @override
  ConsumerState<OpponentRatingSheet> createState() =>
      _OpponentRatingSheetState();
}

class _OpponentRatingSheetState extends ConsumerState<OpponentRatingSheet> {
  final _comment = TextEditingController();
  final _scores = <RatingCriterion, int>{};
  bool _saving = false;
  bool _editing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  /// A avaliação que o time já deu neste jogo, para mudar.
  Future<void> _load() async {
    try {
      final mine = await ref
          .read(opponentRatingRepositoryProvider)
          .mine(gameId: widget.gameId, raterTeamId: widget.raterTeamId);
      if (mine == null || !mounted) return;
      setState(() {
        _editing = true;
        // Não apaga as estrelas que a pessoa já tocou enquanto carregava.
        for (final MapEntry(key: criterion, value: score)
            in mine.scores.entries) {
          _scores.putIfAbsent(criterion, () => score);
        }
        if (_comment.text.isEmpty) _comment.text = mine.comment ?? '';
      });
    } catch (_) {
      // Sem a avaliação anterior, começa do zero.
    }
  }

  Future<void> _save() async {
    if (_scores.length < RatingCriterion.values.length) {
      setState(() => _error = 'Dê as estrelas dos três critérios.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(opponentRatingRepositoryProvider)
          .save(
            gameId: widget.gameId,
            raterTeamId: widget.raterTeamId,
            ratedTeamId: widget.ratedTeamId,
            scores: Map.of(_scores),
            comment: _comment.text,
          );
      ref.invalidate(teamReputationProvider(widget.ratedTeamId));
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
    final error = _error;
    return AppSheet(
      title: 'Avaliar ${widget.ratedName}',
      message:
          'Como foi jogar contra o ${widget.ratedName}? A avaliação aparece '
          'no perfil dele, com o nome do seu time.',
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
          label: _editing ? 'Salvar mudança' : 'Salvar avaliação',
        ),
        const SheetBackButton(),
      ],
    );
  }
}

/// Resumo da reputação no topo do perfil: o círculo pequeno com a nota.
/// Some sem avaliações; tocar leva para os detalhes ([onTap]).
class ReputationBadge extends ConsumerWidget {
  const ReputationBadge({super.key, required this.teamId, this.onTap});

  final String teamId;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ratings = ref.watch(teamReputationProvider(teamId)).value;
    if (ratings == null || ratings.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ReputationRing(score: TeamReputation(ratings).score, size: 52),
            const SizedBox(height: 2),
            Text('Reputação', style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

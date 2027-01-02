import 'package:flutter/material.dart';

import '../../../core/widgets/circle_image.dart';
import '../../games/domain/player_stats.dart';
import '../../sports/domain/sport_rules.dart';
import '../../teams/domain/team.dart';
import '../../teams/presentation/team_logo.dart';
import '../domain/athlete.dart';

/// Topo do perfil do atleta, como um cartão de jogador: foto, nome, posição,
/// time e, ao fundo, o número da camisa.
class AthleteHeroCard extends StatelessWidget {
  const AthleteHeroCard({super.key, required this.athlete, this.team});

  final Athlete athlete;

  /// Nulo enquanto carrega (ou sem acesso ao time): o cartão sai sem ele.
  final Team? team;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final photoUrl = athlete.photoUrl;
    final number = athlete.jerseyNumber;
    final team = this.team;
    final details = [?athlete.position, if (number != null) 'Nº $number'];

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [colors.secondaryContainer, colors.surfaceContainerLow],
          ),
        ),
        child: Stack(
          children: [
            // Só enfeite: o número também está escrito ao lado da posição.
            if (number != null)
              Positioned(
                right: 12,
                bottom: -28,
                child: ExcludeSemantics(
                  child: Text(
                    '$number',
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(
                      fontSize: 132,
                      height: 1.2,
                      letterSpacing: -6,
                      fontWeight: FontWeight.w800,
                      color: colors.primary.withValues(alpha: 0.16),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.primary, width: 2),
                    ),
                    child: CircleImage(
                      image: photoUrl == null ? null : NetworkImage(photoUrl),
                      radius: 44,
                      placeholder: Text(
                        athlete.displayName[0].toUpperCase(),
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          athlete.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (details.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            details.join(' · '),
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: colors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        if (team != null) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              TeamLogo(team: team, radius: 12),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  team.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Números do atleta: o que soma no placar (gols, pontos) em destaque com a
/// média por jogo, jogos e craque ao lado e as outras estatísticas em lista.
class AthleteNumbers extends StatelessWidget {
  const AthleteNumbers({super.key, required this.totals, required this.rules});

  final AthleteTotals totals;
  final SportRules rules;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final scoring = rules.stat(rules.scoringStatKey) ?? rules.stats.first;
    final others = [
      for (final stat in rules.stats)
        if (stat.key != scoring.key) stat,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _ScoringCard(
                  label: scoring.label,
                  value: totals.value(scoring.key),
                  games: totals.games,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: _SmallCard(
                        icon: Icons.event_available_outlined,
                        label: 'Jogos',
                        value: totals.games,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: _SmallCard(
                        icon: Icons.star_outline_rounded,
                        label: 'Craque',
                        tooltip: 'Vezes em que foi o craque do jogo',
                        value: totals.bestPlayer,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (others.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (final (index, stat) in others.indexed) ...[
                    if (index > 0)
                      Divider(
                        height: 1,
                        color: colors.outlineVariant.withValues(alpha: 0.5),
                      ),
                    _StatRow(stat: stat, value: totals.value(stat.key)),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (totals.games == 0) ...[
          const SizedBox(height: 12),
          Text(
            'Nenhum jogo na súmula neste período.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// Zero sai apagado: o destaque fica para o que o atleta já fez.
Color _valueColor(ColorScheme colors, int value) =>
    value == 0 ? colors.onSurfaceVariant : colors.onSurface;

class _ScoringCard extends StatelessWidget {
  const _ScoringCard({
    required this.label,
    required this.value,
    required this.games,
  });

  final String label;
  final int value;
  final int games;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      container: true,
      child: Card(
        margin: EdgeInsets.zero,
        color: colors.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colors.onPrimaryContainer,
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$value',
                      style: theme.textTheme.displayLarge?.copyWith(
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                  ),
                  if (games > 0)
                    Text(
                      '${(value / games).toStringAsFixed(1).replaceAll('.', ',')}'
                      ' por jogo',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onPrimaryContainer,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallCard extends StatelessWidget {
  const _SmallCard({
    required this.icon,
    required this.label,
    required this.value,
    this.tooltip,
  });

  final IconData icon;
  final String label;
  final int value;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final card = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$value',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: _valueColor(colors, value),
                    ),
                  ),
                  Text(
                    label,
                    semanticsLabel: tooltip,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(icon, color: colors.primary),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      child: switch (tooltip) {
        final message? => Tooltip(
          message: message,
          excludeFromSemantics: true,
          child: card,
        ),
        null => card,
      },
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.stat, required this.value});

  final StatDef stat;
  final int value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            SizedBox(width: 24, child: Center(child: _icon(colors))),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                // Sim ou não por jogo: o total fala no plural (Vermelhos).
                stat.kind == StatKind.flag ? stat.totalsLabel : stat.label,
                style: theme.textTheme.bodyLarge,
              ),
            ),
            Text(
              '$value',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: _valueColor(colors, value),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _icon(ColorScheme colors) => switch (stat.key) {
    'yellow_cards' => const _CardIcon(color: Color(0xFFF2C230)),
    'red_card' => const _CardIcon(color: Color(0xFFE5484D)),
    'assists' => Icon(Icons.near_me_outlined, size: 20, color: colors.primary),
    'aces' => Icon(Icons.bolt_outlined, size: 20, color: colors.primary),
    'blocks' => Icon(Icons.back_hand_outlined, size: 20, color: colors.primary),
    'rebounds' => Icon(Icons.replay, size: 20, color: colors.primary),
    _ => Icon(Icons.bar_chart, size: 20, color: colors.primary),
  };
}

/// Cartão amarelo ou vermelho.
class _CardIcon extends StatelessWidget {
  const _CardIcon({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 13,
    height: 18,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ads/presentation/ad_banner.dart';
import '../../blocks/presentation/block_action.dart';

import '../../../core/router/routes.dart';
import '../../../core/supabase/supabase_providers.dart';
import '../../reports/domain/content_report.dart';
import '../../reports/presentation/report_sheet.dart';
import '../../games/data/player_stats_repository.dart';
import '../../games/domain/player_stats.dart';
import '../../sports/domain/sport_rules.dart';
import '../../teams/data/team_repository.dart';
import '../../teams/presentation/season_button.dart';
import '../domain/athlete.dart';
import 'athlete_profile_widgets.dart';

/// Perfil do atleta: o cartão de jogador ([AthleteHeroCard]) e os números em
/// todos os jogos ([AthleteNumbers]).
class AthleteProfilePage extends ConsumerWidget {
  const AthleteProfilePage({super.key, required this.athlete});

  final Athlete athlete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final totals = ref.watch(teamPlayerTotalsProvider(athlete.teamId));
    final team = ref.watch(teamByIdProvider(athlete.teamId)).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Atleta'),
        actions: [
          if (ref.watch(canManageTeamProvider))
            IconButton(
              tooltip: 'Editar atleta',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(Routes.editAthlete, extra: athlete),
            )
          // Quem não administra o time e não é o próprio atleta pode
          // denunciar (ex.: foto ou nome ofensivo).
          else if (athlete.id case final id?
              when athlete.profileId != ref.watch(currentUserIdProvider))
            ReportMenuButton(
              target: ReportTarget.athlete,
              targetId: id,
              // Atleta sem conta não tem quem bloquear.
              onBlock: athlete.profileId == null
                  ? null
                  : () => confirmAndBlock(
                      context,
                      ref,
                      target: ReportTarget.athlete,
                      targetId: id,
                      name: athlete.displayName,
                    ),
              blockLabel: 'Bloquear o atleta',
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AthleteHeroCard(athlete: athlete, team: team),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  'Números',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SeasonButton(),
            ],
          ),
          const SizedBox(height: 8),
          totals.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (_, _) => TextButton.icon(
              onPressed: () =>
                  ref.invalidate(teamPlayerTotalsProvider(athlete.teamId)),
              icon: const Icon(Icons.refresh),
              label: const Text(
                'Erro ao carregar os números. Tentar novamente',
              ),
            ),
            data: (totals) {
              final mine = totals
                  .where((row) => row.athleteId == athlete.id)
                  .firstOrNull;
              return AthleteNumbers(
                totals:
                    mine ??
                    AthleteTotals(
                      athleteId: athlete.id ?? '',
                      name: athlete.name,
                    ),
                // As estatísticas do esporte do time do atleta.
                rules: team?.rules ?? footballRules,
              );
            },
          ),
          const InlineAd(padding: EdgeInsets.only(top: 24)),
        ],
      ),
    );
  }
}

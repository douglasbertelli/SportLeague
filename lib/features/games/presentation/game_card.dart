import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/maps/open_in_maps.dart';
import '../../../core/router/routes.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../banners/domain/banner_design.dart';
import '../../banners/presentation/banner_editor_page.dart';
import '../../teams/data/team_repository.dart';
import '../../teams/domain/team.dart' show Modality;
import '../../teams/presentation/team_logo.dart';
import '../../teams/presentation/team_reputation.dart'
    show showOpponentRatingSheet;
import '../data/dispute_repository.dart';
import '../data/game_repository.dart';
import '../domain/game.dart';
import '../domain/score_dispute.dart';
import '../../sports/domain/sport_rules.dart';
import '../../sports/presentation/sport_picker.dart' show sportIcon;
import 'contest_score.dart';
import 'sets_sheet.dart';
import 'game_sheet_page.dart';
import 'lineup_page.dart';
import 'presence.dart';
import 'share_result.dart';

/// "BAR" para "Barcelona": as 3 primeiras letras do nome, em maiúsculas.
String teamCode(String name) {
  final letters = name.replaceAll(RegExp(r'[^A-Za-zÀ-ÿ0-9]'), '');
  final code = letters.length <= 3 ? letters : letters.substring(0, 3);
  return code.toUpperCase();
}

/// Ações do menu ⋮ do card.
enum _GameAction {
  edit,
  accept,
  decline,
  cancel,
  score,
  contest,
  sheet,
  lineup,
  presence,
  share,
  banner,
  rate,
}

/// Card do amistoso do ponto de vista do time ativo ([viewerTeamId]): o time
/// ativo à esquerda, o adversário à direita, e abaixo data, hora, mando e
/// local. Ações (editar, aceitar, recusar, cancelar) ficam no menu ⋮.
class GameCard extends ConsumerStatefulWidget {
  const GameCard({
    super.key,
    required this.game,
    required this.viewerTeamId,
    required this.stage,
  });

  final Game game;
  final String viewerTeamId;
  final GameStage stage;

  @override
  ConsumerState<GameCard> createState() => _GameCardState();
}

class _GameCardState extends ConsumerState<GameCard> {
  bool _loading = false;

  Game get _game => widget.game;

  /// Já começou, mas ainda não terminou (fica em Marcados).
  bool get _inProgress =>
      _game.status == GameStatus.scheduled &&
      widget.stage == GameStage.scheduled &&
      !_game.scheduledAt.isAfter(DateTime.now());

  /// Dono do time ativo (o técnico só escala e lança a súmula).
  bool get _canManage => ref.watch(canManageTeamProvider);

  /// Marcado que ainda não começou: o dono e o técnico pedem a confirmação
  /// de presença e acompanham as respostas.
  bool get _presenceOpen =>
      ref.watch(isTeamStaffProvider) &&
      _game.status == GameStatus.scheduled &&
      widget.stage == GameStage.scheduled &&
      !_inProgress;

  List<_GameAction> _actions(ScoreDispute? dispute) => [
    if (_canManage) ..._statusActions(dispute),
    // Antes e durante o jogo, dono e técnico montam a escalação.
    if (_game.status != GameStatus.canceled && widget.stage != GameStage.played)
      _GameAction.lineup,
    if (_presenceOpen) _GameAction.presence,
    // Durante e depois do jogo, cada time lança a súmula dos seus atletas.
    if (_game.status == GameStatus.scheduled &&
        (_inProgress || widget.stage == GameStage.played))
      _GameAction.sheet,
    // Jogo terminado com placar: o resultado vira imagem para as redes.
    if (_game.status == GameStatus.scheduled &&
        widget.stage == GameStage.played &&
        _game.hasScore)
      _GameAction.share,
    // O dono monta um banner do jogo (anúncio, resultado, convocação).
    if (_canManage && _game.status != GameStatus.canceled) _GameAction.banner,
    // Depois do jogo, o dono avalia o adversário cadastrado (reputação).
    if (_canRateOpponent) _GameAction.rate,
  ];

  /// Jogo terminado contra um time cadastrado: o dono avalia o adversário.
  bool get _canRateOpponent =>
      _canManage &&
      _game.status == GameStatus.scheduled &&
      widget.stage == GameStage.played &&
      _game.opponentTeamIdFor(widget.viewerTeamId) != null;

  List<_GameAction> _statusActions(ScoreDispute? dispute) {
    final isHost = _game.isHostedBy(widget.viewerTeamId);
    // Jogo de campeonato: o organizador marca e muda; o mandante só lança o
    // placar (durante e depois); ninguém edita, cancela ou contesta.
    if (_game.isChampionship) {
      return isHost && (widget.stage == GameStage.played || _inProgress)
          ? const [_GameAction.score]
          : const [];
    }
    return switch (_game.status) {
      GameStatus.canceled => const [],
      GameStatus.pending when isHost => const [
        _GameAction.edit,
        _GameAction.cancel,
      ],
      // Aceitar e Recusar ficam à vista no card (_canRespond).
      GameStatus.pending => const [],
      // Durante e depois do jogo, quem marcou lança (ou corrige) o placar.
      GameStatus.scheduled
          when isHost && (widget.stage == GameStage.played || _inProgress) =>
        const [_GameAction.score],
      GameStatus.scheduled when isHost => const [
        _GameAction.edit,
        _GameAction.cancel,
      ],
      // Com o jogo rolando, o adversário só acompanha.
      GameStatus.scheduled when _inProgress => const [],
      // O adversário cancela um marcado que ainda não aconteceu.
      GameStatus.scheduled when widget.stage == GameStage.scheduled => const [
        _GameAction.cancel,
      ],
      // Depois do jogo, o adversário contesta o placar (uma vez por vez). A
      // contestação é em gols; no vôlei e no basquete (por período), ainda não.
      GameStatus.scheduled
          when _game.hasScore &&
              dispute == null &&
              !_game.rules.hasPeriodScores =>
        const [_GameAction.contest],
      GameStatus.scheduled => const [],
    };
  }

  /// Ações do ⋮ num bottom sheet, cada uma com ícone.
  Future<void> _showActions(List<_GameAction> actions) async {
    final opponentName = _game.opponentNameFor(widget.viewerTeamId);
    final action = await showAppSheet<_GameAction>(
      context,
      builder: (context) {
        final colors = Theme.of(context).colorScheme;
        return AppSheet(
          title: _game.isChampionship
              ? 'Jogo contra $opponentName'
              : 'Amistoso contra $opponentName',
          message:
              '${formatGameDay(_game.scheduledAt)} às '
              '${formatGameTime(_game.scheduledAt)}',
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final action in actions)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(switch (action) {
                    _GameAction.edit => Icons.edit_outlined,
                    _GameAction.accept => Icons.check_circle_outline,
                    _GameAction.decline => Icons.close,
                    _GameAction.cancel => Icons.event_busy,
                    _GameAction.score => Icons.scoreboard_outlined,
                    _GameAction.contest => Icons.report_outlined,
                    _GameAction.sheet => Icons.assignment_outlined,
                    _GameAction.lineup => Icons.format_list_numbered,
                    _GameAction.presence => Icons.how_to_reg_outlined,
                    _GameAction.share => Icons.share_outlined,
                    _GameAction.banner => Icons.auto_awesome_outlined,
                    _GameAction.rate => Icons.star_outline,
                  }),
                  iconColor: action == _GameAction.cancel ? colors.error : null,
                  textColor: action == _GameAction.cancel ? colors.error : null,
                  title: Text(switch (action) {
                    _GameAction.edit => 'Editar',
                    _GameAction.accept => 'Aceitar',
                    _GameAction.decline => 'Recusar',
                    _GameAction.cancel => 'Cancelar amistoso',
                    _GameAction.score =>
                      _game.hasScore ? 'Corrigir placar' : 'Lançar placar',
                    _GameAction.contest => 'Contestar placar',
                    _GameAction.sheet => 'Súmula (gols, cartões, craque)',
                    _GameAction.lineup => 'Escalação',
                    _GameAction.presence => 'Pedir confirmação de presença',
                    _GameAction.share => 'Compartilhar resultado',
                    _GameAction.banner => 'Criar banner',
                    _GameAction.rate => 'Avaliar adversário',
                  }),
                  onTap: () => Navigator.of(context).pop(action),
                ),
            ],
          ),
          actions: const [SheetBackButton(label: 'Fechar')],
        );
      },
    );
    if (action != null && mounted) await _run(action);
  }

  /// Placar do ponto de vista de quem marcou (o único que lança).
  Future<void> _enterScore() async {
    // Vôlei e basquete: o placar é por período (sets, quartos), com a
    // partida terminada.
    if (_game.rules.hasPeriodScores) {
      final sets = await showSetsSheet(
        context,
        game: _game,
        myTeam:
            _game.hostTeamName ??
            ref.read(selectedTeamProvider).value?.name ??
            'Seu time',
        opponent: _game.opponent,
        requireComplete: true,
      );
      if (sets == null || !mounted) return;
      setState(() => _loading = true);
      await saveSets(
        context,
        ref,
        game: _game,
        teamId: widget.viewerTeamId,
        scores: sets,
      );
      if (mounted) setState(() => _loading = false);
      return;
    }
    final score = await showAppSheet<(int, int)>(
      context,
      builder: (_) => _ScoreSheet(
        myTeam:
            _game.hostTeamName ??
            ref.read(selectedTeamProvider).value?.name ??
            'Seu time',
        opponent: _game.opponent,
        initial: _game.hasScore
            ? (_game.teamScore!, _game.opponentScore!)
            : null,
      ),
    );
    if (score == null || !mounted) return;
    setState(() => _loading = true);
    try {
      await ref
          .read(gameRepositoryProvider)
          .setScore(_game.id!, teamScore: score.$1, opponentScore: score.$2);
      ref
        ..invalidate(teamGamesProvider(widget.viewerTeamId))
        ..invalidate(teamStatsProvider(widget.viewerTeamId));
    } catch (error) {
      if (mounted) showErrorSnackBar(context, friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// O adversário diz o placar na visão dele e o motivo; vai para quem
  /// marcou responder.
  Future<void> _contest() => contestScore(
    context,
    ref,
    game: _game,
    viewerTeamId: widget.viewerTeamId,
    myTeamName: ref.read(selectedTeamProvider).value?.name ?? 'Seu time',
  );

  /// Quem marcou responde à contestação.
  Future<void> _resolve(ScoreDispute dispute, {required bool accept}) async {
    final viewer = widget.viewerTeamId;
    if (!accept &&
        !await confirmAction(
          context,
          title: 'Manter o seu placar?',
          message:
              'A contestação de ${_game.opponentNameFor(viewer)} será '
              'recusada e o placar continua '
              '${_game.teamScore} × ${_game.opponentScore}.',
          confirmLabel: 'Manter',
          cancelLabel: 'Voltar',
        )) {
      return;
    }
    setState(() => _loading = true);
    try {
      await ref
          .read(disputeRepositoryProvider)
          .resolve(dispute.id!, accept: accept);
      ref
        ..invalidate(teamDisputesProvider(viewer))
        ..invalidate(teamGamesProvider(viewer))
        ..invalidate(teamStatsProvider(viewer));
    } catch (error) {
      if (mounted) showErrorSnackBar(context, friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(_GameAction action) async {
    if (action == _GameAction.score) return _enterScore();
    if (action == _GameAction.contest) return _contest();
    if (action == _GameAction.sheet) {
      return openGameSheet(
        context,
        game: _game,
        viewerTeamId: widget.viewerTeamId,
      );
    }
    if (action == _GameAction.lineup) {
      return openLineup(context, game: _game, teamId: widget.viewerTeamId);
    }
    if (action == _GameAction.presence) {
      setState(() => _loading = true);
      await requestPresence(
        context,
        ref,
        gameId: _game.id!,
        teamId: widget.viewerTeamId,
      );
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (action == _GameAction.edit) {
      await context.push(Routes.editGame, extra: _game);
      return;
    }
    if (action == _GameAction.banner) {
      final played = widget.stage == GameStage.played && _game.hasScore;
      return openBannerEditor(
        context,
        ref,
        args: BannerArgs(
          template: played ? BannerTemplate.result : BannerTemplate.gameDay,
          game: _game,
        ),
      );
    }
    if (action == _GameAction.rate) {
      return showOpponentRatingSheet(
        context,
        gameId: _game.id!,
        raterTeamId: widget.viewerTeamId,
        ratedTeamId: _game.opponentTeamIdFor(widget.viewerTeamId)!,
        ratedName: _game.opponentNameFor(widget.viewerTeamId),
      );
    }
    if (action == _GameAction.share) {
      return shareGameResult(
        context,
        ref,
        game: _game,
        viewerTeamId: widget.viewerTeamId,
        myTeam: ref.read(selectedTeamProvider).value,
      );
    }

    final opponentName = _game.opponentNameFor(widget.viewerTeamId);
    // Cancelar pede o motivo; recusar o convite, só a confirmação.
    String? reason;
    if (action == _GameAction.decline) {
      final confirmed = await confirmAction(
        context,
        title: 'Recusar amistoso?',
        message:
            'O amistoso contra $opponentName será recusado e irá para '
            'Cancelados.',
        confirmLabel: 'Recusar',
        confirmIcon: Icons.close,
        cancelLabel: 'Voltar',
      );
      if (!confirmed) return;
    } else if (action == _GameAction.cancel) {
      reason = await askCancelReason(
        context,
        opponentName: opponentName,
        bothTeams: _game.opponentTeamId != null,
      );
      if (reason == null) return;
    }

    setState(() => _loading = true);
    try {
      final repository = ref.read(gameRepositoryProvider);
      await (action == _GameAction.accept
          ? repository.accept(_game.id!)
          : repository.cancel(_game.id!, reason: reason));
      ref.invalidate(teamGamesProvider(widget.viewerTeamId));
    } catch (error) {
      if (mounted) showErrorSnackBar(context, friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// O adversário responde ao convite com botões no próprio card.
  bool get _canRespond =>
      _canManage &&
      _game.status == GameStatus.pending &&
      !_game.isHostedBy(widget.viewerTeamId);

  /// Linha de situação que o layout não tem e que não pode se perder.
  String? _statusLine() {
    final viewer = widget.viewerTeamId;
    final isHost = _game.isHostedBy(viewer);
    final opponentName = _game.opponentNameFor(viewer);
    return switch (_game.status) {
      GameStatus.pending when isHost => 'Aguardando $opponentName aceitar',
      GameStatus.pending => null,
      GameStatus.canceled => switch (_game.canceledByTeamId) {
        null => 'Cancelado: o adversário foi excluído',
        final id when id == viewer => 'Cancelado pelo seu time',
        _ => 'Cancelado por $opponentName',
      },
      GameStatus.scheduled => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final viewer = widget.viewerTeamId;
    final myTeam = ref.watch(selectedTeamProvider).value;
    final score = _game.scoreFor(viewer);
    // Contestação aberta deste jogo (feita pelo adversário).
    final dispute = ref
        .watch(teamDisputesProvider(viewer))
        .value
        ?.where((dispute) => dispute.gameId == _game.id)
        .firstOrNull;
    final actions = _actions(dispute);
    final statusLine = _statusLine();
    // Local cadastrado; jogos antigos só têm o texto digitado.
    final place = switch (_game.venue) {
      final venue? => '${venue.name} · ${venue.cityLine}',
      null => _game.location,
    };
    final mutedStyle = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );

    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      color: colors.surface,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Jogo de campeonato: qual e a fase; tocar abre o campeonato.
              if (_game.championship case final championship?)
                Material(
                  color: colors.secondaryContainer,
                  child: InkWell(
                    onTap: () => context.push(
                      Routes.championship,
                      extra: championship.championshipId,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.emoji_events_outlined,
                            size: 18,
                            color: colors.onSecondaryContainer,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${championship.name} · '
                              '${championship.stageLabel}',
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: colors.onSecondaryContainer,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: colors.onSecondaryContainer,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              // Cabeçalho: time ativo × adversário.
              ColoredBox(
                color: colors.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _TeamSide(
                          name: myTeam?.name ?? '',
                          logoUrl: myTeam?.logoUrl,
                          city: myTeam?.city,
                          alignEnd: false,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: score == null
                            ? Icon(
                                Icons.close,
                                size: 28,
                                color: colors.onSurfaceVariant,
                                semanticLabel: 'contra',
                              )
                            : Text(
                                '${score.$1} × ${score.$2}',
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                      Expanded(
                        child: _TeamSide(
                          name: _game.opponentNameFor(viewer),
                          logoUrl: _game.opponentLogoFor(viewer),
                          city: _game.opponentCityFor(viewer),
                          alignEnd: true,
                          // Time da plataforma: abre o perfil (capa,
                          // contatos e uniformes).
                          onTap: switch (_game.opponentTeamIdFor(viewer)) {
                            final teamId? => () => context.push(
                              Routes.teamProfile,
                              extra: teamId,
                            ),
                            null => null,
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Detalhes: data, hora, mando, local e situação.
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  16,
                  actions.isEmpty ? 16 : 56,
                  16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 24,
                      runSpacing: 12,
                      children: [
                        _Detail(
                          icon: Icons.calendar_month_outlined,
                          text: formatGameDay(_game.scheduledAt),
                        ),
                        _Detail(
                          icon: Icons.schedule,
                          text: formatGameTime(_game.scheduledAt),
                        ),
                        _Detail(
                          icon: Icons.stadium_outlined,
                          text: _game.isHomeFor(viewer)
                              ? 'Mandante'
                              : 'Visitante',
                        ),
                        if (_game.modality case final modality?)
                          _Detail(
                            icon: sportIcon(modality.sport),
                            text: modality.label,
                          ),
                        // Tênis: o formato da partida.
                        if (matchFormatLabel(_game) case final format?)
                          _Detail(icon: Icons.tune, text: format),
                      ],
                    ),
                    if (place != null) ...[
                      const SizedBox(height: 12),
                      // Toca para abrir no Google Maps ou no Waze: o
                      // endereço do local cadastrado ou o texto digitado.
                      _Detail(
                        icon: Icons.location_on_outlined,
                        text: place,
                        onTap: () => openInMaps(
                          context,
                          ref,
                          title: _game.venue?.name ?? 'Local do jogo',
                          address: _game.venue?.address ?? place,
                        ),
                      ),
                    ],
                    if (_presenceOpen) ...[
                      const SizedBox(height: 8),
                      PresenceSummary(gameId: _game.id!, teamId: viewer),
                    ],
                    // Vôlei e basquete: o placar de cada set ou quarto, em tags.
                    if (_game.setScoresFor(viewer) case final sets?
                        when sets.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      PeriodScoreTags(
                        scores: sets,
                        modality: _game.modality,
                        format: _game.matchFormat,
                        tieBreaks: _game.tieBreaks,
                      ),
                    ],
                    // Tênis: vitória ou derrota por W.O. ou desistência.
                    if (_game.outcomeLabelFor(viewer) case final outcome?) ...[
                      const SizedBox(height: 12),
                      Text(outcome, style: mutedStyle),
                    ],
                    if (statusLine != null) ...[
                      const SizedBox(height: 12),
                      Text(statusLine, style: mutedStyle),
                    ],
                    if (_game.status == GameStatus.canceled)
                      if (_game.cancelReason case final reason?) ...[
                        const SizedBox(height: 4),
                        Text('Motivo: $reason', style: mutedStyle),
                      ],
                    if (dispute != null) ...[
                      const SizedBox(height: 16),
                      _DisputeBox(
                        dispute: dispute,
                        isHost: _game.isHostedBy(viewer),
                        hostName: _game.isHostedBy(viewer)
                            ? myTeam?.name ?? 'Seu time'
                            : _game.opponentNameFor(viewer),
                        opponentName: _game.isHostedBy(viewer)
                            ? _game.opponentNameFor(viewer)
                            : myTeam?.name ?? 'Seu time',
                        loading: _loading,
                        onAnswer: (accept) => _resolve(dispute, accept: accept),
                      ),
                    ],
                    if (_canRespond) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(88, 48),
                                // Texto verde e borda um pouco mais escura
                                // que a padrão.
                                foregroundColor: colors.primary,
                                side: BorderSide(
                                  color: _darker(colors.outline),
                                ),
                              ),
                              onPressed: _loading
                                  ? null
                                  : () => _run(_GameAction.decline),
                              child: const Text('Recusar'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(88, 48),
                              ),
                              onPressed: _loading
                                  ? null
                                  : () => _run(_GameAction.accept),
                              child: _loading
                                  ? const SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Aceitar'),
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
          if (actions.isNotEmpty)
            Positioned(
              right: 0,
              bottom: 0,
              child: Material(
                color: colors.surfaceContainerHigh,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                ),
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        tooltip: _game.isChampionship
                            ? 'Ações do jogo'
                            : 'Ações do amistoso',
                        icon: Icon(Icons.more_vert, color: colors.primary),
                        onPressed: () => _showActions(actions),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Lado do cabeçalho: logo, sigla e cidade. O nome completo vai para a
/// acessibilidade.
class _TeamSide extends StatelessWidget {
  const _TeamSide({
    required this.name,
    required this.logoUrl,
    required this.city,
    required this.alignEnd,
    this.onTap,
  });

  final String name;
  final String? logoUrl;
  final String? city;
  final bool alignEnd;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final texts = Flexible(
      child: Column(
        crossAxisAlignment: alignEnd
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Text(
            teamCode(name),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (city case final city?)
            Text(
              city,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
    final logo = TeamLogo.url(logoUrl: logoUrl, name: name, radius: 24);

    final side = Semantics(
      container: true,
      label: name,
      button: onTap != null,
      hint: onTap == null ? null : 'Ver perfil do time',
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: alignEnd
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: alignEnd
            ? [texts, const SizedBox(width: 12), logo]
            : [logo, const SizedBox(width: 12), texts],
      ),
    );
    return switch (onTap) {
      final onTap? => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: side,
      ),
      null => side,
    };
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.icon, required this.text, this.onTap});

  final IconData icon;
  final String text;

  /// Com toque, ganha o ícone de rota no fim (o local abre no mapa).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final onTap = this.onTap;
    final row = Row(
      mainAxisSize: onTap == null ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Icon(icon, size: 20, color: colors.onSurfaceVariant),
        const SizedBox(width: 8),
        Flexible(
          fit: onTap == null ? FlexFit.loose : FlexFit.tight,
          child: Text(text, style: theme.textTheme.bodyLarge),
        ),
        if (onTap != null) ...[
          const SizedBox(width: 8),
          Icon(Icons.directions_outlined, size: 20, color: colors.primary),
        ],
      ],
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      hint: 'Abrir no mapa',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: row,
        ),
      ),
    );
  }
}

/// "12/03/2026".
String formatGameDay(DateTime date) =>
    '${_two(date.day)}/${_two(date.month)}/${date.year}';

/// "20:00".
String formatGameTime(DateTime date) =>
    '${_two(date.hour)}:${_two(date.minute)}';

String _two(int value) => value.toString().padLeft(2, '0');

/// [color] com a luminosidade um pouco menor (borda do Recusar).
Color _darker(Color color) {
  final hsl = HSLColor.fromColor(color);
  return hsl.withLightness((hsl.lightness - 0.15).clamp(0.0, 1.0)).toColor();
}

/// Contestação aberta no card. Quem marcou vê o placar proposto e a
/// mensagem, e aceita ou mantém o dele; quem contestou vê que está
/// aguardando.
class _DisputeBox extends StatelessWidget {
  const _DisputeBox({
    required this.dispute,
    required this.isHost,
    required this.hostName,
    required this.opponentName,
    required this.loading,
    required this.onAnswer,
  });

  final ScoreDispute dispute;
  final bool isHost;
  final String hostName;
  final String opponentName;
  final bool loading;
  final ValueChanged<bool> onAnswer;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: colors.onSurfaceVariant,
    );
    // Do ponto de vista de quem marcou: "Amigos 1 × 2 Real".
    final proposed =
        '$hostName ${dispute.teamScore} × ${dispute.opponentScore} '
        '$opponentName';

    // Quem contestou: o destaque fica na mensagem; abaixo, o que ele mandou.
    if (!isHost) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DisputeSentBadge(hostName: hostName),
          const SizedBox(height: 8),
          Text('Placar enviado: $proposed', style: muted),
          const SizedBox(height: 4),
          Text('"${dispute.message}"', style: muted),
        ],
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.errorContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.report_outlined, size: 20, color: colors.error),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$opponentName contestou o placar',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('Placar para eles: $proposed', style: muted),
            const SizedBox(height: 4),
            Text('"${dispute.message}"', style: theme.textTheme.bodyMedium),
            if (isHost) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: loading ? null : () => onAnswer(false),
                      child: const Text('Manter o meu'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: loading ? null : () => onAnswer(true),
                      child: const Text('Aceitar placar'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Lança o placar: gols do time que marcou e do adversário.
class _ScoreSheet extends StatefulWidget {
  const _ScoreSheet({
    required this.myTeam,
    required this.opponent,
    required this.initial,
  });

  final String myTeam;
  final String opponent;
  final (int, int)? initial;

  @override
  State<_ScoreSheet> createState() => _ScoreSheetState();
}

class _ScoreSheetState extends State<_ScoreSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _mine = TextEditingController(text: widget.initial?.$1.toString());
  late final _theirs = TextEditingController(
    text: widget.initial?.$2.toString(),
  );

  @override
  void dispose() {
    _mine.dispose();
    _theirs.dispose();
    super.dispose();
  }

  String? _validate(String? value) =>
      int.tryParse(value ?? '') == null ? 'Informe os gols' : null;

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop((int.parse(_mine.text), int.parse(_theirs.text)));
  }

  @override
  Widget build(BuildContext context) {
    Widget field(TextEditingController controller, String team) => Expanded(
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(labelText: team, counterText: ''),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.headlineMedium,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: 2,
        validator: _validate,
      ),
    );

    return AppSheet(
      title: 'Placar',
      message: 'Gols de cada time. Ele aparece no card e no perfil dos times.',
      body: Form(
        key: _formKey,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            field(_mine, widget.myTeam),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              child: Text(
                '×',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
            field(_theirs, widget.opponent),
          ],
        ),
      ),
      actions: [
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save_outlined),
          label: const Text('Salvar placar'),
        ),
        const SheetBackButton(),
      ],
    );
  }
}

/// Pede o motivo do cancelamento (obrigatório, de 3 a 200 caracteres) e
/// confirma. Devolve o motivo, ou nulo se voltar.
Future<String?> askCancelReason(
  BuildContext context, {
  required String opponentName,
  required bool bothTeams,
}) => showModalBottomSheet<String>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) =>
      _CancelReasonSheet(opponentName: opponentName, bothTeams: bothTeams),
);

class _CancelReasonSheet extends StatefulWidget {
  const _CancelReasonSheet({
    required this.opponentName,
    required this.bothTeams,
  });

  final String opponentName;
  final bool bothTeams;

  @override
  State<_CancelReasonSheet> createState() => _CancelReasonSheetState();
}

class _CancelReasonSheetState extends State<_CancelReasonSheet> {
  final _formKey = GlobalKey<FormState>();
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Cancelar amistoso?', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              'O amistoso contra ${widget.opponentName} será cancelado'
              '${widget.bothTeams ? ' para os dois times' : ''}. Conte o '
              'motivo: ${widget.bothTeams ? 'os dois times veem' : 'ele fica no card'}.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _controller,
              autofocus: true,
              maxLength: 200,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Motivo do cancelamento',
                hintText: 'Ex.: Chuva, falta de jogadores, campo indisponível',
              ),
              validator: (value) => (value ?? '').trim().length < 3
                  ? 'Informe o motivo do cancelamento'
                  : null,
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: colors.error,
                foregroundColor: colors.onError,
              ),
              onPressed: _confirm,
              icon: const Icon(Icons.event_busy),
              label: const Text('Cancelar amistoso'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Voltar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Placar de cada período em tags ("Q1 25-20", "S2 23-25", "Prorr. 10-8"),
/// do ponto de vista de quem vê; os que o time venceu ficam destacados.
class PeriodScoreTags extends StatelessWidget {
  const PeriodScoreTags({
    super.key,
    required this.scores,
    required this.modality,
    this.format,
    this.tieBreaks,
  });

  final List<(int, int)> scores;
  final Modality? modality;

  /// Tênis: o formato (diz qual é o super tie-break) e os tie-breaks.
  final MatchFormat? format;
  final List<int?>? tieBreaks;

  /// "S1" (vôlei e tênis), "Super" (super tie-break), "Q1" (basquete), "Prorr." / "Prorr. 2"; no 3x3 (um
  /// período só), sem nome.
  String? _name(int number) {
    final rules = rulesForModality(modality);
    if (rules.games case final games?
        when (format ?? games.defaultFormat).isSuperTieBreak(number)) {
      return 'Super';
    }
    final quarters = rules.quarters;
    if (quarters == null) return 'S$number';
    final regular = quarters.regularFor(modality);
    if (number <= regular) return regular == 1 ? null : 'Q$number';
    final overtime = number - regular;
    return overtime == 1 ? 'Prorr.' : 'Prorr. $overtime';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget tag(int index, int mine, int theirs) {
      final won = mine > theirs;
      final name = _name(index + 1);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: won ? colors.primaryContainer : colors.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        // Uma linha só: com muitos períodos, o texto encolhe.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              children: [
                if (name != null)
                  TextSpan(
                    text: '$name ',
                    style: TextStyle(
                      color: won
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                TextSpan(
                  text: setLabel((mine, theirs), tieBreakOf(tieBreaks, index)),
                ),
              ],
            ),
            maxLines: 1,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: won ? colors.onPrimaryContainer : colors.onSurface,
            ),
          ),
        ),
      );
    }

    // Poucos períodos ficam do tamanho do texto; a partir de 3, dividem a
    // linha por igual.
    final share = scores.length >= 3;
    return Row(
      mainAxisSize: share ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (final (index, (mine, theirs)) in scores.indexed) ...[
          if (index > 0) const SizedBox(width: 6),
          share
              ? Expanded(child: tag(index, mine, theirs))
              : tag(index, mine, theirs),
        ],
      ],
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/error_messages.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../teams/data/team_repository.dart';
import '../../teams/domain/team.dart';
import '../../teams/presentation/team_logo.dart';
import '../data/opponent_repository.dart';
import '../domain/opponent.dart';
import 'guest_team_sheet.dart';

/// Adversário escolhido e a modalidade do jogo.
typedef PickedOpponent = ({Opponent opponent, Modality modality});

/// O que a rota da escolha do adversário recebe em `extra`.
typedef OpponentPickerArgs = ({
  String teamId,
  Set<Modality> modalities,
  Modality? modality,
  PlaysAs playsAs,
});

/// Escolha do adversário de um amistoso: pesquisa os times da plataforma e os
/// times fictícios do administrador que jogam a modalidade; se o adversário
/// não existir, cria um time fictício. Com mais de uma modalidade no time, a
/// modalidade do jogo é escolhida aqui. Fecha devolvendo o [PickedOpponent].
class OpponentPickerPage extends ConsumerStatefulWidget {
  const OpponentPickerPage({
    super.key,
    required this.teamId,
    required this.modalities,
    this.modality,
    this.playsAs = PlaysAs.both,
  });

  final String teamId;

  /// Modalidades do time que marca.
  final Set<Modality> modalities;

  /// Modalidade já escolhida (edição), se houver.
  final Modality? modality;

  /// Como o time que marca joga: um adversário que não aceita nenhum lado
  /// compatível aparece desabilitado.
  final PlaysAs playsAs;

  @override
  ConsumerState<OpponentPickerPage> createState() => _OpponentPickerPageState();
}

class _OpponentPickerPageState extends ConsumerState<OpponentPickerPage> {
  final _searchController = TextEditingController();

  /// Filtros de endereço: começam com a cidade e o bairro do time que marca
  /// (dá para trocar ou limpar).
  final _cityController = TextEditingController();
  final _neighborhoodController = TextEditingController();
  late Modality _modality =
      widget.modality != null && widget.modalities.contains(widget.modality)
      ? widget.modality!
      : widget.modalities.first;
  Timer? _debounce;
  late Future<({List<Team> registered, List<GuestTeam> guests})> _results =
      _start();
  bool _creating = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _cityController.dispose();
    _neighborhoodController.dispose();
    super.dispose();
  }

  /// Preenche os filtros com o endereço do time e faz a primeira pesquisa.
  Future<({List<Team> registered, List<GuestTeam> guests})> _start() async {
    try {
      final team = await ref.read(teamByIdProvider(widget.teamId).future);
      if (mounted && team != null) {
        _cityController.text = team.city ?? '';
        _neighborhoodController.text = team.neighborhood ?? '';
      }
    } catch (_) {
      // Sem o time, pesquisa sem os filtros.
    }
    return _search('');
  }

  Future<({List<Team> registered, List<GuestTeam> guests})> _search(
    String query,
  ) => ref
      .read(opponentRepositoryProvider)
      .search(
        teamId: widget.teamId,
        ownerId: ref.read(currentUserIdProvider)!,
        modality: _modality,
        query: query,
        city: _cityController.text,
        neighborhood: _neighborhoodController.text,
      );

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _refresh(query);
    });
  }

  void _refresh(String query) {
    final results = _search(query);
    setState(() {
      _results = results;
    });
  }

  void _selectModality(Modality modality) {
    if (modality == _modality) return;
    setState(() => _modality = modality);
    _refresh(_searchController.text);
  }

  /// Se há um mando possível contra [rival]: um dos dois times recebe e o
  /// outro vai até ele.
  bool _canFace(Team rival) => [true, false].any(
    (home) =>
        widget.playsAs.accepts(home: home) &&
        rival.playsAs.accepts(home: !home),
  );

  void _pick(Opponent opponent) =>
      context.pop<PickedOpponent>((opponent: opponent, modality: _modality));

  Future<void> _createGuest() async {
    final draft = await showAppSheet<GuestTeamDraft>(
      context,
      builder: (_) => GuestTeamSheet(
        initialName: _searchController.text.trim(),
        message:
            'Para adversários que não estão no SportLeague. Ele fica salvo '
            'para os próximos jogos de ${_modality.label} e só você vê.',
        submitLabel: 'Criar',
      ),
    );
    if (draft == null || !mounted) return;

    setState(() => _creating = true);
    try {
      final guest = await createGuestTeam(
        ref.read(opponentRepositoryProvider),
        GuestTeam(
          ownerId: ref.read(currentUserIdProvider)!,
          name: draft.name,
          modality: _modality,
        ),
        draft.logo,
        onLogoError: () => showErrorSnackBar(
          context,
          'O time foi criado, mas o símbolo não foi enviado.',
        ),
      );
      if (mounted) _pick(GuestOpponent(guest));
    } catch (error) {
      if (mounted) showErrorSnackBar(context, friendlyErrorMessage(error));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escolher adversário'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(72),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Pesquisar time pelo nome',
                prefixIcon: Icon(Icons.search),
              ),
              textInputAction: TextInputAction.search,
              onChanged: _onQueryChanged,
            ),
          ),
        ),
      ),
      body: FutureBuilder(
        future: _results,
        builder: (context, snapshot) {
          final results = snapshot.data;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              if (widget.modalities.length > 1) ...[
                Text('Modalidade', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in widget.modalities)
                      ChoiceChip(
                        label: Text(option.label),
                        selected: option == _modality,
                        onSelected: (_) => _selectModality(option),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: _FilterField(
                      controller: _cityController,
                      label: 'Cidade',
                      icon: Icons.location_city_outlined,
                      onChanged: () => _onQueryChanged(_searchController.text),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _FilterField(
                      controller: _neighborhoodController,
                      label: 'Bairro',
                      icon: Icons.place_outlined,
                      onChanged: () => _onQueryChanged(_searchController.text),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Só aparecem times que jogam ${_modality.label}.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              if (snapshot.hasError)
                Center(
                  child: TextButton.icon(
                    onPressed: () => _refresh(_searchController.text),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Erro ao pesquisar. Tentar novamente'),
                  ),
                )
              else if (results == null)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else ...[
                if (results.registered.isEmpty && results.guests.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('Nenhum time encontrado.'),
                  ),
                if (results.registered.isNotEmpty) ...[
                  const _SectionTitle('Times da plataforma'),
                  for (final team in results.registered)
                    Card(
                      child: ListTile(
                        leading: TeamLogo(team: team),
                        title: Text(team.name),
                        subtitle: Text(
                          [
                            team.summary,
                            ?team.location,
                            if (!_canFace(team))
                              'Só joga como '
                                  '${team.playsAs.label.toLowerCase()}, como '
                                  'o seu time',
                          ].join('\n'),
                        ),
                        isThreeLine: team.location != null || !_canFace(team),
                        enabled: _canFace(team),
                        onTap: () => _pick(RegisteredOpponent(team)),
                      ),
                    ),
                ],
                if (results.guests.isNotEmpty) ...[
                  const _SectionTitle('Seus times fictícios'),
                  for (final guest in results.guests)
                    Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.shield_outlined, size: 20),
                        ),
                        title: Text(guest.name),
                        subtitle: Text(
                          'Time fictício · ${guest.modality.label}',
                        ),
                        onTap: () => _pick(GuestOpponent(guest)),
                      ),
                    ),
                ],
              ],
              const SizedBox(height: 16),
              Text(
                'Não encontrou o adversário?',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _creating ? null : _createGuest,
                icon: _creating
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: const Text('Criar time fictício'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Filtro de endereço (cidade ou bairro), com o X para limpar.
class _FilterField extends StatelessWidget {
  const _FilterField({
    required this.controller,
    required this.label,
    required this.icon,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: controller,
    builder: (context, value, _) => TextField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        isDense: true,
        suffixIcon: value.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Limpar ${label.toLowerCase()}',
                icon: const Icon(Icons.close),
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
              ),
      ),
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.search,
      onChanged: (_) => onChanged(),
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// Pede o nome do time fictício. Devolve o nome ou nulo se cancelar.

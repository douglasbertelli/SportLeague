import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../athletes/presentation/athletes_tab.dart';
import '../../games/data/games_tab_request.dart';
import '../../games/presentation/games_tab.dart';
import '../../notifications/presentation/notifications_page.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/profile_tab.dart';
import '../../sports/presentation/sport_picker.dart';
import '../../teams/data/team_repository.dart';
import '../../teams/domain/team.dart';
import '../../teams/presentation/team_search_page.dart';
import '../../teams/presentation/team_switcher.dart';
import 'app_drawer.dart';
import 'home_overview.dart';

/// Home do administrador e do técnico: Início, Jogos, Atletas e Perfil na
/// barra inferior (a aba Config é só do jogador).
/// Jogos e Atletas mostram só os dados do time ativo, escolhido no título.
/// Cada aba mantém o próprio estado (rolagem etc.) ao trocar de aba.
class AdminHomePage extends ConsumerStatefulWidget {
  const AdminHomePage({super.key, required this.profile});

  final Profile profile;

  @override
  ConsumerState<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends ConsumerState<AdminHomePage> {
  static const _tabs = [
    (label: 'Início', icon: Icons.home_outlined, selectedIcon: Icons.home),
    (
      label: 'Jogos',
      icon: Icons.sports_soccer_outlined,
      selectedIcon: Icons.sports_soccer,
    ),
    (label: 'Atletas', icon: Icons.groups_outlined, selectedIcon: Icons.groups),
    (label: 'Perfil', icon: Icons.person_outline, selectedIcon: Icons.person),
  ];
  static const _profileIndex = 3;

  int _index = 0;

  @override
  Widget build(BuildContext context) {
    // A aba Jogos com a bola do esporte do time ativo.
    final sport =
        ref.watch(selectedTeamProvider).value?.sport ?? Sport.football;
    // Um pedido para abrir a aba Jogos (aviso do Início ou uma notificação)
    // também troca para ela.
    ref.listen(gamesTabRequestProvider, (_, request) {
      if (request != null && _index != 1) setState(() => _index = 1);
    });
    return Scaffold(
      endDrawer: AppDrawer(profile: widget.profile),
      appBar: AppBar(
        // Cada aba começa com a barra sem a cor de "rolado" da anterior.
        key: ValueKey(_index),
        // Início, Jogos e Atletas mostram o time ativo e permitem trocá-lo.
        title: _index == _profileIndex
            ? const Text('Perfil')
            : const TeamSwitcher(),
        actions: const [
          TeamSearchButton(),
          NotificationBell(),
          AppDrawerButton(),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          HomeOverview(
            profile: widget.profile,
            onOpenGames: (stage) {
              ref.read(gamesTabRequestProvider.notifier).open(stage);
              setState(() => _index = 1);
            },
          ),
          const GamesTab(),
          const AthletesTab(),
          ProfileTab(profile: widget.profile),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: [
          for (final tab in _tabs)
            // Jogos com a bola do esporte do time ativo.
            if (tab.label == 'Jogos' && sport != Sport.football)
              NavigationDestination(
                icon: Icon(switch (sport) {
                  Sport.volleyball => Icons.sports_volleyball_outlined,
                  _ => Icons.sports_basketball_outlined,
                }),
                selectedIcon: Icon(sportIcon(sport)),
                label: tab.label,
              )
            else
              NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
              ),
        ],
      ),
    );
  }
}

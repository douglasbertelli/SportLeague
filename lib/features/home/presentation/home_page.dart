import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/biometric_tile.dart';
import '../../../core/widgets/app_logo.dart';
import '../../../core/widgets/theme_mode_button.dart';
import '../../profile/data/profile_repository.dart';
import '../../release_notes/presentation/release_notes_sheet.dart';
import 'admin_home_page.dart';
import 'player_home_page.dart';
import '../../../core/widgets/skeletons.dart';

/// Tela inicial. Todos têm navegação por abas: o administrador e o técnico,
/// Início, Jogos, Atletas e Perfil; o jogador, Início e Perfil.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  bool _offered = false;

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(currentProfileProvider);
    if (profile.value case final loaded?) {
      // Logo depois de entrar, uma vez: oferece a biometria e, depois dela,
      // mostra as novidades que a pessoa ainda não viu.
      if (!_offered) {
        _offered = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!context.mounted) return;
          await offerBiometrics(context, ref);
          if (context.mounted) await offerReleaseNotes(context, ref);
        });
      }
      return loaded.hasTeamHome
          ? AdminHomePage(profile: loaded)
          : PlayerHomePage(profile: loaded);
    }

    return Scaffold(
      appBar: AppBar(
        title: const AppSymbol(),
        actions: const [ThemeModeButton()],
      ),
      body: profile.when(
        loading: () => const SkeletonList(
          item: SkeletonBlock(height: 96),
          spacing: 12,
          count: 4,
        ),
        error: (_, _) => Center(
          child: TextButton.icon(
            onPressed: () => ref.invalidate(currentProfileProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Erro ao carregar o perfil. Tentar novamente'),
          ),
        ),
        data: (_) => const Center(child: Text('Perfil não encontrado.')),
      ),
    );
  }
}

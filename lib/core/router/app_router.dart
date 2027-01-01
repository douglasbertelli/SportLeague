import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/address/data/address_repository.dart';
import '../../features/address/presentation/address_page.dart';
import '../../features/athletes/domain/athlete.dart';
import '../../features/availability/presentation/availability_page.dart';
import '../../features/athletes/presentation/athlete_form_page.dart';
import '../../features/athletes/presentation/athlete_profile_page.dart';
import '../../features/auth/presentation/complete_profile_page.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/sign_up_page.dart';
import '../../features/banners/domain/banner_design.dart';
import '../../features/banners/presentation/banner_editor_page.dart';
import '../../features/championships/domain/championship.dart';
import '../../features/championships/presentation/championship_form_page.dart';
import '../../features/championships/presentation/championship_page.dart';
import '../../features/championships/presentation/championship_team_picker_page.dart';
import '../../features/championships/presentation/championships_page.dart';
import '../../features/dues/presentation/dues_page.dart';
import '../../features/fundraisers/domain/fundraiser.dart';
import '../../features/fundraisers/presentation/fundraiser_form_page.dart';
import '../../features/fundraisers/presentation/fundraiser_page.dart';
import '../../features/fundraisers/presentation/fundraisers_page.dart';
import '../../features/cash/presentation/cash_page.dart';
import '../../features/board/presentation/board_page.dart';
import '../../features/board/presentation/post_form_page.dart';
import '../../features/board/presentation/post_page.dart';
import '../../features/games/domain/game.dart';
import '../../features/games/presentation/game_form_page.dart';
import '../../features/games/presentation/opponent_picker_page.dart';
import '../../features/home/presentation/home_page.dart';
import '../../features/legal/presentation/legal_page.dart';
import '../../features/invites/presentation/invite_player_page.dart';
import '../../features/invites/presentation/player_invites_page.dart';
import '../../features/invites/presentation/team_invites_page.dart';
import '../../features/notifications/presentation/notifications_page.dart';
import '../../features/plans/presentation/billing_visibility.dart';
import '../../features/plans/presentation/finance_page.dart';
import '../../features/blocks/presentation/blocked_people_page.dart';
import '../../features/release_notes/presentation/release_notes_page.dart';
import '../../features/plans/presentation/plans_page.dart';
import '../../features/profile/data/profile_repository.dart';
import '../../features/profile/domain/profile.dart';
import '../../features/profile/presentation/account_deletion.dart';
import '../../features/profile/presentation/athlete_data_page.dart';
import '../../features/profile/presentation/my_code_page.dart';
import '../../features/profile/presentation/public_profile_page.dart';
import '../../features/splash/presentation/splash_page.dart';
import '../../features/app_update/data/app_update.dart';
import '../../features/app_update/presentation/update_required_page.dart';
import '../../features/teams/domain/team.dart';
import '../../features/teams/presentation/team_form_page.dart';
import '../../features/teams/presentation/team_profile_page.dart';
import '../../features/teams/presentation/team_search_page.dart';
import '../../features/teams/presentation/teams_page.dart';
import '../../features/venues/domain/venue.dart';
import '../../features/venues/presentation/venue_form_page.dart';
import '../../features/venues/presentation/venues_page.dart';
import '../supabase/supabase_providers.dart';
import 'app_route.dart';
import 'routes.dart';

const _publicRoutes = {Routes.login, Routes.forgotPassword, Routes.signUp};

/// Abertos em qualquer situação (com ou sem login, antes do cadastro
/// terminar).
const _legalRoutes = {Routes.privacy, Routes.terms};

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier(0);
  void notify(_, _) => refresh.value++;
  ref.listen(authSessionProvider, notify);
  ref.listen(currentProfileProvider, notify);
  ref.listen(myAddressProvider, notify);
  ref.listen(updateRequiredProvider, notify);

  final router = GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) => appRedirect(
      location: state.matchedLocation,
      session: ref.read(authSessionProvider),
      profile: ref.read(currentProfileProvider),
      address: ref.read(myAddressProvider),
      updateRequired: ref.read(updateRequiredProvider),
    ),
    routes: [
      AppRoute(path: Routes.splash, builder: (_, _) => const SplashPage()),
      AppRoute(
        path: Routes.updateRequired,
        builder: (_, _) => const UpdateRequiredPage(),
      ),
      AppRoute(
        path: Routes.accountInactive,
        builder: (_, _) => const AccountInactivePage(),
      ),
      AppRoute(
        path: Routes.privacy,
        builder: (_, _) => const LegalPage(document: LegalDocument.privacy),
      ),
      AppRoute(
        path: Routes.terms,
        builder: (_, _) => const LegalPage(document: LegalDocument.terms),
      ),
      AppRoute(
        path: Routes.acceptTerms,
        builder: (_, _) => const AcceptTermsPage(),
      ),
      AppRoute(
        path: Routes.login,
        builder: (_, _) => const LoginPage(),
        routes: [
          AppRoute(
            path: 'forgot-password',
            builder: (_, state) =>
                ForgotPasswordPage(email: state.extra as String?),
          ),
          AppRoute(path: 'signup', builder: (_, _) => const SignUpPage()),
        ],
      ),
      AppRoute(
        path: Routes.onboardingProfile,
        builder: (_, _) => const CompleteProfilePage(),
      ),
      AppRoute(
        path: Routes.onboardingAddress,
        builder: (_, _) => const AddressPage(isOnboarding: true),
      ),
      AppRoute(
        path: Routes.home,
        builder: (_, _) => const HomePage(),
        routes: [
          AppRoute(path: 'address', builder: (_, _) => const AddressPage()),
          AppRoute(
            path: 'teams',
            builder: (_, _) => const TeamsPage(),
            routes: [
              AppRoute(path: 'new', builder: (_, _) => const TeamFormPage()),
              AppRoute(
                path: 'edit',
                builder: (_, state) => TeamFormPage(team: state.extra as Team),
              ),
              AppRoute(
                path: 'profile',
                builder: (_, state) =>
                    TeamProfilePage(teamId: state.extra as String),
              ),
              AppRoute(
                path: 'venue',
                builder: (_, _) =>
                    const VenuesPage(picking: true, offerTeamLink: false),
              ),
              AppRoute(
                path: 'search',
                builder: (_, _) => const TeamSearchPage(),
              ),
            ],
          ),
          AppRoute(
            path: 'athletes/new',
            builder: (_, _) => const AthleteFormPage(),
          ),
          AppRoute(
            path: 'athletes/edit',
            builder: (_, state) =>
                AthleteFormPage(athlete: state.extra as Athlete),
          ),
          AppRoute(
            path: 'athletes/profile',
            builder: (_, state) =>
                AthleteProfilePage(athlete: state.extra as Athlete),
          ),
          AppRoute(
            path: 'games/new',
            builder: (_, state) =>
                GameFormPage(scheduledAt: state.extra as DateTime?),
          ),
          AppRoute(
            path: 'games/edit',
            builder: (_, state) => GameFormPage(game: state.extra as Game),
          ),
          AppRoute(
            path: 'games/opponent',
            builder: (_, state) {
              final (:teamId, :modalities, :modality, :playsAs) =
                  state.extra as OpponentPickerArgs;
              return OpponentPickerPage(
                teamId: teamId,
                modalities: modalities,
                modality: modality,
                playsAs: playsAs,
              );
            },
          ),
          AppRoute(
            path: 'games/venue',
            builder: (_, _) => const VenuesPage(picking: true),
          ),
          AppRoute(
            path: 'venues',
            builder: (_, _) => const VenuesPage(),
            routes: [
              AppRoute(
                path: 'new',
                builder: (_, state) => switch (state.extra) {
                  final NewVenueArgs args => VenueFormPage(
                    initialName: args.name,
                    offerTeamLink: args.offerTeamLink,
                  ),
                  _ => const VenueFormPage(),
                },
              ),
              AppRoute(
                path: 'edit',
                builder: (_, state) =>
                    VenueFormPage(venue: state.extra as Venue),
              ),
            ],
          ),
          AppRoute(
            path: 'availability',
            builder: (_, state) =>
                AvailabilityPage(forFriendly: state.extra == true),
          ),
          AppRoute(
            path: 'invites',
            builder: (_, _) => const TeamInvitesPage(),
            routes: [
              AppRoute(
                path: 'player',
                builder: (_, _) => const InvitePlayerPage(),
              ),
            ],
          ),
          AppRoute(path: 'my-code', builder: (_, _) => const MyCodePage()),
          AppRoute(
            path: 'public-profile',
            builder: (_, _) => const PublicProfilePage(),
          ),
          AppRoute(
            path: 'notifications',
            builder: (_, _) => const NotificationsPage(),
          ),
          AppRoute(
            path: 'blocked',
            builder: (_, _) => const BlockedPeoplePage(),
          ),
          AppRoute(
            path: 'release-notes',
            builder: (_, _) => const ReleaseNotesPage(),
          ),
          AppRoute(
            path: 'athlete-data',
            builder: (_, state) =>
                AthleteDataPage(profile: state.extra as Profile),
          ),
          AppRoute(
            path: 'my-invites',
            builder: (_, _) => const PlayerInvitesPage(),
          ),
          AppRoute(path: 'dues', builder: (_, _) => const DuesPage()),
          AppRoute(
            path: 'banners',
            builder: (_, state) =>
                BannerEditorPage(args: state.extra as BannerArgs?),
          ),
          AppRoute(path: 'plans', builder: (_, _) => const PlansPage()),
          // Cobranças do site (Asaas): no app das lojas, volta ao início.
          AppRoute(
            path: 'finance',
            redirect: (_, _) => billingVisible ? null : Routes.home,
            builder: (_, _) => const FinancePage(),
          ),
          AppRoute(
            path: 'championships',
            builder: (_, _) => const ChampionshipsPage(),
            routes: [
              AppRoute(
                path: 'form',
                builder: (_, state) => ChampionshipFormPage(
                  championship: state.extra as Championship?,
                ),
              ),
              AppRoute(
                path: 'detail',
                builder: (_, state) =>
                    ChampionshipPage(championshipId: state.extra! as String),
              ),
              AppRoute(
                path: 'pick-team',
                builder: (_, state) {
                  final (:modality, :teamIds, :guestIds) =
                      state.extra! as ChampionshipTeamPickerArgs;
                  return ChampionshipTeamPickerPage(
                    modality: modality,
                    teamIds: teamIds,
                    guestIds: guestIds,
                  );
                },
              ),
            ],
          ),
          AppRoute(
            path: 'board',
            builder: (_, _) => const BoardPage(),
            routes: [
              AppRoute(
                path: 'new',
                builder: (_, state) {
                  final (:team, :kind) = state.extra as BoardFormArgs;
                  return PostFormPage(team: team, kind: kind);
                },
              ),
              AppRoute(
                path: 'post',
                builder: (_, state) {
                  final (:team, :postId) = state.extra as BoardPostArgs;
                  return PostPage(team: team, postId: postId);
                },
              ),
            ],
          ),
          AppRoute(path: 'cash', builder: (_, _) => const CashPage()),
          AppRoute(
            path: 'fundraisers',
            builder: (_, _) => const FundraisersPage(),
            routes: [
              AppRoute(
                path: 'form',
                builder: (_, state) {
                  final (:team, :fundraiser) = state.extra as FundraiserArgs;
                  return FundraiserFormPage(team: team, fundraiser: fundraiser);
                },
              ),
              AppRoute(
                path: 'detail',
                builder: (_, state) {
                  final (:team, :fundraiser) = state.extra as FundraiserArgs;
                  return FundraiserPage(team: team, fundraiser: fundraiser!);
                },
              ),
            ],
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

/// Fluxo: sem sessão -> login; sem tipo de perfil (login social) -> completar
/// cadastro; sem endereço -> cadastro de endereço; -> home.
@visibleForTesting
String? appRedirect({
  required String location,
  required AsyncValue<Object?> session,
  required AsyncValue<Profile?> profile,
  required AsyncValue<Object?> address,
  bool updateRequired = false,
}) {
  // Build abaixo do mínimo: antes de tudo, com ou sem login (só os
  // documentos legais continuam abertos).
  if (updateRequired) {
    if (_legalRoutes.contains(location)) return null;
    return location == Routes.updateRequired ? null : Routes.updateRequired;
  }
  if (session.isLoading && !session.hasValue) return Routes.splash;
  if (_legalRoutes.contains(location)) return null;

  final loggedIn = session.value != null;
  if (!loggedIn) return _publicRoutes.contains(location) ? null : Routes.login;

  // Recarga explícita (ref.invalidate) mantém a tela atual; troca de usuário
  // ou primeira carga mostra a splash.
  for (final data in [profile, address]) {
    if (data.isLoading && !data.isRefreshing) return Routes.splash;
    if (data.hasError && !data.isLoading) return Routes.splash;
  }

  // Exclusão pedida: só dá para reativar ou sair.
  if (profile.value?.deletedAt != null) {
    return location == Routes.accountInactive ? null : Routes.accountInactive;
  }

  if (profile.value?.needsRole ?? false) {
    return location == Routes.onboardingProfile
        ? null
        : Routes.onboardingProfile;
  }

  // Conta sem o aceite da versão atual dos Termos e da Política.
  if (profile.value?.needsTermsAcceptance(legalVersion) ?? false) {
    return location == Routes.acceptTerms ? null : Routes.acceptTerms;
  }

  if (address.value == null) {
    return location == Routes.onboardingAddress
        ? null
        : Routes.onboardingAddress;
  }

  // O técnico só se vincula a times existentes.
  if (location == Routes.newTeam && (profile.value?.isCoach ?? false)) {
    return Routes.home;
  }

  const entryRoutes = {
    ..._publicRoutes,
    Routes.splash,
    Routes.onboardingProfile,
    Routes.onboardingAddress,
    Routes.accountInactive,
    Routes.updateRequired,
    Routes.acceptTerms,
  };
  return entryRoutes.contains(location) ? Routes.home : null;
}

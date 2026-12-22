import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/sports/domain/sport_rules.dart';

const _connectionError =
    'Algo deu errado. Verifique sua conexão e tente novamente.';

/// Converte erros do Supabase e do login social em mensagens amigáveis em
/// português.
String friendlyErrorMessage(Object error) {
  if (error is UnsupportedSportException) return error.toString();
  if (error is AuthRetryableFetchException || error is AuthUnknownException) {
    // Falha de rede: a mensagem traz a URL da requisição, não o motivo.
    return _connectionError;
  }
  if (error is AuthException) {
    final code = error.code;
    final message = error.message.toLowerCase();
    if (code == 'invalid_credentials' ||
        message.contains('invalid login credentials')) {
      return 'E-mail ou senha incorretos.';
    }
    if (code == 'email_not_confirmed' ||
        message.contains('email not confirmed')) {
      return 'Confirme seu e-mail antes de entrar.';
    }
    if (code == 'user_already_exists' ||
        message.contains('already registered')) {
      return 'Este e-mail já está cadastrado.';
    }
    if (code == 'email_address_invalid' ||
        code == 'email_address_not_authorized') {
      return 'Este e-mail não pode ser usado. Verifique o endereço.';
    }
    if (error is AuthWeakPasswordException || code == 'weak_password') {
      // Com a proteção contra senhas vazadas ligada no Supabase, a senha
      // conhecida de vazamentos vem com o motivo 'pwned'.
      if (error is AuthWeakPasswordException &&
          error.reasons.contains('pwned')) {
        return 'Essa senha já apareceu em vazamentos de dados. '
            'Escolha outra.';
      }
      return 'Senha fraca. Use 8 caracteres ou mais, com letras maiúsculas '
          'e minúsculas, números e símbolos.';
    }
    if (error.statusCode == '429') {
      return 'Muitas tentativas. Aguarde um pouco e tente novamente.';
    }
    return error.message;
  }
  if (error is PostgrestException) {
    // Limite do plano (private.require_feature): "plan_limit:<recurso>".
    if (error.message.contains('plan_limit:')) {
      return 'Esse recurso é do plano Premium.';
    }
    // Denúncias (public.report_content).
    if (error.message.contains('report_limit')) {
      return 'Você já enviou muitas denúncias hoje. Tente de novo amanhã.';
    }
    if (error.message.contains('report_target_not_found')) {
      return 'Esse conteúdo não existe mais.';
    }
    // Multiesporte: modalidade de outro esporte e troca do esporte do time
    // (teams_check_sport), estatística da súmula fora das regras
    // (sync_player_stats).
    if (error.message.contains('modality_sport')) {
      return 'Essa modalidade não é do esporte do time.';
    }
    if (error.message.contains('team_sport_locked')) {
      return 'O esporte do time não pode ser trocado depois de criado.';
    }
    // Placar em sets do vôlei (apply_game_sets, apply_match_sets).
    if (error.message.contains('sets_invalid')) {
      return 'Confira o placar dos sets: cada set precisa terminar com 2 '
          'pontos de diferença, e o último é o tie-break.';
    }
    if (error.message.contains('sets_required')) {
      return 'Lance o placar de cada set (ou quarto, no basquete).';
    }
    if (error.message.contains('sets_no_penalties')) {
      return 'Esse esporte não tem pênaltis.';
    }
    if (error.message.contains('sets_not_for_sport') ||
        error.message.contains('sets_not_for_modality')) {
      return 'Essa modalidade não tem placar em sets.';
    }
    // Placar por quarto do basquete (quarters_result).
    if (error.message.contains('quarters_invalid')) {
      return 'Confira o placar dos quartos: a prorrogação só vale depois de '
          'um empate.';
    }
    if (error.message.contains('quarters_not_for_modality')) {
      return 'Essa modalidade não tem placar por quarto.';
    }
    // Placar do tênis (tennis_result, apply_game_sets, apply_match_sets).
    if (error.message.contains('games_invalid')) {
      return 'Confira o placar dos sets: ele não vale no formato desta '
          'partida.';
    }
    if (error.message.contains('result_winner_required')) {
      return 'Escolha quem venceu.';
    }
    if (error.message.contains('result_type_not_for_sport')) {
      return 'W.O. e desistência, por enquanto, são só do tênis.';
    }
    if (error.message.contains('games_not_for_sport')) {
      return 'Formato de partida e tie-break são só do tênis.';
    }
    if (error.message.contains('stat_unknown') ||
        error.message.contains('stat_invalid')) {
      return 'Algum número da súmula não vale para este esporte. '
          'Atualize o app e tente de novo.';
    }
    // Mensagem já escrita para quem usa (raise do banco em português, com
    // maiúscula e ponto final, ex.: "Só o dono e os técnicos publicam no
    // mural."). As de controle interno são em inglês, minúsculas.
    if (error.code == 'P0001' &&
        RegExp(r'^[A-ZÁÉÍÓÚÂÊÔÃÕÇ].*\.$').hasMatch(error.message)) {
      return error.message;
    }
    // Gol lançado antes do horário marcado (games_check_score).
    if (error.message.contains('score only after a scheduled game')) {
      return 'O placar só conta a partir do horário marcado do jogo.';
    }
    // Número de camisa repetido no time (índice team_players_unique_number).
    if (error.code == '23505' &&
        error.message.contains('team_players_unique_number')) {
      return 'Já existe um atleta com esse número no time.';
    }
    return 'Não foi possível salvar os dados. Tente novamente.';
  }
  if (error is GoogleSignInException) {
    // "Cancelado" que chega aqui não foi a pessoa (ver isGoogleUserCancel):
    // no Android é o que aparece sem internet ou com o login mal configurado.
    if (error.code == GoogleSignInExceptionCode.canceled) {
      return 'Não foi possível entrar com o Google. '
          'Confira a internet e tente novamente.';
    }
    return 'Não foi possível entrar com o Google. Tente novamente.';
  }
  if (error is SignInWithAppleException) {
    return 'Não foi possível entrar com a Apple. Tente novamente.';
  }
  return _connectionError;
}

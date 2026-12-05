import '../../../core/router/routes.dart';
import '../../profile/domain/profile.dart';

/// Uma novidade do SportLeague (tabela `release_notes`), escrita no painel
/// admin. As mesmas do modal do site, filtradas para o app.
class ReleaseNote {
  const ReleaseNote({
    required this.id,
    required this.title,
    required this.items,
    required this.publishedAt,
    this.linkHref,
    this.linkLabel,
  });

  final String id;
  final String title;

  /// Tópicos curtos, um por linha.
  final List<String> items;
  final DateTime publishedAt;

  /// Caminho do site (como `/caixa`); no app vira uma tela por
  /// [appRouteForSitePath], ou nenhum botão.
  final String? linkHref;
  final String? linkLabel;

  factory ReleaseNote.fromMap(Map<String, dynamic> map) => ReleaseNote(
    id: map['id'] as String,
    title: map['title'] as String,
    items: [for (final item in map['items'] as List? ?? const []) '$item'],
    publishedAt: DateTime.parse(map['published_at'] as String).toLocal(),
    linkHref: map['link_href'] as String?,
    linkLabel: map['link_label'] as String?,
  );

  /// Tela do app para o botão; nula quando não há link ou a tela não existe
  /// no app.
  String? get appRoute =>
      linkLabel == null ? null : appRouteForSitePath(linkHref);
}

/// Públicos que a pessoa vê (coluna `audience`): todos; administradores;
/// administradores com plano pago.
List<String> releaseNoteAudiences(Profile profile) => [
  'all',
  if (profile.isAdmin) 'admin',
  if (profile.isAdmin && profile.plan != SubscriptionPlan.free) 'paid',
];

/// Telas do site que existem no app, para o botão da novidade. Só telas que
/// abrem sem argumentos; nada de pagamento (no app, só pela loja). O resto
/// (abas, plano, financeiro) fica sem botão.
const _siteToApp = {
  '/mural': Routes.board,
  '/campeonatos': Routes.championships,
  '/vaquinha': Routes.fundraisers,
  '/caixa': Routes.cash,
  '/mensalidade': Routes.dues,
  '/disponibilidade': Routes.availability,
  '/locais': Routes.venues,
  '/notificacoes': Routes.notifications,
  '/times': Routes.teams,
  '/times/buscar': Routes.teamSearch,
  '/convites': Routes.teamInvites,
  '/meus-convites': Routes.playerInvites,
  '/novidades': Routes.releaseNotes,
};

/// Rota do app para um caminho do site (`/caixa?aba=x` → caixa); nula se
/// não houver.
String? appRouteForSitePath(String? href) {
  if (href == null) return null;
  final path = href.split(RegExp('[?#]')).first;
  final trimmed = path.length > 1 && path.endsWith('/')
      ? path.substring(0, path.length - 1)
      : path;
  return _siteToApp[trimmed];
}

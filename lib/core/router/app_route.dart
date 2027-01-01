import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Rota com a transição própria de cada sistema, inclusive deslizar da borda
/// para voltar no iPhone.
///
/// Desde a versão 18, o go_router procura o `MaterialApp` do pacote
/// `material_ui`. Como o app usa o do Flutter, um [GoRoute] só com `builder`
/// abre a tela sem transição e sem o gesto de voltar.
class AppRoute extends GoRoute {
  AppRoute({
    required super.path,
    required GoRouterWidgetBuilder builder,
    super.redirect,
    super.routes,
  }) : super(
         pageBuilder: (context, state) => MaterialPage<void>(
           key: state.pageKey,
           name: state.name ?? state.path,
           arguments: <String, String>{
             ...state.pathParameters,
             ...state.uri.queryParameters,
           },
           restorationId: state.pageKey.value,
           child: builder(context, state),
         ),
       );
}

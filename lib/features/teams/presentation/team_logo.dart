import 'package:flutter/material.dart';

import '../../../core/widgets/circle_image.dart';
import '../domain/team.dart';

/// Logo do time inteiro, sem fundo. Sem logo (ou se a imagem falhar), a
/// primeira letra do nome; sem nome, um escudo.
class TeamLogo extends StatelessWidget {
  TeamLogo({super.key, required Team team, this.radius = 20})
    : logoUrl = team.logoUrl,
      name = team.name;

  /// Para times carregados só com o logo (ex.: o outro time de um jogo).
  const TeamLogo.url({
    super.key,
    required this.logoUrl,
    this.name,
    this.radius = 20,
  });

  final String? logoUrl;

  /// Nome do time, para a inicial quando não há logo.
  final String? name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final logoUrl = this.logoUrl;
    final initial = initialOf(name);
    return CircleImage(
      image: logoUrl == null ? null : NetworkImage(logoUrl),
      radius: radius,
      placeholder: initial == null
          ? Icon(Icons.shield_outlined, size: radius)
          // Só visual: o nome do time já vem escrito ao lado.
          : ExcludeSemantics(
              child: Text(
                initial,
                style: TextStyle(
                  fontSize: radius * 0.9,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
            ),
      whole: true,
    );
  }
}

/// Primeira letra (ou número) do nome, em maiúscula; nulo sem nome.
String? initialOf(String? name) {
  final match = RegExp(r'[\p{L}\p{N}]', unicode: true).firstMatch(name ?? '');
  return match?.group(0)?.toUpperCase();
}

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';

/// Logo do SportLeague (login e abertura). As letras "Sport" e o símbolo
/// usam a cor do texto do tema (brancas no escuro, escuras no claro); "League"
/// fica no limão da marca (oliva no tema claro).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.width = 150});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/images/logo.svg',
      width: width,
      semanticsLabel: 'SportLeague',
      colorMapper: _BrandInk(Theme.of(context).brightness),
      theme: SvgTheme(currentColor: Theme.of(context).colorScheme.onSurface),
    );
  }
}

/// Só o símbolo do SportLeague (a bola com o traço), para barras
/// superiores sem time escolhido.
class AppSymbol extends StatelessWidget {
  const AppSymbol({super.key, this.height = 32});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/images/symbol.svg',
      height: height,
      semanticsLabel: 'SportLeague',
      colorMapper: _BrandInk(Theme.of(context).brightness),
    );
  }
}

/// No tema claro, troca o limão do desenho pelo oliva, que aparece sobre o
/// fundo claro. Igualdade pelo tema, para o cache do SVG.
class _BrandInk extends ColorMapper {
  const _BrandInk(this.brightness);

  final Brightness brightness;

  @override
  Color substitute(
    String? id,
    String elementName,
    String attributeName,
    Color color,
  ) => brightness == Brightness.light && color == BrandColors.lime
      ? BrandColors.olive
      : color;

  @override
  bool operator ==(Object other) =>
      other is _BrandInk && other.brightness == brightness;

  @override
  int get hashCode => brightness.hashCode;
}

import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  /// Fonte do app, nos assets (pubspec.yaml).
  static const fontFamily = 'DM Sans';

  /// Tema claro na cor escolhida pelo usuário (a da marca por padrão).
  static ThemeData light({AppColor? color}) =>
      _build(Brightness.light, color ?? appColors.first);

  /// Tema escuro na cor escolhida pelo usuário (a da marca por padrão).
  static ThemeData dark({AppColor? color}) =>
      _build(Brightness.dark, color ?? appColors.first);

  /// Cinza dos textos secundários: legível no fundo (contraste AA), mas mais
  /// fraco que os títulos.
  static Color _secondaryText(Brightness brightness) =>
      brightness == Brightness.dark
      ? const Color(0xFFA8A8A8)
      : const Color(0xFF616161);

  /// Botão secundário (`FilledButton.tonal`): o tema dos botões cheios vale
  /// também para ele, então as cores próprias vão no botão.
  static ButtonStyle tonalButton(BuildContext context, {Size? minimumSize}) {
    final colors = Theme.of(context).colorScheme;
    return FilledButton.styleFrom(
      backgroundColor: colors.secondaryContainer,
      foregroundColor: colors.onSecondaryContainer,
      minimumSize: minimumSize,
    );
  }

  static ThemeData _build(Brightness brightness, AppColor color) {
    // Textos secundários (subtítulos, detalhes) em cinza neutro, sem o tom da
    // cor do tema, para contrastar com os títulos. A marca já traz os seus.
    final scheme = color.scheme(brightness);
    final colorScheme = color.isBrand
        ? scheme
        : scheme.copyWith(
            onSurfaceVariant: _secondaryText(brightness),
            // No escuro, bordas de campos e botões mais discretas.
            outline: brightness == Brightness.dark
                ? const Color(0xFF4F5452)
                : null,
          );
    final textTheme = ThemeData(
      brightness: brightness,
      fontFamily: fontFamily,
    ).textTheme;
    return ThemeData(
      colorScheme: colorScheme,
      useMaterial3: true,
      fontFamily: fontFamily,
      // Cards planos: sem sombra, separados só pela cor do fundo.
      cardTheme: const CardThemeData(elevation: 0),
      listTileTheme: ListTileThemeData(
        subtitleTextStyle: textTheme.bodyMedium?.copyWith(
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: color.action,
          foregroundColor: color.onAction,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: color.action,
        foregroundColor: color.onAction,
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Cores da marca, as mesmas do site.
abstract final class BrandColors {
  /// Destaques; também a cor do símbolo e do "League" nos arquivos do logo.
  static const lime = Color(0xFFD1DB58);

  /// O limão no tema claro, escuro o bastante para ler sobre o fundo claro.
  static const olive = Color(0xFF5B6414);

  /// Só botões de ação.
  static const pink = Color(0xFFE97C99);

  /// Fundo do tema escuro e texto do claro.
  static const deepGreen = Color(0xFF011915);
}

/// Cor que o usuário escolhe para o app (a do time, por exemplo). O tema
/// inteiro, claro e escuro, é gerado a partir dela.
class AppColor {
  /// Cor com tom: a paleta vem dela.
  const AppColor(this.id, this.name, this.color)
    : isBrand = false,
      pureBlack = false,
      lightAccent = null,
      darkAccent = null;

  /// A cor da marca: esquemas próprios, claro e escuro, com os tons do site.
  const AppColor.brand(this.id, this.name, this.color)
    : isBrand = true,
      pureBlack = false,
      lightAccent = null,
      darkAccent = null;

  /// Cinza ou preto: superfícies neutras e o destaque nos tons dados (no
  /// escuro, um tom claro, senão o destaque some no fundo).
  const AppColor.neutral(
    this.id,
    this.name,
    this.color, {
    required Color this.lightAccent,
    required Color this.darkAccent,
    this.pureBlack = false,
  }) : isBrand = false;

  final String id;
  final String name;

  /// A cor mostrada na escolha.
  final Color color;

  /// Destaque das cores neutras no tema claro e no escuro.
  final Color? lightAccent;
  final Color? darkAccent;

  /// No tema escuro, fundo preto puro.
  final bool pureBlack;

  /// A paleta da marca, com o rosa nos botões de ação ([action]).
  final bool isBrand;

  /// Cor dos botões de ação; nula, eles seguem o destaque do tema.
  Color? get action => isBrand ? BrandColors.pink : null;

  /// Texto e ícone sobre [action].
  Color? get onAction => isBrand ? BrandColors.deepGreen : null;

  bool get isNeutral => lightAccent != null;

  /// Esquema de cores do tema [brightness]. Com [pureBlack], no escuro o
  /// fundo é preto (#000000) e as superfícies, cinzas neutros, sem o tom da
  /// cor.
  ColorScheme scheme(Brightness brightness) {
    final scheme = _scheme(brightness);
    return pureBlack && brightness == Brightness.dark
        ? scheme.copyWith(
            surface: Colors.black,
            surfaceDim: Colors.black,
            surfaceBright: const Color(0xFF242424),
            surfaceContainerLowest: Colors.black,
            surfaceContainerLow: const Color(0xFF0A0A0A),
            surfaceContainer: const Color(0xFF121212),
            surfaceContainerHigh: const Color(0xFF1A1A1A),
            surfaceContainerHighest: const Color(0xFF242424),
          )
        : scheme;
  }

  ColorScheme _scheme(Brightness brightness) {
    if (isBrand) {
      return brightness == Brightness.dark ? _brandDark : _brandLight;
    }
    final accent = brightness == Brightness.dark ? darkAccent : lightAccent;
    if (accent == null) {
      return ColorScheme.fromSeed(seedColor: color, brightness: brightness);
    }
    // Sem tom: a variante monocromática não puxa para nenhuma cor.
    final base = ColorScheme.fromSeed(
      seedColor: color,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
    );
    final onAccent =
        ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
        ? Colors.white
        : Colors.black;
    return base.copyWith(primary: accent, onPrimary: onAccent);
  }
}

final _brandDark =
    ColorScheme.fromSeed(
      seedColor: BrandColors.lime,
      brightness: Brightness.dark,
    ).copyWith(
      primary: BrandColors.lime,
      onPrimary: BrandColors.deepGreen,
      primaryContainer: const Color(0xFF3B4413),
      onPrimaryContainer: const Color(0xFFEAF0A6),
      secondary: const Color(0xFFABC4BA),
      onSecondary: BrandColors.deepGreen,
      secondaryContainer: const Color(0xFF1C4A3F),
      onSecondaryContainer: const Color(0xFFF4F4F4),
      tertiary: const Color(0xFF9CC9F5),
      onTertiary: BrandColors.deepGreen,
      tertiaryContainer: const Color(0xFF1D3F5C),
      onTertiaryContainer: const Color(0xFFD6E9FB),
      surface: BrandColors.deepGreen,
      surfaceDim: BrandColors.deepGreen,
      surfaceBright: const Color(0xFF1C4A3F),
      surfaceContainerLowest: const Color(0xFF01120F),
      surfaceContainerLow: const Color(0xFF061F1A),
      surfaceContainer: const Color(0xFF0A2C25),
      surfaceContainerHigh: const Color(0xFF10362D),
      surfaceContainerHighest: const Color(0xFF153F35),
      onSurface: const Color(0xFFF4F4F4),
      onSurfaceVariant: const Color(0xFFABC4BA),
      outline: const Color(0xFF45705F),
      outlineVariant: const Color(0xFF1C4A3F),
      inverseSurface: const Color(0xFFF4F4F4),
      onInverseSurface: BrandColors.deepGreen,
      inversePrimary: BrandColors.olive,
      surfaceTint: BrandColors.lime,
    );

final _brandLight = ColorScheme.fromSeed(seedColor: BrandColors.lime).copyWith(
  primary: BrandColors.olive,
  onPrimary: Colors.white,
  primaryContainer: const Color(0xFFE8EDB4),
  onPrimaryContainer: const Color(0xFF353B08),
  secondary: const Color(0xFF4D625A),
  onSecondary: Colors.white,
  secondaryContainer: const Color(0xFFD3E4DB),
  onSecondaryContainer: BrandColors.deepGreen,
  tertiary: const Color(0xFF2A6496),
  onTertiary: Colors.white,
  tertiaryContainer: const Color(0xFFD3E6F8),
  onTertiaryContainer: const Color(0xFF0B2F4D),
  surface: const Color(0xFFF3F6F2),
  surfaceDim: const Color(0xFFD6DFD7),
  surfaceBright: Colors.white,
  surfaceContainerLowest: Colors.white,
  surfaceContainerLow: Colors.white,
  surfaceContainer: const Color(0xFFEAF0EA),
  surfaceContainerHigh: const Color(0xFFE3EBE4),
  surfaceContainerHighest: const Color(0xFFDCE6DE),
  onSurface: BrandColors.deepGreen,
  onSurfaceVariant: const Color(0xFF4D625A),
  outline: const Color(0xFF71867C),
  outlineVariant: const Color(0xFFC9D6CE),
  inverseSurface: BrandColors.deepGreen,
  onInverseSurface: const Color(0xFFF4F4F4),
  inversePrimary: BrandColors.lime,
  surfaceTint: BrandColors.olive,
);

/// As cores oferecidas; a primeira (a da marca) é a padrão e a das telas
/// antes do login.
const appColors = <AppColor>[
  // O id continua 'green': é o que está salvo nos aparelhos.
  AppColor.brand('green', 'SportLeague', BrandColors.lime),
  AppColor('lime', 'Verde-limão', Color(0xFF7CB342)),
  AppColor('olive', 'Oliva', Color(0xFF808000)),
  AppColor('teal', 'Verde-água', Color(0xFF00897B)),
  AppColor('cyan', 'Turquesa', Color(0xFF00ACC1)),
  AppColor('sky', 'Azul-celeste', Color(0xFF29B6F6)),
  AppColor('blue', 'Azul', Color(0xFF1E88E5)),
  AppColor('royal', 'Azul-royal', Color(0xFF2962FF)),
  AppColor('navy', 'Azul-marinho', Color(0xFF1A237E)),
  AppColor('indigo', 'Índigo', Color(0xFF3949AB)),
  AppColor('purple', 'Roxo', Color(0xFF7B1FA2)),
  AppColor('violet', 'Violeta', Color(0xFF9575CD)),
  AppColor('lilac', 'Lilás', Color(0xFFC8A2C8)),
  AppColor('pink', 'Rosa', Color(0xFFEC407A)),
  AppColor('magenta', 'Magenta', Color(0xFFC2185B)),
  AppColor('red', 'Vermelho', Color(0xFFE53935)),
  AppColor('wine', 'Bordô', Color(0xFF880E4F)),
  AppColor('salmon', 'Salmão', Color(0xFFFA8072)),
  AppColor('coral', 'Coral', Color(0xFFFF7043)),
  AppColor('orange', 'Laranja', Color(0xFFFB8C00)),
  AppColor('mustard', 'Mostarda', Color(0xFFE1AD01)),
  AppColor('yellow', 'Amarelo', Color(0xFFFDD835)),
  AppColor('gold', 'Dourado', Color(0xFFC9A227)),
  AppColor('brown', 'Marrom', Color(0xFF6D4C41)),
  AppColor('slate', 'Grafite', Color(0xFF546E7A)),
  AppColor.neutral(
    'grey',
    'Cinza',
    Color(0xFF9E9E9E),
    lightAccent: Color(0xFF6B6B6B),
    darkAccent: Color(0xFFBDBDBD),
  ),
  AppColor.neutral(
    'darkgrey',
    'Cinza-escuro',
    Color(0xFF424242),
    lightAccent: Color(0xFF3A3A3A),
    darkAccent: Color(0xFF9E9E9E),
  ),
  AppColor.neutral(
    'black',
    'Preto',
    Color(0xFF000000),
    lightAccent: Color(0xFF000000),
    darkAccent: Color(0xFFFFFFFF),
    pureBlack: true,
  ),
];

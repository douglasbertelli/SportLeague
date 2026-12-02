import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Carregamento com o formato do conteúdo (shimmer), no lugar da rodinha.
///
/// Os esqueletos são desenhados à parte (e não os cards reais com dados de
/// exemplo) porque os cards reais buscam dados sozinhos. Com "reduzir
/// animações" ligado no celular, os blocos aparecem parados.
class SkeletonZone extends StatelessWidget {
  const SkeletonZone({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final base = colors.surfaceContainerHighest;
    final effect = MediaQuery.disableAnimationsOf(context)
        ? SolidColorEffect(color: base)
        : ShimmerEffect(
            baseColor: base,
            highlightColor: Color.lerp(base, colors.surface, 0.6)!,
            duration: const Duration(milliseconds: 1400),
          );
    return Semantics(
      label: 'Carregando',
      child: ExcludeSemantics(
        child: Skeletonizer.zone(effect: effect, child: child),
      ),
    );
  }
}

/// Lista de esqueletos que não rola, com o mesmo [padding] da lista real.
class SkeletonList extends StatelessWidget {
  const SkeletonList({
    super.key,
    this.count = 6,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 96),
    this.spacing = 0,
    this.header = false,
    this.top,
    this.item = const SkeletonTile(),
  });

  final int count;
  final EdgeInsetsGeometry padding;

  /// Espaço entre os itens (os cards já têm margem própria).
  final double spacing;

  /// Uma linha curta no topo, como "12 atletas".
  final bool header;

  /// Um bloco antes dos itens (ex.: o saldo do caixa).
  final Widget? top;
  final Widget item;

  @override
  Widget build(BuildContext context) => SkeletonZone(
    child: ListView(
      padding: padding,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        if (top case final top?) ...[top, const SizedBox(height: 12)],
        if (header) ...[
          const Bone.text(words: 2, fontSize: 14),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < count; i++) ...[
          if (i > 0 && spacing > 0) SizedBox(height: spacing),
          item,
        ],
      ],
    ),
  );
}

/// Card com foto (círculo ou quadrado), título e subtítulo: atletas, times,
/// campeonatos, notificações…
class SkeletonTile extends StatelessWidget {
  const SkeletonTile({
    super.key,
    this.square = false,
    this.trailing = true,
    this.subtitleLines = 1,
  });

  /// Foto quadrada (de cantos arredondados) em vez de redonda.
  final bool square;
  final bool trailing;
  final int subtitleLines;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: square
          ? const Bone.square(size: 40, uniRadius: 8)
          : const Bone.circle(size: 40),
      title: const Bone.text(words: 3),
      subtitle: subtitleLines == 1
          ? const Bone.text(words: 5, fontSize: 12)
          : Bone.multiText(lines: subtitleLines, fontSize: 12),
      trailing: trailing ? const Bone.icon(size: 20) : null,
    ),
  );
}

/// O card do jogo: a faixa com os dois times e o placar, e os detalhes.
class GameCardSkeleton extends StatelessWidget {
  const GameCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      color: colors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: colors.surfaceContainerHigh,
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Bone.circle(size: 48),
                  SizedBox(width: 8),
                  Expanded(child: Bone.text(words: 1)),
                  Bone(width: 64, height: 24, uniRadius: 6),
                  Expanded(
                    child: Bone.text(words: 1, textAlign: TextAlign.end),
                  ),
                  SizedBox(width: 8),
                  Bone.circle(size: 48),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Bone.icon(size: 20),
                    SizedBox(width: 8),
                    Bone.text(words: 2),
                    SizedBox(width: 24),
                    Bone.icon(size: 20),
                    SizedBox(width: 8),
                    Bone.text(words: 1),
                  ],
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Bone.icon(size: 20),
                    SizedBox(width: 8),
                    Bone.text(words: 2),
                    SizedBox(width: 24),
                    Bone.icon(size: 20),
                    SizedBox(width: 8),
                    Bone.text(words: 1),
                  ],
                ),
                SizedBox(height: 12),
                Row(
                  children: [
                    Bone.icon(size: 20),
                    SizedBox(width: 8),
                    Expanded(child: Bone.text(words: 5)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Publicação do mural: quem publicou e o texto.
class PostCardSkeleton extends StatelessWidget {
  const PostCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Bone.circle(size: 36),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone.text(words: 2),
                    SizedBox(height: 4),
                    Bone.text(words: 2, fontSize: 12),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 16),
          Bone.multiText(lines: 3),
        ],
      ),
    ),
  );
}

/// Perfil do time: a capa, o escudo com o nome e as linhas de informação.
class ProfileSkeleton extends StatelessWidget {
  const ProfileSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SkeletonZone(
    child: ListView(
      physics: const NeverScrollableScrollPhysics(),
      children: const [
        SkeletonBlock(height: 160, radius: 0),
        Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Bone.circle(size: 72),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Bone.text(words: 2, fontSize: 22),
                    SizedBox(height: 8),
                    Bone.text(words: 4, fontSize: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(child: SkeletonBlock(height: 64, radius: 12)),
              SizedBox(width: 8),
              Expanded(child: SkeletonBlock(height: 64, radius: 12)),
              SizedBox(width: 8),
              Expanded(child: SkeletonBlock(height: 64, radius: 12)),
            ],
          ),
        ),
        SizedBox(height: 16),
        ListTile(leading: Bone.icon(size: 24), title: Bone.text(words: 3)),
        ListTile(leading: Bone.icon(size: 24), title: Bone.text(words: 3)),
        ListTile(leading: Bone.icon(size: 24), title: Bone.text(words: 3)),
      ],
    ),
  );
}

/// Um bloco de [height] (quadros de números, resumo do caixa…).
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({super.key, required this.height, this.radius = 16});

  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) =>
      Bone(width: double.infinity, height: height, uniRadius: radius);
}

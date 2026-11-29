import 'dart:math';
import 'dart:ui' as ui show Gradient;

import 'package:flutter/painting.dart';

/// Fundos com tema de vôlei, desenhados na cor de destaque ([accent]) por
/// cima do fundo já pintado. Tudo proporcional ao tamanho do banner, para
/// sair igual no quadrado, no feed e no story.

/// Uma bola de vôlei grande no canto de baixo, cortada pela borda.
void paintVolleyball(Canvas canvas, Size size, Color accent) {
  final radius = size.width * 0.62;
  final center = Offset(size.width * 0.8, size.height - radius * 0.45);
  _drawVolleyball(canvas, center, radius, accent, rotation: -0.35);
}

/// A rede de vôlei atravessando o banner, com as antenas, os postes e a
/// bola passando por cima.
void paintVolleyNet(Canvas canvas, Size size, Color accent) {
  final w = size.width;
  final h = size.height;
  final top = h * 0.5;
  final height = w * 0.26;
  final bottom = top + height;
  const tape = 8.0;

  // Os postes, das bordas até o chão.
  final post = Paint()
    ..color = accent.withValues(alpha: 0.4)
    ..strokeWidth = 6;
  canvas
    ..drawLine(Offset(8, top - 10), Offset(8, h), post)
    ..drawLine(Offset(w - 8, top - 10), Offset(w - 8, h), post);

  // A malha em quadrados.
  final mesh = Paint()
    ..color = accent.withValues(alpha: 0.22)
    ..strokeWidth = 1.2;
  const cell = 12.0;
  for (var x = 8.0; x <= w - 8; x += cell) {
    canvas.drawLine(Offset(x, top), Offset(x, bottom), mesh);
  }
  for (var y = top; y <= bottom; y += cell) {
    canvas.drawLine(Offset(8, y), Offset(w - 8, y), mesh);
  }

  // A faixa de cima (larga) e a de baixo (fina).
  canvas
    ..drawRect(
      Rect.fromLTRB(8, top - tape / 2, w - 8, top + tape / 2),
      Paint()..color = accent.withValues(alpha: 0.55),
    )
    ..drawRect(
      Rect.fromLTRB(8, bottom - 2, w - 8, bottom + 2),
      Paint()..color = accent.withValues(alpha: 0.4),
    );

  // As antenas listradas, passando acima da faixa.
  final antennaTop = top - w * 0.2;
  for (final x in [w * 0.1, w * 0.9]) {
    const segments = 8;
    final step = (bottom - antennaTop) / segments;
    for (var i = 0; i < segments; i++) {
      canvas.drawLine(
        Offset(x, antennaTop + i * step),
        Offset(x, antennaTop + (i + 1) * step),
        Paint()
          ..color = accent.withValues(alpha: i.isEven ? 0.7 : 0.25)
          ..strokeWidth = 3,
      );
    }
  }

  // A bola subindo por cima da rede, com o rastro.
  final ball = Offset(w * 0.68, top - w * 0.2);
  final ballRadius = w * 0.075;
  _speedLines(
    canvas,
    ball,
    ballRadius,
    direction: pi * 0.78,
    accent: accent,
    lines: 3,
    length: w * 0.18,
  );
  _drawVolleyball(canvas, ball, ballRadius, accent, strong: true);

  // A linha do chão.
  canvas.drawLine(
    Offset(0, h - 18),
    Offset(w, h - 18),
    Paint()
      ..color = accent.withValues(alpha: 0.18)
      ..strokeWidth = 2,
  );
}

/// A quadra de vôlei vista de cima: as linhas de fundo e laterais, a rede no
/// meio e as linhas de ataque (3 m), com o tracejado fora da quadra.
void paintVolleyCourt(Canvas canvas, Size size, Color accent) {
  final w = size.width;
  final h = size.height;
  // A quadra tem 9 × 18 m.
  final length = min(h - 40, (w - 70) * 2);
  final court = Rect.fromCenter(
    center: size.center(Offset.zero),
    width: length / 2,
    height: length,
  );

  // A área de jogo, um pouco mais clara, e a zona livre em volta.
  canvas
    ..drawRect(
      court.inflate(16),
      Paint()..color = accent.withValues(alpha: 0.04),
    )
    ..drawRect(court, Paint()..color = accent.withValues(alpha: 0.08));

  final line = Paint()
    ..color = accent.withValues(alpha: 0.42)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3;
  canvas.drawRect(court, line);

  // As linhas de ataque, a 3 m da rede (um sexto da quadra), com o
  // tracejado que continua fora das laterais.
  final attack = court.height / 6;
  for (final y in [court.center.dy - attack, court.center.dy + attack]) {
    canvas.drawLine(Offset(court.left, y), Offset(court.right, y), line);
    for (final side in const [-1, 1]) {
      final edge = side < 0 ? court.left : court.right;
      for (var i = 0; i < 3; i++) {
        final start = edge + side * (6 + i * 10);
        canvas.drawLine(
          Offset(start, y),
          Offset(start + side * 5, y),
          Paint()
            ..color = accent.withValues(alpha: 0.42)
            ..strokeWidth = 3,
        );
      }
    }
  }

  // A rede no meio, passando das laterais, com os postes.
  final net = court.center.dy;
  canvas.drawLine(
    Offset(court.left - 18, net),
    Offset(court.right + 18, net),
    Paint()
      ..color = accent.withValues(alpha: 0.7)
      ..strokeWidth = 5,
  );
  final post = Paint()..color = accent.withValues(alpha: 0.7);
  canvas
    ..drawCircle(Offset(court.left - 22, net), 5, post)
    ..drawCircle(Offset(court.right + 22, net), 5, post);
}

/// Vôlei de praia: o sol no alto, o mar e a areia, com a rede fincada e a
/// bola.
void paintBeach(Canvas canvas, Size size, Color accent) {
  final w = size.width;
  final h = size.height;

  // O sol, com o brilho em volta.
  final sun = Offset(w * 0.78, h * 0.2);
  final sunRadius = w * 0.11;
  canvas
    ..drawCircle(
      sun,
      sunRadius * 2.6,
      Paint()
        ..shader = RadialGradient(
          colors: [accent.withValues(alpha: 0.22), accent.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: sun, radius: sunRadius * 2.6)),
    )
    ..drawCircle(
      sun,
      sunRadius,
      Paint()..color = accent.withValues(alpha: 0.4),
    );

  // O mar: ondas finas no horizonte.
  final horizon = h * 0.56;
  for (var i = 0; i < 3; i++) {
    final base = horizon + i * 12;
    final path = Path()..moveTo(0, base);
    for (var x = 0.0; x <= w; x += 4) {
      path.lineTo(x, base + 3 * sin(x / 18 + i * 1.7));
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = accent.withValues(alpha: 0.28 - i * 0.06)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
  }

  // A areia em duna, com os grãos.
  final sandTop = h * 0.68;
  final sand = Path()..moveTo(0, sandTop + 12);
  for (var x = 0.0; x <= w; x += 6) {
    sand.lineTo(x, sandTop + 12 * cos(x / w * pi * 1.4));
  }
  sand
    ..lineTo(w, h)
    ..lineTo(0, h)
    ..close();
  canvas.drawPath(sand, Paint()..color = accent.withValues(alpha: 0.14));
  final grains = Random(7);
  final grain = Paint()..color = accent.withValues(alpha: 0.3);
  for (var i = 0; i < 160; i++) {
    final point = Offset(
      grains.nextDouble() * w,
      sandTop + 14 + grains.nextDouble() * (h - sandTop - 14),
    );
    canvas.drawCircle(point, 0.6 + grains.nextDouble(), grain);
  }

  // A rede fincada na areia, à esquerda.
  final left = w * 0.08;
  final right = w * 0.5;
  final postTop = sandTop - w * 0.3;
  final ground = sandTop + 10;
  final post = Paint()
    ..color = accent.withValues(alpha: 0.5)
    ..strokeWidth = 4;
  canvas
    ..drawLine(Offset(left, postTop), Offset(left, ground), post)
    ..drawLine(Offset(right, postTop), Offset(right, ground), post);
  final netBottom = postTop + w * 0.11;
  final mesh = Paint()
    ..color = accent.withValues(alpha: 0.25)
    ..strokeWidth = 1;
  for (var x = left; x <= right; x += 9) {
    canvas.drawLine(Offset(x, postTop + 4), Offset(x, netBottom), mesh);
  }
  for (var y = postTop + 4; y <= netBottom; y += 9) {
    canvas.drawLine(Offset(left, y), Offset(right, y), mesh);
  }
  canvas.drawLine(
    Offset(left, postTop + 3),
    Offset(right, postTop + 3),
    Paint()
      ..color = accent.withValues(alpha: 0.55)
      ..strokeWidth = 4,
  );

  // A bola na areia, à direita.
  _drawVolleyball(
    canvas,
    Offset(w * 0.76, h - w * 0.16),
    w * 0.09,
    accent,
    strong: true,
  );
}

/// A cortada: a bola descendo em diagonal com o rastro de velocidade e o
/// impacto no chão.
void paintSpike(Canvas canvas, Size size, Color accent) {
  final w = size.width;
  final h = size.height;
  final ball = Offset(w * 0.4, h * 0.7);
  final radius = w * 0.13;
  // A bola vem do alto, à direita.
  const from = -pi * 0.27;

  // O impacto: ondas no chão, à frente da bola.
  final impact = Offset(w * 0.18, h - 24);
  for (var i = 1; i <= 3; i++) {
    canvas.drawOval(
      Rect.fromCenter(center: impact, width: i * w * 0.18, height: i * 14),
      Paint()
        ..color = accent.withValues(alpha: 0.32 - i * 0.07)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  _speedLines(
    canvas,
    ball,
    radius,
    direction: from,
    accent: accent,
    lines: 5,
    length: w * 0.7,
  );
  _drawVolleyball(canvas, ball, radius, accent, rotation: 0.5, strong: true);
}

/// O ginásio: o piso de tacos de madeira e o canto da quadra.
void paintGym(Canvas canvas, Size size, Color accent) {
  final w = size.width;
  final h = size.height;
  const plank = 24.0;
  const piece = 96.0;
  final seam = Paint()
    ..color = accent.withValues(alpha: 0.14)
    ..strokeWidth = 1;
  var column = 0;
  for (var x = 0.0; x < w; x += plank, column++) {
    // Tábuas alternadas, com as emendas desencontradas.
    canvas
      ..drawRect(
        Rect.fromLTWH(x, 0, plank, h),
        Paint()..color = accent.withValues(alpha: column.isEven ? 0.05 : 0.09),
      )
      ..drawLine(Offset(x, 0), Offset(x, h), seam);
    for (var y = (column * 37) % piece; y < h; y += piece) {
      canvas.drawLine(Offset(x, y), Offset(x + plank, y), seam);
    }
  }

  // O canto da quadra: a lateral, a linha de fundo e a de ataque.
  final line = Paint()
    ..color = accent.withValues(alpha: 0.45)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  final side = w * 0.14;
  final end = h * 0.86;
  canvas
    ..drawLine(Offset(side, 0), Offset(side, end), line)
    ..drawLine(Offset(side, end), Offset(w, end), line)
    ..drawLine(Offset(side, h * 0.3), Offset(w, h * 0.3), line);
  // O brilho do piso encerado.
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.3, -0.4),
        radius: 0.8,
        colors: [accent.withValues(alpha: 0.12), accent.withValues(alpha: 0)],
      ).createShader(rect),
  );
}

/// O rodízio na prancheta: meia quadra com as seis posições numeradas e as
/// setas no sentido horário.
void paintRotation(Canvas canvas, Size size, Color accent) {
  final w = size.width;
  final h = size.height;
  // Meia quadra (9 × 9 m), na parte de baixo; a rede em cima dela.
  final side = min(w - 60, h * 0.6);
  final court = Rect.fromLTWH((w - side) / 2, h - side - 30, side, side);

  final line = Paint()
    ..color = accent.withValues(alpha: 0.32)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5;
  canvas
    ..drawRect(court, Paint()..color = accent.withValues(alpha: 0.05))
    ..drawRect(court, line)
    ..drawLine(
      Offset(court.left, court.top + side / 3),
      Offset(court.right, court.top + side / 3),
      line,
    )
    ..drawLine(
      Offset(court.left - 16, court.top),
      Offset(court.right + 16, court.top),
      Paint()
        ..color = accent.withValues(alpha: 0.6)
        ..strokeWidth = 5,
    );

  // As posições: 4 3 2 na rede, 5 6 1 no fundo.
  Offset at(int column, int row) => Offset(
    court.left + side * (column + 0.5) / 3,
    court.top + side * (row == 0 ? 1 / 6 : 2 / 3),
  );
  final positions = {
    1: at(2, 1),
    2: at(2, 0),
    3: at(1, 0),
    4: at(0, 0),
    5: at(0, 1),
    6: at(1, 1),
  };
  final radius = side * 0.075;

  // O rodízio vai no sentido horário: 1 → 6 → 5 → 4 → 3 → 2 → 1.
  final arrow = Paint()
    ..color = accent.withValues(alpha: 0.4)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;
  for (var number = 1; number <= 6; number++) {
    final from = positions[number]!;
    final to = positions[number == 1 ? 6 : number - 1]!;
    final direction = (to - from) / (to - from).distance;
    final start = from + direction * (radius + 6);
    final end = to - direction * (radius + 6);
    _dashed(canvas, start, end, arrow);
    final head = direction.direction;
    for (final turn in const [0.5, -0.5]) {
      canvas.drawLine(end, end - Offset.fromDirection(head + turn, 8), arrow);
    }
  }

  for (final MapEntry(key: number, value: center) in positions.entries) {
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()..color = accent.withValues(alpha: 0.18),
      )
      ..drawCircle(
        center,
        radius,
        Paint()
          ..color = accent.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    final text = TextPainter(
      text: TextSpan(
        text: '$number',
        style: TextStyle(
          color: accent.withValues(alpha: 0.75),
          fontSize: radius * 1.1,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
    text.dispose();
  }
}

/// Uma bola de vôlei: três gomos curvos saindo do centro, cada um com as
/// faixas paralelas, e o volume mais claro no alto. [strong] deixa a bola
/// mais visível (as pequenas, que não ficam atrás dos textos).
void _drawVolleyball(
  Canvas canvas,
  Offset center,
  double radius,
  Color accent, {
  double rotation = 0,
  bool strong = false,
}) {
  final boost = strong ? 1.8 : 1.0;
  final ball = Rect.fromCircle(center: center, radius: radius);
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.5),
        radius: 0.9,
        colors: [
          accent.withValues(alpha: 0.2 * boost),
          accent.withValues(alpha: 0.06 * boost),
        ],
      ).createShader(ball),
  );

  // As costuras entre os gomos: do centro até a borda, curvas.
  Offset rim(double angle) => center + Offset.fromDirection(angle, radius);
  Offset bend(double angle) =>
      center + Offset.fromDirection(angle - 0.7, radius * 0.6);
  final seam = Paint()
    ..color = accent.withValues(alpha: min(0.4 * boost, 0.9))
    ..style = PaintingStyle.stroke
    ..strokeWidth = max(1.2, radius * 0.02)
    ..strokeCap = StrokeCap.round;
  final stripe = Paint()
    ..color = accent.withValues(alpha: min(0.26 * boost, 0.7))
    ..style = PaintingStyle.stroke
    ..strokeWidth = max(1, radius * 0.015);

  for (var k = 0; k < 3; k++) {
    final start = rotation + k * 2 * pi / 3;
    final stop = start + 2 * pi / 3;
    // O gomo: do centro pela costura até a borda, pela borda até a próxima
    // costura e de volta ao centro.
    final panel = Path()
      ..moveTo(center.dx, center.dy)
      ..quadraticBezierTo(
        bend(start).dx,
        bend(start).dy,
        rim(start).dx,
        rim(start).dy,
      )
      ..arcTo(ball, start, 2 * pi / 3, false)
      ..quadraticBezierTo(bend(stop).dx, bend(stop).dy, center.dx, center.dy)
      ..close();
    if (k == 0) {
      canvas.drawPath(
        panel,
        Paint()..color = accent.withValues(alpha: 0.1 * boost),
      );
    }
    // As faixas do gomo: arcos de um círculo de fora da bola, que dentro do
    // gomo ficam curvas e paralelas.
    final pivot = center + Offset.fromDirection(start + pi / 3, radius * 1.3);
    canvas
      ..save()
      ..clipPath(panel);
    for (final r in [0.62, 0.9]) {
      canvas.drawCircle(pivot, radius * r, stripe);
    }
    canvas
      ..restore()
      ..drawPath(
        Path()
          ..moveTo(center.dx, center.dy)
          ..quadraticBezierTo(
            bend(start).dx,
            bend(start).dy,
            rim(start).dx,
            rim(start).dy,
          ),
        seam,
      );
  }
  canvas.drawCircle(
    center,
    radius,
    Paint()
      ..color = accent.withValues(alpha: min(0.4 * boost, 0.85))
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, radius * 0.03),
  );
}

/// O rastro atrás da bola em [center]: linhas que saem para o lado de
/// [direction] (o lado de onde a bola veio), mais fracas na ponta.
void _speedLines(
  Canvas canvas,
  Offset center,
  double radius, {
  required double direction,
  required Color accent,
  required int lines,
  required double length,
}) {
  final along = Offset.fromDirection(direction);
  final across = Offset.fromDirection(direction + pi / 2);
  for (var i = 0; i < lines; i++) {
    // Espalhadas pela largura da bola; as do meio são mais compridas.
    final t = lines == 1 ? 0.0 : i / (lines - 1) * 2 - 1;
    final start = center + across * (t * radius * 0.8) + along * radius * 0.9;
    final end = start + along * (length * (1 - 0.45 * t.abs()));
    canvas.drawLine(
      start,
      end,
      Paint()
        ..shader = ui.Gradient.linear(start, end, [
          accent.withValues(alpha: 0.45),
          accent.withValues(alpha: 0),
        ])
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }
}

/// A linha de [from] a [to], tracejada.
void _dashed(Canvas canvas, Offset from, Offset to, Paint paint) {
  final total = (to - from).distance;
  if (total == 0) return;
  final step = (to - from) / total;
  const dash = 5.0;
  const gap = 4.0;
  for (var d = 0.0; d < total; d += dash + gap) {
    canvas.drawLine(from + step * d, from + step * min(d + dash, total), paint);
  }
}

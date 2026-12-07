import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Touche marocaine : étoile à 8 branches (khatam), motif zellige, arche mauresque, séparateur.

/// Chemin d'une étoile à 8 branches (deux carrés superposés), centrée en [c], de rayon [r].
Path starPath(Offset c, double r) {
  final inner = r * 0.7654; // intersection des côtés des deux carrés
  final p = Path();
  for (var k = 0; k < 16; k++) {
    final radius = k.isEven ? r : inner;
    final a = -math.pi / 2 + k * math.pi / 8;
    final pt = Offset(c.dx + radius * math.cos(a), c.dy + radius * math.sin(a));
    if (k == 0) {
      p.moveTo(pt.dx, pt.dy);
    } else {
      p.lineTo(pt.dx, pt.dy);
    }
  }
  p.close();
  return p;
}

/// Petite étoile pleine (puces, titres de section).
class ZelligeStar extends StatelessWidget {
  final double size;
  final Color color;
  final bool outlined;
  const ZelligeStar({super.key, this.size = 16, this.color = const Color(0xFFC8962E), this.outlined = false});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _StarPainter(color, outlined)),
      );
}

class _StarPainter extends CustomPainter {
  final Color color;
  final bool outlined;
  _StarPainter(this.color, this.outlined);
  @override
  void paint(Canvas canvas, Size size) {
    final path = starPath(size.center(Offset.zero), size.shortestSide / 2);
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = outlined ? PaintingStyle.stroke : PaintingStyle.fill
      ..strokeWidth = math.max(1.0, size.shortestSide * 0.08);
    canvas.drawPath(path, paint);
    if (!outlined) {
      // Petit cœur creux pour rappeler le zellige.
      final hole = Paint()
        ..color = Colors.black.withOpacity(0.18)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(size.center(Offset.zero), size.shortestSide * 0.12, hole);
    }
  }

  @override
  bool shouldRepaint(covariant _StarPainter old) => old.color != color || old.outlined != outlined;
}

/// Motif zellige répété (étoiles à 8 branches reliées par des losanges), à poser en fond.
class ZelligePattern extends StatelessWidget {
  final Color color;
  final double opacity;
  final double cell;
  const ZelligePattern({super.key, this.color = Colors.white, this.opacity = 0.07, this.cell = 56});
  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          painter: _PatternPainter(color.withOpacity(opacity), cell),
          size: Size.infinite,
        ),
      );
}

class _PatternPainter extends CustomPainter {
  final Color color;
  final double cell;
  _PatternPainter(this.color, this.cell);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || size.width.isInfinite || size.height.isInfinite) return;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = color.withOpacity(color.opacity * 0.55)
      ..style = PaintingStyle.fill;
    final cols = (size.width / cell).ceil() + 1;
    final rows = (size.height / cell).ceil() + 1;
    for (var i = 0; i < cols; i++) {
      for (var j = 0; j < rows; j++) {
        final c = Offset(i * cell + cell / 2, j * cell + cell / 2);
        canvas.drawPath(starPath(c, cell * 0.46), line);
        canvas.drawPath(starPath(c, cell * 0.2), fill);
        // Losange au croisement de quatre étoiles.
        final d = Offset(c.dx + cell / 2, c.dy + cell / 2);
        final s = cell * 0.1;
        final diamond = Path()
          ..moveTo(d.dx, d.dy - s)
          ..lineTo(d.dx + s, d.dy)
          ..lineTo(d.dx, d.dy + s)
          ..lineTo(d.dx - s, d.dy)
          ..close();
        canvas.drawPath(diamond, fill);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PatternPainter old) => old.color != color || old.cell != cell;
}

/// Séparateur ornemental : filet, étoile, filet.
class StarDivider extends StatelessWidget {
  final Color? color;
  const StarDivider({super.key, this.color});
  @override
  Widget build(BuildContext context) {
    final c = color ?? const Color(0xFFC8962E);
    return Row(children: [
      Expanded(child: Container(height: 1, color: c.withOpacity(0.45))),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: ZelligeStar(size: 14, color: c),
      ),
      Expanded(child: Container(height: 1, color: c.withOpacity(0.45))),
    ]);
  }
}

/// Chemin d'une arche mauresque (fenêtre, porte) dans le rectangle [w] x [h].
Path archPath(double w, double h) {
  return Path()
    ..moveTo(0, h)
    ..lineTo(0, h * 0.44)
    ..cubicTo(0, h * 0.16, w * 0.36, h * 0.12, w / 2, 0)
    ..cubicTo(w * 0.64, h * 0.12, w, h * 0.16, w, h * 0.44)
    ..lineTo(w, h)
    ..close();
}

class ArchClipper extends CustomClipper<Path> {
  const ArchClipper();
  @override
  Path getClip(Size size) => archPath(size.width, size.height);
  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// Médaillon en forme d'arche, rempli en dégradé, avec filet doré.
class ArchBadge extends StatelessWidget {
  final double width, height;
  final Widget? child;
  final List<Color> colors;
  final Color border;
  const ArchBadge({
    super.key,
    required this.width,
    required this.height,
    this.child,
    this.colors = const [Color(0xFF2F63B8), Color(0xFF10265A)],
    this.border = const Color(0xFFC8962E),
  });
  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _ArchPainter(colors, border),
          child: child == null ? null : Center(child: child),
        ),
      );
}

class _ArchPainter extends CustomPainter {
  final List<Color> colors;
  final Color border;
  _ArchPainter(this.colors, this.border);
  @override
  void paint(Canvas canvas, Size size) {
    final path = archPath(size.width, size.height);
    final fill = Paint()
      ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors)
          .createShader(Offset.zero & size);
    canvas.drawPath(path, fill);
    final line = Paint()
      ..color = border
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, size.width * 0.045)
      ..isAntiAlias = true;
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant _ArchPainter old) => old.colors != colors || old.border != border;
}

/// Bordure en dents de scie dorée (bas d'un bandeau), évoquant les frises de zellige.
class ZelligeBorder extends StatelessWidget {
  final Color color;
  final double height;
  const ZelligeBorder({super.key, this.color = const Color(0xFFC8962E), this.height = 8});
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _BorderPainter(color)),
      );
}

class _BorderPainter extends CustomPainter {
  final Color color;
  _BorderPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    if (size.width.isInfinite || size.width <= 0) return;
    final step = size.height * 2;
    final paint = Paint()..color = color;
    final path = Path()..moveTo(0, size.height);
    var x = 0.0;
    while (x < size.width) {
      path.lineTo(x + step / 2, 0);
      path.lineTo(x + step, size.height);
      x += step;
    }
    path.lineTo(x, size.height);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BorderPainter old) => old.color != color;
}

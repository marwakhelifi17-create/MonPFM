import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'fx.dart';
import 'pdf_export.dart';
import 'search.dart';
import 'store.dart';
import 'theme.dart';

class StatsPage extends StatelessWidget {
  const StatsPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final cs = Theme.of(context).colorScheme;
          final h = store.focusMinutes ~/ 60, m = store.focusMinutes % 60;
          return Scaffold(
            appBar: AppBar(
              title: const Text('Bilan'),
              actions: [
                IconButton(tooltip: 'Recherche', icon: const Icon(Icons.search), onPressed: requestSearch),
                const ThemeToggle(),
              ],
            ),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  FadeSlideIn(
                    index: 0,
                    child: Wrap(spacing: 10, runSpacing: 10, children: [
                      _tile(context, Icons.task_alt, '${store.validated}/${store.tasks.length}', 'tâches validées'),
                      _tile(context, Icons.groups_outlined, '${store.sessions.length}', 'séances'),
                      _tile(context, Icons.timer_outlined, h > 0 ? '${h}h${m.toString().padLeft(2, '0')}' : '$m min', 'de focus'),
                      _tile(context, Icons.mic_none, '${store.runs.length}', 'répétitions d’oral'),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  FadeSlideIn(index: 1, child: HoverLift(child: _card(context, 'Avancement réel et prévu', _burnUp(context)))),
                  FadeSlideIn(index: 2, child: HoverLift(child: _card(context, 'Activité des 17 dernières semaines', const _Heat()))),
                  const SizedBox(height: 6),
                  FadeSlideIn(
                    index: 4,
                    child: Wrap(spacing: 10, runSpacing: 10, children: [
                      FilledButton.icon(
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('Rapport PDF pour l’encadrant'),
                        onPressed: () => exportReport(),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  Text('Le rapport s’ouvre dans l’aperçu d’impression (« Enregistrer en PDF »). Pour le transmettre directement à l’encadrant : onglet Encadrement, Documents.',
                      style: TextStyle(color: cs.outline, fontSize: 12)),
                ]),
              ),
            ),
          );
        },
      );

  Widget _tile(BuildContext context, IconData icon, String v, String l) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 190,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: cs.primaryContainer, shape: BoxShape.circle),
          child: Icon(icon, size: 18, color: cs.primary),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v, style: titleFont(18)),
          Text(l, style: TextStyle(color: cs.outline, fontSize: 12)),
        ]),
      ]),
    );
  }

  Widget _card(BuildContext context, String title, Widget child) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            child,
          ]),
        ),
      );

  Widget _burnUp(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final start = store.startDate;
    final now = DateTime.now();
    var end = store.defense ?? now.add(const Duration(days: 30));
    if (!end.isAfter(start)) end = start.add(const Duration(days: 1));
    final span = end.difference(start).inMinutes;
    final planned = span <= 0 ? 0.0 : (now.difference(start).inMinutes / span).clamp(0.0, 1.0);
    final diff = ((store.progress - planned) * 100).round();
    String verdict;
    if (store.defense == null) {
      verdict = 'Fixe ta date de soutenance (réglages) pour voir la trajectoire prévue.';
    } else if (diff >= 3) {
      verdict = 'En avance de $diff points sur le prévu.';
    } else if (diff <= -3) {
      verdict = 'En retard de ${-diff} points sur le prévu : priorise les tâches à forte priorité.';
    } else {
      verdict = 'Pile dans les temps.';
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 210,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 1300),
          curve: Curves.easeOutCubic,
          builder: (context, t, _) => CustomPaint(
            size: Size.infinite,
            painter: _BurnPainter(store.burnUp, start, end, now, cs.primary, cs.outline, cs.outlineVariant, t),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Container(width: 14, height: 3, color: cs.primary),
        const SizedBox(width: 6),
        const Text('Réel', style: TextStyle(fontSize: 12)),
        const SizedBox(width: 14),
        Container(width: 14, height: 3, color: cs.outline),
        const SizedBox(width: 6),
        const Text('Prévu', style: TextStyle(fontSize: 12)),
      ]),
      const SizedBox(height: 6),
      Text(verdict, style: TextStyle(color: cs.outline, fontSize: 13)),
    ]);
  }
}

void _txt(Canvas c, String t, Offset o, Color col, {double size = 10, int align = 0, bool vcenter = false}) {
  final tp = TextPainter(
    text: TextSpan(text: t, style: TextStyle(color: col, fontSize: size)),
    textDirection: TextDirection.ltr,
  )..layout();
  var dx = o.dx;
  if (align == 1) dx -= tp.width / 2;
  if (align == 2) dx -= tp.width;
  tp.paint(c, Offset(dx, vcenter ? o.dy - tp.height / 2 : o.dy));
}

class _BurnPainter extends CustomPainter {
  final List<(DateTime, double)> pts;
  final DateTime start, end, now;
  final Color line, text, grid;
  final double t;
  const _BurnPainter(this.pts, this.start, this.end, this.now, this.line, this.text, this.grid, this.t);

  @override
  void paint(Canvas c, Size s) {
    const l = 38.0, r = 10.0, tp = 10.0, bt = 26.0;
    final w = s.width - l - r, h = s.height - tp - bt;
    final span = end.difference(start).inMinutes;
    double xf(DateTime d) {
      final v = span <= 0 ? 0.0 : d.difference(start).inMinutes / span;
      return l + v.clamp(0.0, 1.0) * w;
    }

    double yf(double v) => tp + h - v.clamp(0.0, 1.0) * h;

    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 4; i++) {
      final y = yf(i / 4);
      c.drawLine(Offset(l, y), Offset(l + w, y), gp);
      _txt(c, '${i * 25}%', Offset(l - 6, y), text, align: 2, vcenter: true);
    }
    _txt(c, fmtDate(start), Offset(l, tp + h + 8), text);
    _txt(c, fmtDate(end), Offset(l + w, tp + h + 8), text, align: 2);

    // trajectoire prévue (pointillés)
    final plan = Path()
      ..moveTo(xf(start), yf(0))
      ..lineTo(xf(end), yf(1));
    final planPaint = Paint()
      ..color = text
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    for (final m in plan.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        c.drawPath(m.extractPath(d, math.min(d + 6, m.length)), planPaint);
        d += 11;
      }
    }

    // ligne « aujourd'hui »
    final nx = xf(now);
    final np = Paint()
      ..color = grid
      ..strokeWidth = 1.2;
    c.drawLine(Offset(nx, tp), Offset(nx, tp + h), np);

    // courbe réelle, animée
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final o = Offset(xf(pts[i].$1), yf(pts[i].$2));
      if (i == 0) {
        path.moveTo(o.dx, o.dy);
      } else {
        path.lineTo(o.dx, o.dy);
      }
    }
    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final m = metrics.first;
    final partial = m.extractPath(0, m.length * t);
    final tip = (m.getTangentForOffset(m.length * t) ?? m.getTangentForOffset(0))!.position;
    final fill = Path()
      ..moveTo(xf(pts.first.$1), yf(0))
      ..extendWithPath(partial, Offset.zero)
      ..lineTo(tip.dx, yf(0))
      ..close();
    c.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [line.withOpacity(0.30), line.withOpacity(0)],
        ).createShader(Rect.fromLTWH(l, tp, w, h)),
    );
    c.drawPath(
      partial,
      Paint()
        ..color = line
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
    c.drawCircle(tip, 6, Paint()..color = Colors.white);
    c.drawCircle(tip, 4, Paint()..color = line);
  }

  @override
  bool shouldRepaint(covariant _BurnPainter old) => true;
}

/// Carte d'activité façon GitHub : une case par jour.
class _Heat extends StatelessWidget {
  const _Heat();
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const weeks = 17;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    final first = DateTime(monday.year, monday.month, monday.day - (weeks - 1) * 7);

    Color shade(int n) {
      if (n <= 0) return cs.outlineVariant.withOpacity(0.55);
      if (n == 1) return cs.primary.withOpacity(0.32);
      if (n == 2) return cs.primary.withOpacity(0.55);
      if (n == 3) return cs.primary.withOpacity(0.78);
      return cs.primary;
    }

    Widget cell(DateTime d) {
      if (d.isAfter(today)) return const SizedBox(width: 15, height: 15);
      final n = store.activityOn(d);
      return Tooltip(
        message: '${fmtDate(d)} : ${n == 0 ? 'aucune activité' : '$n action${n > 1 ? 's' : ''}'}',
        child: Container(
          width: 15,
          height: 15,
          decoration: BoxDecoration(color: shade(n), borderRadius: BorderRadius.circular(4)),
        ),
      );
    }

    const labels = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Column(children: [
            for (final lb in labels)
              Padding(
                padding: const EdgeInsets.all(2),
                child: SizedBox(width: 15, height: 15, child: Center(child: Text(lb, style: TextStyle(fontSize: 9, color: cs.outline)))),
              ),
          ]),
          for (var w = 0; w < weeks; w++)
            Column(children: [
              for (var r = 0; r < 7; r++)
                Padding(
                  padding: const EdgeInsets.all(2),
                  child: cell(DateTime(first.year, first.month, first.day + w * 7 + r)),
                ),
            ]),
        ]),
      ),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        Text('Moins', style: TextStyle(fontSize: 11, color: cs.outline)),
        const SizedBox(width: 6),
        for (var n = 0; n <= 4; n++)
          Container(
            width: 13,
            height: 13,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(color: shade(n), borderRadius: BorderRadius.circular(3)),
          ),
        const SizedBox(width: 6),
        Text('Plus', style: TextStyle(fontSize: 11, color: cs.outline)),
      ]),
    ]);
  }
}

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'fx.dart';
import 'store.dart';
import 'theme.dart';

/// Minuteur de concentration (Pomodoro) lié à une tâche. 
class FocusTimer extends StatefulWidget {
  const FocusTimer({super.key});
  @override
  State<FocusTimer> createState() => _FocusTimerState();
}

class _FocusTimerState extends State<FocusTimer> with AutomaticKeepAliveClientMixin {
  int _minutes = 25;
  late int _left = _minutes * 60;
  bool _running = false;
  Timer? _t;
  DateTime? _end;
  String? _taskId;

  @override
  bool get wantKeepAlive => true;

  void _start() {
    _end = DateTime.now().add(Duration(seconds: _left));
    _running = true;
    _t?.cancel();
    _t = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final ms = _end!.difference(DateTime.now()).inMilliseconds;
      if (ms <= 0) {
        _done();
      } else {
        setState(() => _left = (ms / 1000).ceil());
      }
    });
    setState(() {});
  }

  void _pause() {
    _t?.cancel();
    setState(() => _running = false);
  }

  void _reset() {
    _t?.cancel();
    setState(() {
      _running = false;
      _left = _minutes * 60;
    });
  }

  void _done() {
    _t?.cancel();
    final linked = store.tasks.where((t) => t.id == _taskId && t.status != 2).toList();
    store.addFocus(_minutes);
    setState(() {
      _running = false;
      _left = _minutes * 60;
    });
    if (!mounted) return;
    celebrate(context, 'Session terminée : $_minutes min');
    if (linked.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Tâche « ${linked.first.title} » terminée ?'),
        action: SnackBarAction(label: 'Valider', onPressed: () => store.setStatus(linked.first, 2)),
      ));
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  String _mmss(int s) => '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final pending = store.tasks.where((t) => t.status != 2).toList();
        if (_taskId != null && !pending.any((t) => t.id == _taskId)) _taskId = null;
        final total = _minutes * 60;
        final progress = total == 0 ? 0.0 : 1 - _left / total;
        final h = store.focusMinutes ~/ 60, m = store.focusMinutes % 60;
        return ListView(padding: const EdgeInsets.all(16), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(children: [
                InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Je travaille sur…',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String?>(
                      isExpanded: true,
                      value: _taskId,
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('Aucune tâche liée')),
                        for (final t in pending) DropdownMenuItem<String?>(value: t.id, child: Text(t.title, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: _running ? null : (v) => setState(() => _taskId = v),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: 250,
                  height: 250,
                  child: Stack(alignment: Alignment.center, children: [
                    CustomPaint(
                      size: const Size(250, 250),
                      painter: _RingPainter(progress, cs.primary, cs.primaryContainer),
                    ),
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_mmss(_left), style: titleFont(46)),
                      Text(_running ? 'Concentration…' : 'Prêt·e ?', style: TextStyle(color: cs.outline)),
                    ]),
                  ]),
                ),
                const SizedBox(height: 18),
                Wrap(spacing: 8, children: [
                  for (final d in const [15, 25, 50])
                    ChoiceChip(
                      label: Text('$d min'),
                      selected: _minutes == d,
                      onSelected: _running
                          ? null
                          : (_) => setState(() {
                                _minutes = d;
                                _left = d * 60;
                              }),
                    ),
                ]),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FilledButton.icon(
                    icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                    label: Text(_running ? 'Pause' : (_left < total ? 'Reprendre' : 'Démarrer')),
                    onPressed: _running ? _pause : _start,
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(icon: const Icon(Icons.restart_alt), label: const Text('Réinitialiser'), onPressed: _reset),
                ]),
                const SizedBox(height: 24),
                Row(children: [
                  Expanded(child: _stat(context, Icons.center_focus_strong_outlined, '${store.focus.length}', 'sessions')),
                  const SizedBox(width: 10),
                  Expanded(child: _stat(context, Icons.timer_outlined, h > 0 ? '${h}h${m.toString().padLeft(2, '0')}' : '$m min', 'de focus')),
                ]),
              ]),
            ),
          ),
        ]);
      },
    );
  }

  Widget _stat(BuildContext context, IconData icon, String v, String l) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(icon, color: cs.primary),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(v, style: titleFont(18)),
            Text(l, style: TextStyle(color: cs.outline, fontSize: 12)),
          ]),
        ]),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color fg, bg;
  const _RingPainter(this.progress, this.fg, this.bg);
  @override
  void paint(Canvas c, Size s) {
    final rect = Rect.fromCircle(center: s.center(Offset.zero), radius: s.width / 2 - 10);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..color = bg;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round
      ..color = fg;
    c.drawArc(rect, 0, 2 * math.pi, false, base);
    if (progress > 0) c.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.progress != progress || old.fg != fg || old.bg != bg;
}

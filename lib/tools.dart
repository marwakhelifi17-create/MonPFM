import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'focus.dart';
import 'fx.dart';
import 'store.dart';
import 'theme.dart';

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Outils soutenance'),
            bottom: const TabBar(tabs: [Tab(text: 'Chrono oral'), Tab(text: 'Focus'), Tab(text: 'Bibliographie')]),
          ),
          body: const TabBarView(children: [Chrono(), FocusTimer(), Biblio()]),
        ),
      );
}

class Chrono extends StatefulWidget {
  const Chrono({super.key});
  @override
  State<Chrono> createState() => _ChronoState();
}

class _ChronoState extends State<Chrono> with AutomaticKeepAliveClientMixin {
  final sw = Stopwatch();
  Timer? _t;
  @override
  bool get wantKeepAlive => true;

  void _start() {
    sw.start();
    _t ??= Timer.periodic(const Duration(milliseconds: 250), (_) => setState(() {}));
    setState(() {});
  }

  void _finish() {
    if (sw.elapsed.inSeconds >= 5) {
      store.runs.add(sw.elapsed.inSeconds);
      store.markActivity();
      store.save();
    }
    sw..stop()..reset();
    setState(() {});
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final target = store.talkMin * 60;
        final el = sw.elapsed.inSeconds;
        final ratio = el / target;
        String phase;
        String tip;
        Color col;
        if (ratio < 0.15) {
          phase = 'Introduction'; tip = 'Contexte, problématique, plan'; col = kPrimaryLight;
        } else if (ratio < 0.85) {
          phase = 'Développement'; tip = 'Conception, démo, résultats'; col = kPrimary;
        } else if (ratio <= 1) {
          phase = 'Conclusion'; tip = 'Bilan et perspectives : conclus !'; col = const Color(0xFFF08C00);
        } else {
          phase = 'Dépassement !'; tip = 'Tu dépasses le temps imparti'; col = Colors.red;
        }
        return ListView(padding: const EdgeInsets.all(20), children: [
          Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
            for (final m in [10, 15, 20, 30])
              ChoiceChip(
                label: Text('$m min'),
                selected: store.talkMin == m,
                onSelected: sw.isRunning ? null : (_) { store.talkMin = m; store.save(); },
              ),
          ]),
          const SizedBox(height: 24),
          Center(child: Text(fmtMs(el), style: titleFont(58, color: col, w: FontWeight.w900))),
          Center(child: Text('objectif ${fmtMs(target)}')),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: ratio.clamp(0.0, 1.0), minHeight: 12, color: col),
          ),
          const SizedBox(height: 12),
          Center(child: Text(phase, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: col))),
          Center(child: Text(tip)),
          const SizedBox(height: 20),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            FilledButton.icon(
              icon: Icon(sw.isRunning ? Icons.pause : Icons.play_arrow),
              label: Text(sw.isRunning ? 'Pause' : 'Démarrer'),
              onPressed: () { sw.isRunning ? sw.stop() : _start(); setState(() {}); },
            ),
            const SizedBox(width: 12),
            OutlinedButton.icon(icon: const Icon(Icons.flag), label: const Text('Terminer'), onPressed: _finish),
          ]),
          const SizedBox(height: 24),
          const Text('Historique des répétitions', style: TextStyle(fontWeight: FontWeight.bold)),
          if (store.runs.isEmpty) const Padding(padding: EdgeInsets.only(top: 6), child: Text('Aucune répétition enregistrée.')),
          for (var i = store.runs.length - 1; i >= 0 && i >= store.runs.length - 6; i--)
            ListTile(
              dense: true,
              leading: const Icon(Icons.timer_outlined),
              title: Text('Essai ${i + 1} : ${fmtMs(store.runs[i])}'),
              trailing: Text(
                store.runs[i] > target ? '+${fmtMs(store.runs[i] - target)}' : '-${fmtMs(target - store.runs[i])}',
                style: TextStyle(color: store.runs[i] > target ? Colors.red : Colors.green),
              ),
            ),
        ]);
      },
    );
  }
}

class Biblio extends StatelessWidget {
  const Biblio({super.key});

  Future<void> _add(BuildContext c) async {
    final t = TextEditingController(), a = TextEditingController(), y = TextEditingController(), u = TextEditingController();
    await showDialog(
      context: c,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle référence'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: t, decoration: const InputDecoration(labelText: 'Titre *')),
            TextField(controller: a, decoration: const InputDecoration(labelText: 'Auteur(s)')),
            TextField(controller: y, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Année')),
            TextField(controller: u, decoration: const InputDecoration(labelText: 'Lien / DOI')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () {
              if (t.text.trim().isEmpty) return;
              store.refs.add(Ref(id: newId(), title: t.text.trim(), authors: a.text.trim(), year: y.text.trim(), url: u.text.trim()));
              store.save();
              Navigator.pop(ctx);
            },
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(padding: const EdgeInsets.all(12), children: [
          FilledButton.icon(icon: const Icon(Icons.add), label: const Text('Ajouter une référence'), onPressed: () => _add(context)),
          if (store.refs.length >= 2)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                icon: const Icon(Icons.copy_all, size: 18),
                label: const Text('Copier toute la bibliographie (APA)'),
                onPressed: () {
                  final sorted = [...store.refs]..sort((a, b) => (a.authors.isEmpty ? a.title : a.authors).toLowerCase().compareTo((b.authors.isEmpty ? b.title : b.authors).toLowerCase()));
                  Clipboard.setData(ClipboardData(text: sorted.map((r) => r.citation).join('\n\n')));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Bibliographie copiée (ordre alphabétique)')));
                },
              ),
            ),
          if (store.refs.isEmpty)
            const EmptyState(
              icon: Icons.menu_book_outlined,
              title: 'Aucune référence pour le moment',
              text: 'Ajoute tes sources : tu pourras copier la bibliographie complète en APA.',
            ),
          for (final r in store.refs)
            Card(
              child: ListTile(
                leading: const Icon(Icons.menu_book),
                title: Text(r.title),
                subtitle: Text([r.authors, r.year, r.url].where((e) => e.isNotEmpty).join(' • ')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    tooltip: 'Copier la citation',
                    icon: const Icon(Icons.copy, size: 20),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: r.citation));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Citation copiée')));
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: () { store.refs.remove(r); store.save(); },
                  ),
                ]),
              ),
            ),
        ]),
      );
}

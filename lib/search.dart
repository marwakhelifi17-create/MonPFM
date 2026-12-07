import 'package:flutter/material.dart';
import 'store.dart';

/// Demande d'ouverture de la recherche (écoutée par l'écran principal).
final searchRequests = ValueNotifier<int>(0);
void requestSearch() => searchRequests.value++;

class _Hit {
  final IconData icon;
  final String title, sub;
  final int tab;
  const _Hit(this.icon, this.title, this.sub, this.tab);
}

const _tabs = [
  (Icons.home_outlined, 'Accueil'),
  (Icons.view_kanban_outlined, 'Kanban'),
  (Icons.edit_note, 'Journal'),
  (Icons.forum_outlined, 'Encadrement'),
  (Icons.mic_none, 'Soutenance'),
  (Icons.insights_outlined, 'Bilan'),
];

/// Palette de recherche rapide. Retourne l'index de l'onglet à ouvrir.
Future<int?> showSearchPalette(BuildContext context) =>
    showDialog<int>(context: context, builder: (_) => const _Palette());

class _Palette extends StatefulWidget {
  const _Palette();
  @override
  State<_Palette> createState() => _PaletteState();
}

class _PaletteState extends State<_Palette> {
  String q = '';

  List<_Hit> _hits() {
    final s = q.trim().toLowerCase();
    final out = <_Hit>[];
    for (var i = 0; i < _tabs.length; i++) {
      if (s.isEmpty || _tabs[i].$2.toLowerCase().contains(s)) {
        out.add(_Hit(_tabs[i].$1, 'Aller à ${_tabs[i].$2}', 'Navigation', i));
      }
    }
    if (s.isEmpty) return out;
    for (final t in store.tasks) {
      if (t.title.toLowerCase().contains(s)) {
        out.add(_Hit(Icons.check_circle_outline, t.title, '${stages[t.stage]} · ${statuses[t.status]}', 1));
      }
    }
    for (final se in store.sessions) {
      final hay = '${se.remarks} ${se.todos.map((e) => e.text).join(' ')}'.toLowerCase();
      if (hay.contains(s)) {
        out.add(_Hit(Icons.groups_outlined, 'Séance du ${fmtDate(se.date)}',
            se.remarks.isEmpty ? 'Journal' : se.remarks.replaceAll('\n', ' '), 2));
      }
    }
    for (final r in store.refs) {
      if ('${r.title} ${r.authors}'.toLowerCase().contains(s)) {
        out.add(_Hit(Icons.menu_book_outlined, r.title, r.authors.isEmpty ? 'Bibliographie' : r.authors, 4));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final hits = _hits();
    final cs = Theme.of(context).colorScheme;
    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 460),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() => q = v),
              onSubmitted: (_) {
                if (hits.isNotEmpty) Navigator.pop(context, hits.first.tab);
              },
              decoration: InputDecoration(
                hintText: 'Chercher une tâche, une séance, une référence…',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: cs.surfaceContainerHighest.withOpacity(0.5),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
              ),
            ),
          ),
          Flexible(
            child: hits.isEmpty
                ? const Padding(padding: EdgeInsets.all(28), child: Text('Aucun résultat'))
                : ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 10), children: [
                    for (final h in hits)
                      ListTile(
                        leading: Icon(h.icon, color: cs.primary),
                        title: Text(h.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(h.sub, maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () => Navigator.pop(context, h.tab),
                      ),
                  ]),
          ),
        ]),
      ),
    );
  }
}

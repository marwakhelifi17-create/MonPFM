import 'package:flutter/material.dart';
import 'fx.dart';
import 'search.dart';
import 'store.dart';
import 'theme.dart';

class KanbanPage extends StatefulWidget {
  const KanbanPage({super.key});
  @override
  State<KanbanPage> createState() => _KanbanPageState();
}

class _KanbanPageState extends State<KanbanPage> {
  int? _filter; // null = toutes les étapes

  Future<void> _edit(Task? t) async {
    final ctl = TextEditingController(text: t?.title ?? '');
    var stage = t?.stage ?? _filter ?? 0;
    var prio = t?.priority ?? 1;
    var who = t?.assignee ?? '';
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(t == null ? 'Nouvelle tâche' : 'Modifier la tâche'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: ctl, autofocus: true, decoration: const InputDecoration(labelText: 'Titre')),
              const SizedBox(height: 12),
              const Text('Étape'),
              Wrap(spacing: 6, children: [
                for (var i = 0; i < stages.length; i++)
                  ChoiceChip(label: Text(stages[i]), selected: stage == i, onSelected: (_) => setS(() => stage = i)),
              ]),
              const SizedBox(height: 8),
              const Text('Priorité'),
              Wrap(spacing: 6, children: [
                for (var i = 0; i < 3; i++)
                  ChoiceChip(label: Text(priorities[i]), selected: prio == i, onSelected: (_) => setS(() => prio = i)),
              ]),
              if (store.members.isNotEmpty) ...[
                const SizedBox(height: 8),
                const Text('Qui s’en occupe ?'),
                Wrap(spacing: 6, children: [
                  ChoiceChip(label: const Text('Personne'), selected: who.isEmpty, onSelected: (_) => setS(() => who = '')),
                  for (final m in store.members)
                    ChoiceChip(
                      avatar: avatar(m.emoji, m.name, radius: 10),
                      label: Text(m.name),
                      selected: who == m.name,
                      onSelected: (_) => setS(() => who = m.name),
                    ),
                ]),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () {
                if (ctl.text.trim().isEmpty) return;
                if (t == null) {
                  store.tasks.add(Task(id: newId(), title: ctl.text.trim(), stage: stage, priority: prio, assignee: who));
                } else {
                  t.title = ctl.text.trim();
                  t.stage = stage;
                  t.priority = prio;
                  t.assignee = who;
                }
                store.save();
                Navigator.pop(ctx);
              },
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );
  }

  void _move(Task t, int s) {
    final was = t.status;
    store.setStatus(t, s);
    if (s == 2 && was != 2 && mounted) celebrate(context, praise());
  }

  List<Task> _tasks(int status) => store.tasks.where((t) => t.status == status && (_filter == null || t.stage == _filter)).toList()
    ..sort((a, b) => b.priority.compareTo(a.priority));

  Widget _card(Task t) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(width: 6, color: prioColors[t.priority]),
          Expanded(
            child: Column(children: [
              ListTile(
                title: Text(t.title),
                subtitle: Text('${stages[t.stage]} • ${priorities[t.priority]}${t.assignee.isEmpty ? '' : '  •  ${t.assignee}'}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'e') {
                      _edit(t);
                    } else {
                      store.tasks.remove(t);
                      store.save();
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'e', child: Text('Modifier')),
                    PopupMenuItem(value: 'd', child: Text('Supprimer')),
                  ],
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                t.status > 0
                    ? TextButton.icon(
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: Text(statuses[t.status - 1]),
                        onPressed: () => _move(t, t.status - 1))
                    : const SizedBox(),
                t.status < 2
                    ? TextButton.icon(
                        icon: const Icon(Icons.arrow_forward, size: 18),
                        label: Text(statuses[t.status + 1]),
                        onPressed: () => _move(t, t.status + 1))
                    : Padding(
                        padding: const EdgeInsets.only(right: 12, bottom: 6),
                        child: Icon(Icons.check_circle, color: cs.primary, size: 20),
                      ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _draggable(Task t, bool desktop) {
    final card = _card(t);
    final feedback = Material(
      color: Colors.transparent,
      child: SizedBox(width: 300, child: Opacity(opacity: 0.92, child: card)),
    );
    final ghost = Opacity(opacity: 0.30, child: card);
    return desktop
        ? Draggable<Task>(data: t, feedback: feedback, childWhenDragging: ghost, child: card)
        : LongPressDraggable<Task>(data: t, feedback: feedback, childWhenDragging: ghost, child: card);
  }

  /// Colonne / onglet : zone de dépôt + liste des tâches.
  Widget _list(int status, bool desktop) {
    final l = _tasks(status);
    final cs = Theme.of(context).colorScheme;
    return DragTarget<Task>(
      onWillAcceptWithDetails: (d) => d.data.status != status,
      onAcceptWithDetails: (d) => _move(d.data, status),
      builder: (context, cand, _) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        decoration: BoxDecoration(
          color: cand.isNotEmpty ? cs.primary.withOpacity(0.07) : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cand.isNotEmpty ? cs.primary : Colors.transparent, width: 2),
        ),
        child: l.isEmpty
            ? EmptyState(
                icon: status == 2 ? Icons.emoji_events_outlined : Icons.inbox_outlined,
                title: status == 2 ? 'Rien de validé pour l’instant' : 'Aucune tâche ici',
                text: desktop ? 'Glisse une tâche dans cette colonne.' : 'Appuie sur + pour en ajouter une.',
              )
            : ListView(padding: const EdgeInsets.all(12), children: [for (final t in l) _draggable(t, desktop)]),
      ),
    );
  }

  Widget _filters() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(8),
        child: Row(children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(label: const Text('Toutes'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null)),
          ),
          for (var i = 0; i < stages.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(label: Text(stages[i]), selected: _filter == i, onSelected: (_) => setState(() => _filter = i)),
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          int count(int s) => _tasks(s).length;
          final cs = Theme.of(context).colorScheme;
          return LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 860;
            final fab = FloatingActionButton(onPressed: () => _edit(null), child: const Icon(Icons.add));
            final actions = [IconButton(tooltip: 'Recherche', icon: const Icon(Icons.search), onPressed: requestSearch)];
            if (wide) {
              return Scaffold(
                appBar: AppBar(title: const Text('Kanban des livrables'), actions: actions),
                floatingActionButton: fab,
                body: Column(children: [
                  _filters(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        for (var s = 0; s < 3; s++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Column(children: [
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: cs.primaryContainer.withOpacity(0.6),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(children: [
                                    Icon([Icons.radio_button_unchecked, Icons.timelapse, Icons.check_circle_outline][s], size: 18, color: cs.primary),
                                    const SizedBox(width: 8),
                                    Text(statuses[s], style: Theme.of(context).textTheme.titleMedium),
                                    const Spacer(),
                                    Text('${count(s)}', style: TextStyle(fontWeight: FontWeight.w800, color: cs.primary)),
                                  ]),
                                ),
                                const SizedBox(height: 6),
                                Expanded(child: _list(s, true)),
                              ]),
                            ),
                          ),
                      ]),
                    ),
                  ),
                ]),
              );
            }
            return DefaultTabController(
              length: 3,
              child: Scaffold(
                appBar: AppBar(
                  title: const Text('Kanban des livrables'),
                  actions: actions,
                  bottom: TabBar(tabs: [
                    for (var i = 0; i < 3; i++)
                      Tab(
                        // on peut déposer une tâche (appui long) directement sur un onglet
                        child: DragTarget<Task>(
                          onWillAcceptWithDetails: (d) => d.data.status != i,
                          onAcceptWithDetails: (d) => _move(d.data, i),
                          builder: (context, cand, _) => AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: cand.isNotEmpty ? cs.primary.withOpacity(0.18) : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text('${statuses[i]} (${count(i)})'),
                          ),
                        ),
                      ),
                  ]),
                ),
                floatingActionButton: fab,
                body: Column(children: [
                  _filters(),
                  Expanded(child: TabBarView(children: [for (var i = 0; i < 3; i++) _list(i, false)])),
                ]),
              ),
            );
          });
        },
      );
}

import 'package:flutter/material.dart';
import 'fx.dart';
import 'store.dart';


class JournalPage extends StatelessWidget {
  const JournalPage({super.key});

  Future<void> _toKanban(BuildContext c, String text) async {
    final s = await showDialog<int>(
      context: c,
      builder: (ctx) => SimpleDialog(title: const Text('Ajouter au Kanban dans…'), children: [
        for (var i = 0; i < stages.length; i++)
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, i), child: Text(stages[i])),
      ]),
    );
    if (s == null) return;
    store.tasks.add(Task(id: newId(), title: text, stage: s));
    store.save();
    if (c.mounted) {
      ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text('Ajoutée à « ${stages[s]} »')));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final l = [...store.sessions]..sort((a, b) => b.date.compareTo(a.date));
          return Scaffold(
            appBar: AppBar(title: const Text('Journal d’encadrement')),
            floatingActionButton: FloatingActionButton.extended(
              icon: const Icon(Icons.add),
              label: const Text('Séance'),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SessionEditor())),
            ),
            body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 90), children: [
                    if (l.isEmpty)
                      const EmptyState(
                        icon: Icons.edit_note,
                        title: 'Aucune séance enregistrée',
                        text: 'Consignez chaque réunion d’encadrement avec le bouton « Séance ».',
                      ),
                    for (final s in l)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              const Icon(Icons.groups, size: 20),
                              const SizedBox(width: 8),
                              Expanded(child: Text(fmtDate(s.date), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                              IconButton(
                                icon: const Icon(Icons.edit, size: 20),
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SessionEditor(session: s))),
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline, size: 20),
                                onPressed: () {
                                  store.sessions.remove(s);
                                  store.save();
                                },
                              ),
                            ]),
                            if (s.remarks.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(s.remarks)),
                            if (s.todos.isNotEmpty) const Text('À faire pour la prochaine séance :', style: TextStyle(fontWeight: FontWeight.w600)),
                            for (final t in s.todos)
                              Row(children: [
                                Checkbox(
                                  value: t.done,
                                  onChanged: (v) {
                                    t.done = v ?? false;
                                    store.save();
                                  },
                                ),
                                Expanded(child: Text(t.text, style: TextStyle(decoration: t.done ? TextDecoration.lineThrough : null))),
                                IconButton(
                                  tooltip: 'Envoyer vers le Kanban',
                                  icon: const Icon(Icons.view_kanban_outlined, size: 20),
                                  onPressed: () => _toKanban(context, t.text),
                                ),
                              ]),
                          ]),
                        ),
                      ),
                  ]),
          );
        },
      );
}

class SessionEditor extends StatefulWidget {
  final Session? session;
  const SessionEditor({super.key, this.session});
  @override
  State<SessionEditor> createState() => _SessionEditorState();
}

class _SessionEditorState extends State<SessionEditor> {
  late DateTime date = widget.session?.date ?? DateTime.now();
  late final remarks = TextEditingController(text: widget.session?.remarks ?? '');
  late final List<Todo> todos = widget.session?.todos.map((e) => Todo(e.text, e.done)).toList() ?? [];
  final newTodo = TextEditingController();
  DateTime? next = store.nextMeeting;

  void _addTodo() {
    if (newTodo.text.trim().isEmpty) return;
    setState(() => todos.add(Todo(newTodo.text.trim())));
    newTodo.clear();
  }

  void _save() {
    _addTodo();
    final s = widget.session;
    if (s == null) {
      store.sessions.add(Session(id: newId(), date: date, remarks: remarks.text.trim(), todos: todos));
    } else {
      s.date = date;
      s.remarks = remarks.text.trim();
      s.todos = todos;
    }
    store.nextMeeting = next;
    store.markActivity();
    store.save();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.session == null ? 'Nouvelle séance' : 'Modifier la séance'), actions: [
          TextButton(onPressed: _save, child: const Text('Enregistrer')),
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today),
            label: Text('Date de la séance : ${fmtDate(date)}'),
            onPressed: () async {
              final r = await showDatePicker(context: context, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100));
              if (r != null) setState(() => date = r);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: remarks,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Remarques reçues de l’encadrant', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          const Text('Tâches pour la séance suivante', style: TextStyle(fontWeight: FontWeight.bold)),
          for (var i = 0; i < todos.length; i++)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.check_box_outline_blank),
              title: Text(todos[i].text),
              trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => todos.removeAt(i))),
            ),
          Row(children: [
            Expanded(child: TextField(controller: newTodo, onSubmitted: (_) => _addTodo(), decoration: const InputDecoration(hintText: 'Ajouter une tâche…'))),
            IconButton(icon: const Icon(Icons.add_circle), onPressed: _addTodo),
          ]),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.event),
            label: Text(next == null ? 'Planifier la prochaine séance' : 'Prochaine séance : ${fmtDateTime(next!)}'),
            onPressed: () async {
              final r = await pickDateTime(context, next);
              if (r != null) setState(() => next = r);
            },
          ),
        ]),
      );
}

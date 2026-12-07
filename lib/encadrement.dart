import 'dart:async';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'calendar.dart';
import 'cloud.dart';
import 'fx.dart';
import 'pdf_export.dart';
import 'store.dart';
import 'theme.dart';

const _months = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
const _days = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
String _2(int n) => n.toString().padLeft(2, '0');
String longDate(DateTime d) => '${_days[d.weekday - 1]} ${d.day} ${_months[d.month - 1]} ${d.year}';
String hm(DateTime d) => '${_2(d.hour)}:${_2(d.minute)}';

// ======================= Espace étudiant : onglet « Encadrement » =======================

class EncadrementPage extends StatelessWidget {
  const EncadrementPage({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final code = store.groupCode;
          final p = store.profile;
          if (code == null) {
            return const Scaffold(body: EmptyState(icon: Icons.groups_outlined, title: 'Aucun groupe', text: 'Créez ou rejoignez un groupe pour accéder à l’encadrement.'));
          }
          return DefaultTabController(
            length: 3,
            child: Scaffold(
              appBar: AppBar(
                title: const Text('Encadrement'),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: FilledButton.icon(
                      icon: const Icon(Icons.videocam_outlined, size: 18),
                      label: const Text('Visioconférence'),
                      onPressed: () => startVisio(context, code),
                    ),
                  ),
                ],
                bottom: const TabBar(tabs: [
                  Tab(icon: Icon(Icons.forum_outlined), text: 'Messages'),
                  Tab(icon: Icon(Icons.event_note_outlined), text: 'Rendez-vous'),
                  Tab(icon: Icon(Icons.folder_open_outlined), text: 'Documents'),
                ]),
              ),
              body: Column(children: [
                if (p != null && p.supervisorName.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.5),
                    child: Row(children: [
                      avatar('', p.supervisorName, radius: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text.rich(TextSpan(children: [
                          const TextSpan(text: 'Encadrant : '),
                          TextSpan(text: p.supervisorName, style: const TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(text: '  ·  ${p.supervisorEmail}'),
                        ]), overflow: TextOverflow.ellipsis),
                      ),
                    ]),
                  ),
                Expanded(
                  child: TabBarView(children: [
                    ChatPanel(code: code),
                    AppointmentsPanel(codes: [code], groupNames: const {}),
                    DocumentsPanel(code: code),
                  ]),
                ),
              ]),
            ),
          );
        },
      );
}

/// Lance la visioconférence du groupe et prévient les autres participants dans la messagerie.
Future<void> startVisio(BuildContext context, String code) async {
  try {
    await cloud.send(code, '$visioPrefix${cloud.visioUrl(code)}');
  } catch (_) {}
  await cloud.openVisio(code);
}

// ======================= Messagerie =======================

class ChatPanel extends StatefulWidget {
  final String code;
  const ChatPanel({super.key, required this.code});
  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> with AutomaticKeepAliveClientMixin {
  final _ctl = TextEditingController();
  final _scroll = ScrollController();
  List<ChatMessage> _msgs = [];
  bool _loading = true, _sending = false;
  String? _err;
  Timer? _poll;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 4), (_) => _refresh());
  }

  @override
  void didUpdateWidget(covariant ChatPanel old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) {
      _msgs = [];
      _loading = true;
      _refresh();
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _ctl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final l = await cloud.messages(widget.code);
      if (!mounted) return;
      final grew = l.length != _msgs.length;
      setState(() {
        _msgs = l;
        _loading = false;
        _err = null;
      });
      if (grew) _toBottom();
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _err = 'Messagerie indisponible ($e)';
        });
      }
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  Future<void> _send() async {
    final t = _ctl.text.trim();
    if (t.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await cloud.send(widget.code, t);
      _ctl.clear();
      await _refresh();
    } catch (e) {
      if (mounted) toast(context, 'Envoi impossible : $e');
    }
    if (mounted) setState(() => _sending = false);
  }

  Widget _bubble(ChatMessage m, bool mine) {
    final cs = Theme.of(context).colorScheme;
    final teacher = m.senderRole == 'teacher';
    final bg = mine ? cs.primary : cs.surfaceContainerLow;
    final fg = mine ? cs.onPrimary : cs.onSurface;
    Widget content;
    if (m.isVisio) {
      content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.videocam_outlined, color: fg, size: 18),
          const SizedBox(width: 6),
          Text('Visioconférence lancée', style: TextStyle(color: fg, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(foregroundColor: fg, side: BorderSide(color: fg.withOpacity(0.5)), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8)),
          onPressed: () => cloud.openVisio(widget.code),
          child: const Text('Rejoindre'),
        ),
      ]);
    } else {
      content = SelectableText(m.body, style: TextStyle(color: fg, height: 1.35));
    }
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
            if (!mine)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 3),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(m.senderName, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurface)),
                  if (teacher) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: kGold.withOpacity(0.18), borderRadius: BorderRadius.circular(4)),
                      child: const Text('Encadrant', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF7A5A14))),
                    ),
                  ],
                ]),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(12),
                  topRight: const Radius.circular(12),
                  bottomLeft: Radius.circular(mine ? 12 : 2),
                  bottomRight: Radius.circular(mine ? 2 : 12),
                ),
                border: mine ? null : Border.all(color: cs.outlineVariant),
              ),
              child: content,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
              child: Text('${fmtDate(m.at)} · ${hm(m.at)}', style: TextStyle(fontSize: 10.5, color: cs.outline)),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final me = cloud.uid;
    return Column(children: [
      Expanded(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _err != null
                ? EmptyState(icon: Icons.cloud_off_outlined, title: 'Messagerie indisponible', text: _err!)
                : _msgs.isEmpty
                    ? const EmptyState(icon: Icons.forum_outlined, title: 'Aucun message', text: 'Les échanges entre le groupe et l’encadrant apparaîtront ici.')
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(16),
                        itemCount: _msgs.length,
                        itemBuilder: (context, i) => _bubble(_msgs[i], _msgs[i].senderId == me),
                      ),
      ),
      const Divider(height: 1),
      Container(
        color: cs.surfaceContainerLow,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        child: SafeArea(
          top: false,
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _ctl,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: fieldDeco(context, 'Écrire un message…'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Envoyer',
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send_rounded),
            ),
          ]),
        ),
      ),
    ]);
  }
}

// ======================= Rendez-vous et calendrier =======================

class AppointmentsPanel extends StatefulWidget {
  final List<String> codes;
  /// code -> nom affiché (vue enseignant). Vide côté étudiant.
  final Map<String, String> groupNames;
  const AppointmentsPanel({super.key, required this.codes, required this.groupNames});
  @override
  State<AppointmentsPanel> createState() => _AppointmentsPanelState();
}

class _AppointmentsPanelState extends State<AppointmentsPanel> with AutomaticKeepAliveClientMixin {
  List<Appointment> _items = [];
  bool _loading = true;
  String? _err;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _day;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant AppointmentsPanel old) {
    super.didUpdateWidget(old);
    if (old.codes.join() != widget.codes.join()) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final l = await cloud.appointments(widget.codes);
      if (mounted) {
        setState(() {
          _items = l;
          _loading = false;
          _err = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _err = '$e';
        });
      }
    }
  }

  Future<void> _add() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AppointmentDialog(codes: widget.codes, groupNames: widget.groupNames, initialDay: _day),
    );
    if (ok == true) {
      await _refresh();
      store.pull();
    }
  }

  Future<void> _delete(Appointment a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler ce rendez-vous ?'),
        content: Text('${a.title}\n${longDate(a.startsAt)} à ${hm(a.startsAt)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Non')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Annuler le rendez-vous')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await cloud.deleteAppointment(a.id);
      await _refresh();
      store.pull();
    } catch (e) {
      if (mounted) toast(context, 'Suppression impossible : $e');
    }
  }

  bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _calendar() {
    final cs = Theme.of(context).colorScheme;
    final first = DateTime(_month.year, _month.month, 1);
    final offset = first.weekday - 1;
    final daysIn = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = offset + daysIn;
    final rows = (cells / 7).ceil();
    final today = DateTime.now();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1))),
            Expanded(
              child: Text('${_months[_month.month - 1][0].toUpperCase()}${_months[_month.month - 1].substring(1)} ${_month.year}',
                  textAlign: TextAlign.center, style: titleFont(17)),
            ),
            IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1))),
          ]),
          Row(children: [
            for (final d in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
              Expanded(child: Center(child: Text(d, style: TextStyle(fontSize: 12, color: cs.outline, fontWeight: FontWeight.w600)))),
          ]),
          const SizedBox(height: 4),
          for (var r = 0; r < rows; r++)
            Row(children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: Builder(builder: (context) {
                    final n = r * 7 + c - offset + 1;
                    if (n < 1 || n > daysIn) return const SizedBox(height: 40);
                    final day = DateTime(_month.year, _month.month, n);
                    final count = _items.where((a) => _same(a.startsAt, day)).length;
                    final sel = _day != null && _same(_day!, day);
                    final isToday = _same(today, day);
                    return InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _day = sel ? null : day),
                      child: Container(
                        height: 40,
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: sel ? cs.primary : (isToday ? cs.primaryContainer : null),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Text('$n', style: TextStyle(fontWeight: isToday || sel ? FontWeight.w700 : FontWeight.w500, color: sel ? cs.onPrimary : null)),
                          if (count > 0)
                            Container(
                              margin: const EdgeInsets.only(top: 2),
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: sel ? cs.onPrimary : kGold),
                            ),
                        ]),
                      ),
                    );
                  }),
                ),
            ]),
        ]),
      ),
    );
  }

  Widget _tile(Appointment a) {
    final cs = Theme.of(context).colorScheme;
    final past = a.startsAt.isBefore(DateTime.now());
    final group = widget.groupNames[a.code];
    return Card(
      child: ListTile(
        leading: Container(
          width: 50,
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(color: past ? cs.surfaceContainerHighest : cs.primaryContainer, borderRadius: BorderRadius.circular(8)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${a.startsAt.day}', style: titleFont(18, color: past ? cs.outline : cs.primary)),
            Text(_months[a.startsAt.month - 1].substring(0, 3), style: TextStyle(fontSize: 11, color: cs.outline)),
          ]),
        ),
        title: Text(a.title, style: TextStyle(fontWeight: FontWeight.w600, color: past ? cs.outline : null)),
        subtitle: Text([
          '${hm(a.startsAt)} · ${a.durationMin} min',
          if (a.visio) 'Visioconférence' else if (a.place.isNotEmpty) a.place,
          if (group != null) group,
        ].join('  ·  ')),
        trailing: Wrap(children: [
          if (a.visio && !past)
            IconButton(tooltip: 'Rejoindre la visio', icon: const Icon(Icons.videocam_outlined), onPressed: () => cloud.openVisio(a.code)),
          if (!past)
            IconButton(
              tooltip: 'Ajouter à mon agenda',
              icon: const Icon(Icons.edit_calendar_outlined),
              onPressed: () => addToCalendar(a.title, a.startsAt, minutes: a.durationMin),
            ),
          IconButton(tooltip: 'Annuler', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(a)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final now = DateTime.now();
    final shown = _day == null
        ? _items.where((a) => a.startsAt.isAfter(now.subtract(const Duration(hours: 2)))).toList()
        : _items.where((a) => _same(a.startsAt, _day!)).toList();
    final list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sectionTitle(context, _day == null ? 'Rendez-vous à venir' : longDate(_day!),
          trailing: _day == null ? null : TextButton(onPressed: () => setState(() => _day = null), child: const Text('Tout afficher'))),
      if (_loading)
        const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
      else if (_err != null)
        EmptyState(icon: Icons.cloud_off_outlined, title: 'Rendez-vous indisponibles', text: _err!)
      else if (shown.isEmpty)
        const EmptyState(icon: Icons.event_available_outlined, title: 'Aucun rendez-vous', text: 'Planifiez une séance de suivi avec le bouton « Planifier ».')
      else
        for (final a in shown) _tile(a),
    ]);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'rdv',
        onPressed: widget.codes.isEmpty ? null : _add,
        icon: const Icon(Icons.add),
        label: const Text('Planifier'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: LayoutBuilder(builder: (context, box) {
          if (box.maxWidth >= 900) {
            return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 380, child: _calendar()),
                const SizedBox(width: 18),
                Expanded(child: list),
              ]),
            ]);
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [_calendar(), const SizedBox(height: 12), list]);
        }),
      ),
    );
  }
}

class AppointmentDialog extends StatefulWidget {
  final List<String> codes;
  final Map<String, String> groupNames;
  final DateTime? initialDay;
  const AppointmentDialog({super.key, required this.codes, required this.groupNames, this.initialDay});
  @override
  State<AppointmentDialog> createState() => _AppointmentDialogState();
}

class _AppointmentDialogState extends State<AppointmentDialog> {
  final title = TextEditingController(text: 'Séance de suivi');
  final place = TextEditingController();
  late String code = widget.codes.first;
  DateTime? at;
  int minutes = 60;
  bool visio = false, busy = false;
  String? err;

  @override
  void initState() {
    super.initState();
    final d = widget.initialDay;
    if (d != null) at = DateTime(d.year, d.month, d.day, 10);
  }

  Future<void> _save() async {
    if (at == null) return setState(() => err = 'Choisissez la date et l’heure.');
    if (title.text.trim().isEmpty) return setState(() => err = 'Indiquez l’objet du rendez-vous.');
    setState(() => busy = true);
    try {
      await cloud.addAppointment(code, title.text.trim(), at!, minutes, place.text.trim(), visio);
      final who = store.profile?.fullName ?? '';
      await cloud.send(code, 'Rendez-vous planifié${who.isEmpty ? '' : ' par $who'} : ${title.text.trim()}, ${longDate(at!)} à ${hm(at!)}'
          '${visio ? ' (visioconférence)' : place.text.trim().isEmpty ? '' : ', ${place.text.trim()}'}.');
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() {
        busy = false;
        err = 'Enregistrement impossible : $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Planifier un rendez-vous'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (widget.codes.length > 1) ...[
                DropdownButtonFormField<String>(
                  value: code,
                  isExpanded: true,
                  decoration: fieldDeco(context, 'Groupe'),
                  items: [for (final c in widget.codes) DropdownMenuItem(value: c, child: Text(widget.groupNames[c] ?? c, overflow: TextOverflow.ellipsis))],
                  onChanged: (v) => setState(() => code = v ?? code),
                ),
                const SizedBox(height: 12),
              ],
              TextField(controller: title, decoration: fieldDeco(context, 'Objet')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(at == null ? 'Date et heure' : '${longDate(at!)} à ${hm(at!)}'),
                onPressed: () async {
                  final r = await pickDateTime(context, at);
                  if (r != null) setState(() => at = r);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: minutes,
                decoration: fieldDeco(context, 'Durée'),
                items: [for (final m in const [30, 45, 60, 90, 120]) DropdownMenuItem(value: m, child: Text('$m min'))],
                onChanged: (v) => setState(() => minutes = v ?? minutes),
              ),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: visio,
                onChanged: (v) => setState(() => visio = v),
                title: const Text('En visioconférence'),
              ),
              if (!visio) TextField(controller: place, decoration: fieldDeco(context, 'Lieu (salle, bureau…)')),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err!, style: TextStyle(color: Colors.red.shade700))),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
          FilledButton(onPressed: busy ? null : _save, child: const Text('Planifier')),
        ],
      );
}

// ======================= Documents =======================

/// Contexte d'une fiche d'appréciation (vue enseignant).
class AppreciationContext {
  final SupervisedGroup group;
  const AppreciationContext(this.group);
}

class DocumentsPanel extends StatefulWidget {
  final String code;
  final AppreciationContext? teacher; // non nul côté enseignant
  const DocumentsPanel({super.key, required this.code, this.teacher});
  @override
  State<DocumentsPanel> createState() => _DocumentsPanelState();
}

class _DocumentsPanelState extends State<DocumentsPanel> with AutomaticKeepAliveClientMixin {
  List<SharedDoc> _docs = [];
  bool _loading = true, _busy = false;
  String? _err, _filter;

  bool get _isTeacher => widget.teacher != null;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant DocumentsPanel old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) _refresh();
  }

  Future<void> _refresh() async {
    try {
      final l = await cloud.documents([widget.code]);
      if (mounted) {
        setState(() {
          _docs = l;
          _loading = false;
          _err = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _err = '$e';
        });
      }
    }
  }

  Future<void> _upload(String kind, String title, String fileName, Uint8List bytes, {String note = ''}) async {
    setState(() => _busy = true);
    try {
      await cloud.uploadDoc(widget.code, kind, title, fileName, bytes, note: note);
      await cloud.send(widget.code, 'Nouveau document déposé : ${docKinds[kind]} - $title');
      await _refresh();
      if (mounted) celebrate(context, 'Document envoyé');
    } catch (e) {
      if (mounted) toast(context, 'Envoi impossible : $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _sendProgress() async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Envoyer le rapport d’avancement'),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Un PDF est généré à partir du projet (avancement par étape, tâches, journal d’encadrement, bibliographie) '
                'et transmis à votre encadrant.'),
            const SizedBox(height: 12),
            TextField(controller: note, maxLines: 3, decoration: fieldDeco(ctx, 'Message pour l’encadrant (facultatif)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Générer et envoyer')),
        ],
      ),
    );
    if (ok != true) return;
    final bytes = await progressPdfBytes();
    await _upload('avancement', 'Rapport d’avancement du ${fmtDate(DateTime.now())}', 'Rapport_avancement_${dayKey(DateTime.now())}.pdf', bytes,
        note: note.text.trim());
  }

  Future<void> _pickAndUpload() async {
    final kinds = _isTeacher ? ['appreciation', 'autre'] : ['avancement', 'final', 'autre'];
    var kind = kinds.first;
    final title = TextEditingController();
    final note = TextEditingController();
    PlatformFile? file;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Déposer un fichier'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final k in kinds) ChoiceChip(label: Text(docKinds[k]!), selected: kind == k, onSelected: (_) => setS(() => kind = k)),
                ]),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  icon: const Icon(Icons.attach_file),
                  label: Text(file == null ? 'Choisir un fichier (PDF, ZIP…)' : file!.name, overflow: TextOverflow.ellipsis),
                  onPressed: () async {
                    final r = await FilePicker.platform.pickFiles(withData: true);
                    if (r != null && r.files.isNotEmpty) {
                      setS(() {
                        file = r.files.first;
                        if (title.text.isEmpty) title.text = file!.name.replaceAll(RegExp(r'\.[^.]+$'), '');
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(controller: title, decoration: fieldDeco(ctx, 'Intitulé')),
                const SizedBox(height: 12),
                TextField(controller: note, maxLines: 2, decoration: fieldDeco(ctx, 'Commentaire (facultatif)')),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: file?.bytes == null ? null : () => Navigator.pop(ctx, true), child: const Text('Envoyer')),
          ],
        ),
      ),
    );
    final f = file;
    if (ok != true || f == null || f.bytes == null) return;
    await _upload(kind, title.text.trim().isEmpty ? f.name : title.text.trim(), f.name, f.bytes!, note: note.text.trim());
  }

  Future<void> _appreciation() async {
    final g = widget.teacher!.group;
    final r = await Navigator.push<(Uint8List, String)?>(context, MaterialPageRoute(builder: (_) => AppreciationForm(group: g)));
    if (r == null) return;
    await _upload('appreciation', r.$2, 'Fiche_appreciation_${dayKey(DateTime.now())}.pdf', r.$1);
  }

  Future<void> _delete(SharedDoc d) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce document ?'),
        content: Text('« ${d.title} » sera définitivement supprimé pour tous les participants.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await cloud.deleteDoc(d);
      await _refresh();
    } catch (e) {
      if (mounted) toast(context, 'Suppression impossible : $e');
    }
  }

  IconData _icon(String kind) => switch (kind) {
        'avancement' => Icons.trending_up,
        'appreciation' => Icons.rate_review_outlined,
        'final' => Icons.workspace_premium_outlined,
        _ => Icons.insert_drive_file_outlined,
      };

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final cs = Theme.of(context).colorScheme;
    final shown = _filter == null ? _docs : _docs.where((d) => d.kind == _filter).toList();
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        Wrap(spacing: 10, runSpacing: 10, children: [
          if (_isTeacher)
            FilledButton.icon(
              icon: const Icon(Icons.rate_review_outlined),
              label: const Text('Rédiger une fiche d’appréciation'),
              onPressed: _busy ? null : _appreciation,
            )
          else
            FilledButton.icon(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Envoyer mon rapport d’avancement'),
              onPressed: _busy ? null : _sendProgress,
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.upload_file_outlined),
            label: Text(_isTeacher ? 'Déposer un fichier' : 'Déposer un fichier (livrable final…)'),
            onPressed: _busy ? null : _pickAndUpload,
          ),
          if (_busy) const Padding(padding: EdgeInsets.all(10), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
        ]),
        const SizedBox(height: 16),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(label: const Text('Tous'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null)),
          for (final k in docKinds.keys)
            ChoiceChip(
              label: Text('${docKinds[k]} (${_docs.where((d) => d.kind == k).length})'),
              selected: _filter == k,
              onSelected: (_) => setState(() => _filter = k),
            ),
        ]),
        const SizedBox(height: 12),
        if (_loading)
          const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
        else if (_err != null)
          EmptyState(icon: Icons.cloud_off_outlined, title: 'Documents indisponibles', text: _err!)
        else if (shown.isEmpty)
          const EmptyState(icon: Icons.folder_open_outlined, title: 'Aucun document', text: 'Rapports d’avancement, fiches d’appréciation et livrables finaux apparaîtront ici.')
        else
          for (final d in shown)
            Card(
              child: ListTile(
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: d.kind == 'appreciation' ? kGold.withOpacity(0.15) : cs.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(_icon(d.kind), color: d.kind == 'appreciation' ? const Color(0xFF8A6418) : cs.primary),
                ),
                title: Text(d.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text([
                  docKinds[d.kind] ?? d.kind,
                  '${d.uploaderName}${d.uploaderRole == 'teacher' ? ' (encadrant)' : ''}',
                  fmtDateTime(d.at),
                  if (d.note.isNotEmpty) '« ${d.note} »',
                ].join('  ·  ')),
                onTap: () => cloud.openDoc(d),
                trailing: Wrap(children: [
                  IconButton(tooltip: 'Ouvrir', icon: const Icon(Icons.open_in_new), onPressed: () => cloud.openDoc(d)),
                  if (d.uploadedBy == cloud.uid)
                    IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline), onPressed: () => _delete(d)),
                ]),
              ),
            ),
      ]),
    );
  }
}

// ======================= Fiche d'appréciation (enseignant) =======================

class AppreciationForm extends StatefulWidget {
  final SupervisedGroup group;
  const AppreciationForm({super.key, required this.group});
  @override
  State<AppreciationForm> createState() => _AppreciationFormState();
}

class _AppreciationFormState extends State<AppreciationForm> {
  static const _criteria = [
    'Assiduité et respect des échéances',
    'Autonomie et prise d’initiative',
    'Qualité du travail technique',
    'Qualité de la rédaction',
    'Communication avec l’encadrant',
  ];
  final _scores = List<int>.filled(_criteria.length, 3);
  final period = TextEditingController(text: 'Point d’étape du ${fmtDate(DateTime.now())}');
  final strengths = TextEditingController();
  final improvements = TextEditingController();
  final comment = TextEditingController();
  final grade = TextEditingController();
  bool busy = false;

  Future<void> _submit() async {
    setState(() => busy = true);
    final g = widget.group;
    final bytes = await appreciationPdfBytes(
      projectTitle: g.title,
      students: g.studentNames,
      school: g.school,
      filiere: g.filiere,
      year: g.year,
      supervisor: store.profile?.fullName ?? '',
      progress: g.progress,
      period: period.text.trim(),
      criteria: [for (var i = 0; i < _criteria.length; i++) (_criteria[i], _scores[i])],
      strengths: strengths.text,
      improvements: improvements.text,
      comment: comment.text,
      grade: grade.text,
    );
    if (mounted) Navigator.pop(context, (bytes, 'Fiche d’appréciation - ${period.text.trim()}'));
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(title: const Text('Fiche d’appréciation')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(20), children: [
            HeaderBand(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(g.title, style: titleFont(20, color: Colors.white)),
                const SizedBox(height: 6),
                Text(g.studentNames, style: const TextStyle(color: Colors.white)),
                Text([g.school, g.filiere, g.year].where((e) => e.isNotEmpty).join('  ·  '), style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 6),
                Text('Avancement mesuré : ${(g.progress * 100).round()} %', style: const TextStyle(color: kGoldLight, fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(height: 18),
            TextField(controller: period, decoration: fieldDeco(context, 'Période évaluée')),
            const SizedBox(height: 18),
            sectionTitle(context, 'Évaluation par critère (1 à 5)'),
            for (var i = 0; i < _criteria.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(_criteria[i])),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [for (var s = 1; s <= 5; s++) ButtonSegment(value: s, label: Text('$s'))],
                    selected: {_scores[i]},
                    onSelectionChanged: (v) => setState(() => _scores[i] = v.first),
                  ),
                ]),
              ),
            const SizedBox(height: 14),
            TextField(controller: strengths, maxLines: 3, decoration: fieldDeco(context, 'Points forts')),
            gap,
            TextField(controller: improvements, maxLines: 3, decoration: fieldDeco(context, 'Axes d’amélioration')),
            gap,
            TextField(controller: comment, maxLines: 4, decoration: fieldDeco(context, 'Appréciation générale')),
            gap,
            TextField(controller: grade, decoration: fieldDeco(context, 'Note proposée (facultatif)', hint: 'Ex. 16 / 20')),
            const SizedBox(height: 20),
            FilledButton.icon(
              icon: const Icon(Icons.send_outlined),
              onPressed: busy ? null : _submit,
              label: const Text('Générer le PDF et l’envoyer au groupe'),
            ),
          ]),
        ),
      ),
    );
  }
}

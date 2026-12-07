import 'dart:async';
import 'package:flutter/material.dart';
import 'auth.dart';
import 'cloud.dart';
import 'config.dart';
import 'encadrement.dart';
import 'fx.dart';
import 'store.dart';
import 'theme.dart';

/// Données de l'espace enseignant : groupes encadrés, rafraîchis périodiquement.
class TeacherData extends ChangeNotifier {
  List<SupervisedGroup> groups = [];
  List<Appointment> upcoming = [];
  bool loading = true;
  String? error;
  Timer? _t;

  void start() {
    refresh();
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
  }

  void stop() => _t?.cancel();

  Future<void> refresh() async {
    if (!cloudConfigured) {
      loading = false;
      notifyListeners();
      return;
    }
    try {
      groups = await cloud.supervisedGroups();
      final now = DateTime.now();
      upcoming = (await cloud.appointments([for (final g in groups) g.code])).where((a) => a.startsAt.isAfter(now)).toList();
      error = null;
    } catch (e) {
      error = '$e';
    }
    loading = false;
    notifyListeners();
  }

  Map<String, String> get names => {for (final g in groups) g.code: '${g.title} (${g.studentNames})'};
}

final teacherData = TeacherData();

class TeacherHome extends StatefulWidget {
  const TeacherHome({super.key});
  @override
  State<TeacherHome> createState() => _TeacherHomeState();
}

class _TeacherHomeState extends State<TeacherHome> {
  int _i = 0;

  static const _items = [
    (Icons.dashboard_outlined, Icons.dashboard, 'Groupes'),
    (Icons.calendar_month_outlined, Icons.calendar_month, 'Calendrier'),
    (Icons.forum_outlined, Icons.forum, 'Messages'),
    (Icons.folder_open_outlined, Icons.folder, 'Documents'),
  ];

  @override
  void initState() {
    super.initState();
    teacherData.start();
  }

  @override
  void dispose() {
    teacherData.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = IndexedStack(index: _i, children: const [
      _GroupsPage(),
      _CalendarPage(),
      _MasterDetail(mode: 'chat'),
      _MasterDetail(mode: 'docs'),
    ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 860) {
        return Scaffold(
          body: pages,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _i,
            onDestinationSelected: (v) => setState(() => _i = v),
            destinations: [for (final it in _items) NavigationDestination(icon: Icon(it.$1), selectedIcon: Icon(it.$2), label: it.$3)],
          ),
        );
      }
      final extended = box.maxWidth >= 1150;
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: _i,
            onDestinationSelected: (v) => setState(() => _i = v),
            extended: extended,
            labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(children: [
                const Logo(size: 44),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: kGold.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
                  child: const Text('ENSEIGNANT', style: TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.w700, color: Color(0xFF7A5A14))),
                ),
              ]),
            ),
            trailing: const Padding(padding: EdgeInsets.only(top: 12), child: ThemeToggle()),
            destinations: [for (final it in _items) NavigationRailDestination(icon: Icon(it.$1), selectedIcon: Icon(it.$2), label: Text(it.$3))],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1280), child: pages))),
        ]),
      );
    });
  }
}

List<Widget> _accountActions(BuildContext context) => [
      IconButton(tooltip: 'Actualiser', icon: const Icon(Icons.refresh), onPressed: teacherData.refresh),
      const ThemeToggle(),
      PopupMenuButton<String>(
        tooltip: 'Compte',
        icon: avatar('', store.profile?.fullName ?? '?', radius: 15),
        onSelected: (v) async {
          if (v == 'profile') {
            Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileSetupPage(role: 'teacher', existing: store.profile)));
          } else if (v == 'logout') {
            await store.signOut();
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(enabled: false, child: Text(store.profile?.email ?? '')),
          const PopupMenuItem(value: 'profile', child: Text('Mon profil')),
          const PopupMenuItem(value: 'logout', child: Text('Se déconnecter')),
        ],
      ),
      const SizedBox(width: 8),
    ];

// ======================= Tableau de bord : groupes encadrés =======================

class _GroupsPage extends StatelessWidget {
  const _GroupsPage();

  Widget _stat(BuildContext context, IconData i, String v, String l) => Container(
        width: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.10),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withOpacity(0.2)),
        ),
        child: Row(children: [
          Icon(i, color: kGoldLight, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v, style: titleFont(20, color: Colors.white)),
              Text(l, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: teacherData,
        builder: (context, _) {
          final d = teacherData;
          final p = store.profile;
          final students = d.groups.fold<int>(0, (a, g) => a + g.students.length);
          final avg = d.groups.isEmpty ? 0.0 : d.groups.fold<double>(0, (a, g) => a + g.progress) / d.groups.length;
          return Scaffold(
            appBar: AppBar(title: const Text('Groupes encadrés'), actions: _accountActions(context)),
            body: RefreshIndicator(
              onRefresh: d.refresh,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                HeaderBand(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Bonjour ${p?.fullName ?? ''}', style: titleFont(24, color: Colors.white)),
                    const SizedBox(height: 4),
                    Text([p?.school ?? '', p?.department ?? ''].where((e) => e.isNotEmpty).join('  ·  '),
                        style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 18),
                    Wrap(spacing: 10, runSpacing: 10, children: [
                      _stat(context, Icons.groups_outlined, '${d.groups.length}', 'groupes'),
                      _stat(context, Icons.person_outline, '$students', 'étudiants'),
                      _stat(context, Icons.trending_up, '${(avg * 100).round()} %', 'avancement moyen'),
                      _stat(context, Icons.event_outlined, '${d.upcoming.length}', 'rendez-vous à venir'),
                    ]),
                  ]),
                ),
                const SizedBox(height: 18),
                if (d.upcoming.isNotEmpty) ...[
                  sectionTitle(context, 'Prochain rendez-vous'),
                  Card(
                    child: ListTile(
                      leading: Icon(d.upcoming.first.visio ? Icons.videocam_outlined : Icons.event_outlined, color: Theme.of(context).colorScheme.primary),
                      title: Text(d.upcoming.first.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${longDate(d.upcoming.first.startsAt)} à ${hm(d.upcoming.first.startsAt)}  ·  ${d.names[d.upcoming.first.code] ?? ''}'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                sectionTitle(context, 'Projets'),
                if (d.loading)
                  const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
                else if (d.error != null)
                  EmptyState(icon: Icons.cloud_off_outlined, title: 'Chargement impossible', text: 'Vérifiez que le script supabase.sql (V3) a été exécuté.\n${d.error}')
                else if (d.groups.isEmpty)
                  EmptyState(
                    icon: Icons.groups_outlined,
                    title: 'Aucun groupe pour le moment',
                    text: 'Vos étudiants doivent indiquer « ${p?.email ?? ''} » comme email d’encadrant dans leur profil.',
                  )
                else
                  LayoutBuilder(builder: (context, box) {
                    final cols = box.maxWidth >= 1000 ? 3 : (box.maxWidth >= 640 ? 2 : 1);
                    final w = (box.maxWidth - (cols - 1) * 12) / cols;
                    return Wrap(spacing: 12, runSpacing: 12, children: [
                      for (final g in d.groups) SizedBox(width: w, child: _GroupCard(group: g)),
                    ]);
                  }),
              ]),
            ),
          );
        },
      );
}

/// Situation d'un groupe par rapport au planning (même règle que côté étudiant).
(String, Color) groupStatus(SupervisedGroup g) {
  final def = g.defense;
  final start = g.data['start'] == null ? null : DateTime.tryParse(g.data['start'] as String);
  if (def == null || start == null) return ('Soutenance non planifiée', const Color(0xFF6A6558));
  final total = def.difference(start).inMinutes;
  if (total <= 0) return ('Soutenance non planifiée', const Color(0xFF6A6558));
  final elapsed = (DateTime.now().difference(start).inMinutes / total).clamp(0.0, 1.0);
  final gap = g.progress - elapsed;
  if (gap >= 0) return ('Dans les temps', const Color(0xFF0B6B45));
  if (gap > -0.15) return ('Léger retard', const Color(0xFFB8892B));
  return ('Retard significatif', const Color(0xFFB8432F));
}

class _GroupCard extends StatelessWidget {
  final SupervisedGroup group;
  const _GroupCard({required this.group});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final g = group;
    final st = groupStatus(g);
    return HoverLift(
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GroupDetailPage(code: g.code))),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: st.$2.withOpacity(0.12), borderRadius: BorderRadius.circular(4)),
                  child: Text(st.$1, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: st.$2)),
                ),
                const Spacer(),
                Text(g.code, style: TextStyle(fontSize: 11.5, color: cs.outline)),
              ]),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: cs.primary.withOpacity(0.09), borderRadius: BorderRadius.circular(4)),
                child: Text(g.projectType, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: cs.primary)),
              )),
              const SizedBox(height: 8),
              Text(g.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleFont(17)),
              const SizedBox(height: 6),
              Row(children: [
                for (final s in g.students.take(3)) Padding(padding: const EdgeInsets.only(right: 4), child: avatar('', s.fullName, radius: 11)),
                const SizedBox(width: 4),
                Expanded(child: Text(g.studentNames, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
              ]),
              const SizedBox(height: 4),
              Text([g.filiere, g.year].where((e) => e.isNotEmpty).join('  ·  '), style: TextStyle(color: cs.outline, fontSize: 12.5)),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: g.progress, minHeight: 8),
                  ),
                ),
                const SizedBox(width: 10),
                Text('${(g.progress * 100).round()} %', style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 8),
              Text(g.defense == null ? 'Soutenance : date non fixée' : 'Soutenance : ${fmtDateTime(g.defense!)}',
                  style: TextStyle(color: cs.outline, fontSize: 12.5)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ======================= Détail d'un groupe =======================

class GroupDetailPage extends StatelessWidget {
  final String code;
  const GroupDetailPage({super.key, required this.code});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: teacherData,
        builder: (context, _) {
          final g = teacherData.groups.where((x) => x.code == code).firstOrNull;
          if (g == null) return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.search_off, title: 'Groupe introuvable'));
          return DefaultTabController(
            length: 4,
            child: Scaffold(
              appBar: AppBar(
                title: Text(g.title, overflow: TextOverflow.ellipsis),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: FilledButton.icon(
                      icon: const Icon(Icons.videocam_outlined, size: 18),
                      label: const Text('Visioconférence'),
                      onPressed: () => startVisio(context, g.code),
                    ),
                  ),
                ],
                bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
                  Tab(icon: Icon(Icons.insights_outlined), text: 'Avancement'),
                  Tab(icon: Icon(Icons.forum_outlined), text: 'Messages'),
                  Tab(icon: Icon(Icons.event_note_outlined), text: 'Rendez-vous'),
                  Tab(icon: Icon(Icons.folder_open_outlined), text: 'Documents'),
                ]),
              ),
              body: TabBarView(children: [
                _Overview(group: g),
                ChatPanel(code: g.code),
                AppointmentsPanel(codes: [g.code], groupNames: const {}),
                DocumentsPanel(code: g.code, teacher: AppreciationContext(g)),
              ]),
            ),
          );
        },
      );
}

class _Overview extends StatelessWidget {
  final SupervisedGroup group;
  const _Overview({required this.group});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final g = group;
    final tasks = g.tasks;
    final sessions = g.sessions..sort((a, b) => b.date.compareTo(a.date));
    final st = groupStatus(g);
    final students = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sectionTitle(context, 'Étudiants'),
      for (final s in g.students)
        Card(
          child: ListTile(
            leading: avatar('', s.fullName, radius: 18),
            title: Text(s.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text([s.school, s.filiere, s.studyYear, s.email].where((e) => e.isNotEmpty).join('  ·  ')),
          ),
        ),
    ]);
    final progress = Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            SizedBox(
              width: 92,
              height: 92,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(width: 92, height: 92, child: CircularProgressIndicator(value: g.progress, strokeWidth: 8)),
                Text('${(g.progress * 100).round()} %', style: titleFont(19)),
              ]),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${g.projectType} · ${st.$1}', style: TextStyle(fontWeight: FontWeight.w700, color: st.$2)),
                const SizedBox(height: 4),
                Text('${tasks.where((t) => t.status == 2).length} tâche(s) validée(s) sur ${tasks.length}'),
                Text('${sessions.length} séance(s) consignée(s) dans le journal', style: TextStyle(color: cs.outline)),
                Text(g.defense == null ? 'Soutenance non planifiée' : 'Soutenance : ${fmtDateTime(g.defense!)}', style: TextStyle(color: cs.outline)),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          for (var s = 0; s < stages.length; s++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(width: 110, child: Text(stages[s])),
                Expanded(
                  child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: g.stageProgress(s), minHeight: 8)),
                ),
                SizedBox(width: 48, child: Text('${(g.stageProgress(s) * 100).round()} %', textAlign: TextAlign.right)),
              ]),
            ),
        ]),
      ),
    );
    final taskList = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sectionTitle(context, 'Tâches'),
      for (var status = 1; status >= 0; status--)
        if (tasks.any((t) => t.status == status))
          Card(
            child: ExpansionTile(
              initiallyExpanded: status == 1,
              title: Text('${statuses[status]} (${tasks.where((t) => t.status == status).length})', style: const TextStyle(fontWeight: FontWeight.w600)),
              children: [
                for (final t in tasks.where((t) => t.status == status))
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.circle, size: 10, color: prioColors[t.priority]),
                    title: Text(t.title),
                    subtitle: Text('${stages[t.stage]}${t.assignee.isEmpty ? '' : '  ·  ${t.assignee}'}'),
                  ),
              ],
            ),
          ),
      Card(
        child: ExpansionTile(
          title: Text('Validées (${tasks.where((t) => t.status == 2).length})', style: const TextStyle(fontWeight: FontWeight.w600)),
          children: [
            for (final t in tasks.where((t) => t.status == 2))
              ListTile(
                dense: true,
                leading: const Icon(Icons.check, size: 18, color: Color(0xFF2E7D4F)),
                title: Text(t.title),
                subtitle: Text('${stages[t.stage]}${t.doneAt == null ? '' : '  ·  validée le ${fmtDate(t.doneAt!)}'}'),
              ),
          ],
        ),
      ),
    ]);
    final journal = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sectionTitle(context, 'Journal d’encadrement'),
      if (sessions.isEmpty)
        Text('Aucune séance consignée par le groupe.', style: TextStyle(color: cs.outline))
      else
        for (final s in sessions.take(6))
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Séance du ${fmtDate(s.date)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                if (s.remarks.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.remarks)),
                for (final td in s.todos)
                  Row(children: [
                    Icon(td.done ? Icons.check_box_outlined : Icons.check_box_outline_blank, size: 16, color: cs.outline),
                    const SizedBox(width: 6),
                    Expanded(child: Text(td.text, style: const TextStyle(fontSize: 13))),
                  ]),
              ]),
            ),
          ),
    ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 980) {
        return ListView(padding: const EdgeInsets.all(16), children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(children: [progress, const SizedBox(height: 12), students])),
            const SizedBox(width: 18),
            Expanded(child: Column(children: [taskList, const SizedBox(height: 12), journal])),
          ]),
        ]);
      }
      return ListView(padding: const EdgeInsets.all(16), children: [progress, const SizedBox(height: 12), students, const SizedBox(height: 12), taskList, const SizedBox(height: 12), journal]);
    });
  }
}

// ======================= Calendrier global =======================

class _CalendarPage extends StatelessWidget {
  const _CalendarPage();
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: teacherData,
        builder: (context, _) => Scaffold(
          appBar: AppBar(title: const Text('Calendrier des rendez-vous'), actions: _accountActions(context)),
          body: teacherData.groups.isEmpty && !teacherData.loading
              ? const EmptyState(icon: Icons.calendar_month_outlined, title: 'Aucun groupe encadré', text: 'Le calendrier regroupe les rendez-vous de tous vos groupes.')
              : AppointmentsPanel(codes: [for (final g in teacherData.groups) g.code], groupNames: teacherData.names),
        ),
      );
}

// ======================= Messages / Documents : liste des groupes + détail =======================

class _MasterDetail extends StatefulWidget {
  final String mode; // 'chat' ou 'docs'
  const _MasterDetail({required this.mode});
  @override
  State<_MasterDetail> createState() => _MasterDetailState();
}

class _MasterDetailState extends State<_MasterDetail> {
  String? _code;

  Widget _detail(SupervisedGroup g) =>
      widget.mode == 'chat' ? ChatPanel(key: ValueKey('c${g.code}'), code: g.code) : DocumentsPanel(key: ValueKey('d${g.code}'), code: g.code, teacher: AppreciationContext(g));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: teacherData,
        builder: (context, _) {
          final groups = teacherData.groups;
          final title = widget.mode == 'chat' ? 'Messages' : 'Documents';
          if (groups.isEmpty) {
            return Scaffold(
              appBar: AppBar(title: Text(title), actions: _accountActions(context)),
              body: const EmptyState(icon: Icons.groups_outlined, title: 'Aucun groupe encadré'),
            );
          }
          final sel = groups.where((g) => g.code == _code).firstOrNull;
          Widget list({required bool wide}) => ListView(children: [
                for (final g in groups)
                  ListTile(
                    selected: wide && g.code == sel?.code,
                    selectedTileColor: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.5),
                    leading: avatar('', g.students.isEmpty ? g.title : g.students.first.fullName, radius: 18),
                    title: Text(g.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(g.studentNames, maxLines: 1, overflow: TextOverflow.ellipsis),
                    trailing: wide
                        ? null
                        : const Icon(Icons.chevron_right),
                    onTap: () {
                      if (wide) {
                        setState(() => _code = g.code);
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => Scaffold(
                              appBar: AppBar(
                                title: Text(g.title, overflow: TextOverflow.ellipsis),
                                actions: [IconButton(tooltip: 'Visioconférence', icon: const Icon(Icons.videocam_outlined), onPressed: () => startVisio(context, g.code))],
                              ),
                              body: _detail(g),
                            ),
                          ),
                        );
                      }
                    },
                  ),
              ]);
          return Scaffold(
            appBar: AppBar(title: Text(title), actions: _accountActions(context)),
            body: LayoutBuilder(builder: (context, box) {
              if (box.maxWidth < 760) return list(wide: false);
              final g = sel ?? groups.first;
              return Row(children: [
                SizedBox(width: 300, child: list(wide: true)),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Column(children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(g.title, style: Theme.of(context).textTheme.titleMedium, overflow: TextOverflow.ellipsis),
                            Text(g.studentNames, style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
                          ]),
                        ),
                        if (widget.mode == 'chat')
                          FilledButton.icon(
                            icon: const Icon(Icons.videocam_outlined, size: 18),
                            label: const Text('Visioconférence'),
                            onPressed: () => startVisio(context, g.code),
                          ),
                      ]),
                    ),
                    const Divider(height: 1),
                    Expanded(child: _detail(g)),
                  ]),
                ),
              ]);
            }),
          );
        },
      );
}

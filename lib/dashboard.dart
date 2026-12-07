import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'auth.dart';
import 'calendar.dart';
import 'config.dart';
import 'fx.dart';
import 'search.dart';
import 'store.dart';
import 'theme.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  String _greeting() => DateTime.now().hour < 18 ? 'Salam, bonjour' : 'Salam, bonsoir';

  Widget _box(int v, String l) => Container(
        width: 72,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withOpacity(0.25)),
        ),
        child: Column(children: [
          Text(v.toString().padLeft(2, '0'), style: titleFont(24, color: Colors.white)),
          Text(l, style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ]),
      );

  Widget _countdown() {
    final d = store.defense;
    if (d == null) {
      return const Text('Date de soutenance à définir dans les paramètres du projet.',
          style: TextStyle(color: Colors.white));
    }
    final diff = d.difference(DateTime.now());
    if (diff.isNegative) {
      return Text('Soutenance passée.', style: titleFont(16, color: Colors.white));
    }
    return Wrap(spacing: 10, runSpacing: 10, children: [
      _box(diff.inDays, 'jours'),
      _box(diff.inHours % 24, 'heures'),
      _box(diff.inMinutes % 60, 'min'),
      _box(diff.inSeconds % 60, 'sec'),
    ]);
  }

  /// Bandeau institutionnel : identité du projet et compte à rebours de la soutenance.
  Widget _hero() {
    final p = store.profile;
    final info = p == null ? '' : [p.school, p.filiere, p.studyYear].where((e) => e.isNotEmpty).join('  ·  ');
    return HeaderBand(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          pill(store.myName.isEmpty ? _greeting() : '${_greeting()}, ${store.myName}',
              leading: store.myName.isEmpty ? null : avatar('', store.myName, radius: 10)),
          if (info.isNotEmpty) pill(info, icon: Icons.account_balance_outlined),
        ]),
        const SizedBox(height: 16),
        Text(store.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: titleFont(26, color: Colors.white, w: FontWeight.w700, height: 1.15)),
        if (store.supervisor.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Encadrant : ${store.supervisor}', style: const TextStyle(color: Colors.white70)),
          ),
        const SizedBox(height: 18),
        const Text('SOUTENANCE',
            style: TextStyle(color: kGoldLight, fontWeight: FontWeight.w700, letterSpacing: 1.5, fontSize: 12)),
        const SizedBox(height: 8),
        _countdown(),
      ]),
    );
  }

  Future<void> _settings() async {
    final title = TextEditingController(text: store.title);
    String projectType = store.projectType;
    final sup = TextEditingController(text: store.supervisor);
    DateTime? defense = store.defense;
    DateTime? next = store.nextMeeting;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Paramètres du projet'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Titre du projet')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: projectType,
                decoration: const InputDecoration(labelText: 'Type de projet'),
                items: const [
                  DropdownMenuItem(value: 'PFA', child: Text('PFA — Projet de fin d’année')),
                  DropdownMenuItem(value: 'PFE', child: Text('PFE — Projet de fin d’études')),
                ],
                onChanged: (value) { if (value != null) setS(() => projectType = value); },
              ),
              const SizedBox(height: 8),
              TextField(controller: sup, decoration: const InputDecoration(labelText: 'Encadrant (nom affiché)')),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.school),
                label: Text(defense == null ? 'Date de soutenance' : fmtDateTime(defense!)),
                onPressed: () async {
                  final r = await pickDateTime(ctx, defense);
                  if (r != null) setS(() => defense = r);
                },
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.event),
                label: Text(next == null ? 'Prochain rendez-vous' : fmtDateTime(next!)),
                onPressed: () async {
                  final r = await pickDateTime(ctx, next);
                  if (r != null) setS(() => next = r);
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () {
                store.title = title.text.trim().isEmpty ? 'Mon PFE' : title.text.trim();
                store.projectType = projectType;
                store.supervisor = sup.text.trim();
                store.defense = defense;
                store.nextMeeting = next;
                store.save();
                Navigator.pop(ctx);
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text('Le projet reste sauvegardé dans le groupe et sera retrouvé à la prochaine connexion.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Déconnexion')),
        ],
      ),
    );
    if (ok == true) await store.signOut();
  }

  Widget _team() {
    if (!cloudConfigured || store.groupCode == null) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text('Groupe de projet', style: Theme.of(context).textTheme.titleMedium),
            const Spacer(),
            ActionChip(
              avatar: const Icon(Icons.copy, size: 16),
              label: Text(store.groupCode!),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: store.groupCode!));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code du groupe copié')));
              },
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in store.members)
              Chip(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                avatar: avatar(m.emoji, m.name, radius: 11),
                label: Text('${m.name} · ${store.doneBy(m.name)} validée(s)'),
              ),
          ]),
          if (store.members.length < 2)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Transmettez ce code à votre binôme : il le saisira après sa connexion pour accéder au même projet.'),
            ),
          if (store.syncError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                const Icon(Icons.warning_amber_rounded, size: 18, color: Colors.red),
                const SizedBox(width: 6),
                Expanded(child: Text('${store.syncError}', style: const TextStyle(color: Colors.red))),
              ]),
            ),
        ]),
      ),
    );
  }

  Widget _alert(ColorScheme cs, IconData icon, String title, String sub, {VoidCallback? onCal}) => FadeSlideIn(
        index: 1,
        child: Card(
          color: cs.secondaryContainer,
          child: ListTile(
            leading: Icon(icon, color: cs.primary),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(sub),
            trailing: onCal == null
                ? null
                : IconButton(tooltip: 'Ajouter à mon agenda', icon: const Icon(Icons.edit_calendar_outlined), onPressed: onCal),
          ),
        ),
      );

  /// Rappels dans l'application : rendez-vous proche, soutenance proche.
  List<Widget> _alerts(ColorScheme cs) {
    final now = DateTime.now();
    final out = <Widget>[];
    final m = store.upcomingMeeting;
    if (m != null && !m.isBefore(now)) {
      final h = m.difference(now).inHours;
      if (h <= 48) {
        out.add(_alert(cs, Icons.event, h < 1 ? 'Rendez-vous dans moins d’une heure' : 'Rendez-vous dans $h h', fmtDateTime(m),
            onCal: () => addToCalendar('Rendez-vous encadrant - ${store.title}', m)));
      }
    }
    final d = store.defense;
    if (d != null && d.isAfter(now)) {
      final days = d.difference(now).inDays;
      if (days <= 14) {
        out.add(_alert(cs, Icons.school_outlined, days == 0 ? 'Soutenance aujourd’hui' : 'Soutenance dans $days jour${days > 1 ? 's' : ''}',
            'Finaliser le support et répéter la présentation orale.',
            onCal: () => addToCalendar('Soutenance - ${store.title}', d, minutes: 90)));
      }
    }
    return out;
  }

  Widget _fx(int i, Widget w) => FadeSlideIn(index: i, child: HoverLift(child: w));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final na = store.nextAction;
        final d = store.defense;
        String pace = '';
        if (d != null && d.isAfter(DateTime.now()) && store.remaining > 0) {
          final weeks = d.difference(DateTime.now()).inHours / 168;
          final perWeek = store.remaining / (weeks < 0.5 ? 0.5 : weeks);
          pace = 'Rythme requis : ${perWeek.toStringAsFixed(1)} tâche(s) / semaine (${store.remaining} restantes)';
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('MonPFM'),
            actions: [
              IconButton(tooltip: 'Recherche (Ctrl+K)', icon: const Icon(Icons.search), onPressed: requestSearch),
              const ThemeToggle(),
              IconButton(tooltip: 'Paramètres du projet', icon: const Icon(Icons.tune), onPressed: _settings),
              if (cloudConfigured && store.profile != null)
                PopupMenuButton<String>(
                  tooltip: 'Compte',
                  icon: avatar('', store.myName, radius: 15),
                  onSelected: (v) {
                    if (v == 'profile') {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileSetupPage(role: 'student', existing: store.profile)));
                    } else if (v == 'logout') {
                      _logout();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(enabled: false, child: Text(store.profile?.email ?? '')),
                    const PopupMenuItem(value: 'profile', child: Text('Mon profil')),
                    const PopupMenuItem(value: 'logout', child: Text('Se déconnecter')),
                  ],
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 860;
            final ring = _fx(
              1,
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    SizedBox(
                      width: 110,
                      height: 110,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: 0, end: store.progress),
                        duration: const Duration(milliseconds: 1100),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => Stack(alignment: Alignment.center, children: [
                          SizedBox(width: 110, height: 110, child: CircularProgressIndicator(value: v, strokeWidth: 10)),
                          Text('${(v * 100).round()}%', style: titleFont(22)),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Avancement global', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text('${store.validated} tâche(s) validée(s) sur ${store.tasks.length}', style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 8),
                        Row(children: [
                          Icon(store.weatherInfo.$1, size: 18, color: cs.primary),
                          const SizedBox(width: 6),
                          Expanded(child: Text(store.weather, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                        ]),
                        if (pace.isNotEmpty) Text(pace, style: Theme.of(context).textTheme.bodySmall),
                      ]),
                    ),
                  ]),
                ),
              ),
            );
            final meeting = _fx(
              2,
              Card(
                child: ListTile(
                  leading: Icon(Icons.event_available, color: cs.primary),
                  title: const Text('Prochain rendez-vous'),
                  subtitle: Text(store.upcomingMeeting == null
                      ? 'Non planifié (onglet Encadrement)'
                      : '${fmtDateTime(store.upcomingMeeting!)}  ·  dans ${store.upcomingMeeting!.difference(DateTime.now()).inDays} j'),
                  trailing: store.upcomingMeeting == null
                      ? null
                      : IconButton(
                          tooltip: 'Ajouter à mon agenda',
                          icon: const Icon(Icons.edit_calendar_outlined),
                          onPressed: () => addToCalendar('Rendez-vous encadrant - ${store.title}', store.upcomingMeeting!),
                        ),
                ),
              ),
            );
            final action = na == null
                ? const SizedBox.shrink()
                : _fx(
                    3,
                    Card(
                      color: cs.secondaryContainer,
                      child: ListTile(
                        leading: Icon(Icons.bolt, color: cs.primary),
                        title: const Text('Prochaine action conseillée'),
                        subtitle: Text('${na.title}  (${stages[na.stage]})'),
                      ),
                    ),
                  );
            final stagesBox = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FadeSlideIn(index: 6, child: sectionTitle(context, 'Progression par étape')),
              const SizedBox(height: 8),
              for (var s = 0; s < stages.length; s++)
                FadeSlideIn(
                  index: 7 + s,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(children: [
                      SizedBox(width: 110, child: Text(stages[s])),
                      Expanded(
                        child: TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0, end: store.stageProgress(s)),
                          duration: const Duration(milliseconds: 900),
                          curve: Curves.easeOutCubic,
                          builder: (context, v, _) => ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(value: v, minHeight: 10),
                          ),
                        ),
                      ),
                      SizedBox(width: 44, child: Text('${(store.stageProgress(s) * 100).round()}%', textAlign: TextAlign.right)),
                    ]),
                  ),
                ),
            ]);
            return ListView(padding: const EdgeInsets.all(16), children: [
              FadeSlideIn(index: 0, child: _hero()),
              const SizedBox(height: 14),
              ..._alerts(cs),
              _team(),
              if (wide)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Column(children: [ring, meeting, action])),
                  const SizedBox(width: 18),
                  Expanded(child: Card(child: Padding(padding: const EdgeInsets.all(16), child: stagesBox))),
                ])
              else ...[
                ring,
                meeting,
                action,
                const SizedBox(height: 8),
                Card(child: Padding(padding: const EdgeInsets.all(16), child: stagesBox)),
              ],
            ]);
          }),
        );
      },
    );
  }
}

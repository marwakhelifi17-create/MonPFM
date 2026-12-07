import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, SupabaseClient;
import 'cloud.dart';
import 'config.dart';

const stages = ['État de l’art', 'Conception', 'Code', 'Rapport', 'Présentation'];
const statuses = ['À faire', 'En cours', 'Validé'];
const priorities = ['Basse', 'Normale', 'Haute'];
const prioColors = [Color(0xFFB0BCCB), Color(0xFF2F63B8), Color(0xFFB8432F)];
const studyYears = ['Licence 3', 'Master 1', 'Master 2', '3e année cycle ingénieur', '5e année', 'Autre'];

String praise() => 'Tâche validée';
final darkMode = ValueNotifier<bool>(false);

String newId() => DateTime.now().microsecondsSinceEpoch.toString();
String _2(int n) => n.toString().padLeft(2, '0');
String dayKey(DateTime d) => '${d.year}-${_2(d.month)}-${_2(d.day)}';
String fmtDate(DateTime d) => '${_2(d.day)}/${_2(d.month)}/${d.year}';
String fmtDateTime(DateTime d) => '${fmtDate(d)} à ${_2(d.hour)}:${_2(d.minute)}';
String fmtMs(int sec) => '${_2(sec ~/ 60)}:${_2(sec % 60)}';

Future<DateTime?> pickDateTime(BuildContext c, DateTime? init) async {
  final now = DateTime.now();
  final d = await showDatePicker(
    context: c,
    initialDate: init ?? now,
    firstDate: DateTime(now.year - 1),
    lastDate: DateTime(now.year + 3),
  );
  if (d == null || !c.mounted) return null;
  final t = await showTimePicker(context: c, initialTime: TimeOfDay.fromDateTime(init ?? now));
  if (t == null) return DateTime(d.year, d.month, d.day, 9);
  return DateTime(d.year, d.month, d.day, t.hour, t.minute);
}

class Task {
  String id, title, assignee;
  int stage, status, priority;
  DateTime? doneAt; // date de validation (sert aux graphiques)
  Task({required this.id, required this.title, required this.stage, this.status = 0, this.priority = 1, this.assignee = '', this.doneAt});
  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'stage': stage, 'status': status, 'priority': priority, 'assignee': assignee,
        'doneAt': doneAt?.toIso8601String()
      };
  factory Task.fromJson(Map<String, dynamic> j) => Task(
      id: j['id'], title: j['title'], stage: j['stage'], status: j['status'], priority: j['priority'],
      assignee: j['assignee'] ?? '',
      doneAt: j['doneAt'] == null ? null : DateTime.tryParse(j['doneAt'] as String));
}

class Todo {
  String text;
  bool done;
  Todo(this.text, [this.done = false]);
  Map<String, dynamic> toJson() => {'text': text, 'done': done};
  factory Todo.fromJson(Map<String, dynamic> j) => Todo(j['text'], j['done']);
}

class Session {
  String id, remarks;
  DateTime date;
  List<Todo> todos;
  Session({required this.id, required this.date, this.remarks = '', List<Todo>? todos}) : todos = todos ?? [];
  Map<String, dynamic> toJson() => {
        'id': id, 'date': date.toIso8601String(), 'remarks': remarks,
        'todos': todos.map((e) => e.toJson()).toList()
      };
  factory Session.fromJson(Map<String, dynamic> j) => Session(
      id: j['id'], date: DateTime.parse(j['date']), remarks: j['remarks'],
      todos: (j['todos'] as List).map((e) => Todo.fromJson(e as Map<String, dynamic>)).toList());
}

class Ref {
  String id, title, authors, year, url;
  Ref({required this.id, required this.title, this.authors = '', this.year = '', this.url = ''});
  String get citation => '${authors.isEmpty ? 'Anonyme' : authors}'
      '${year.isEmpty ? '' : ' ($year)'}. $title.${url.isEmpty ? '' : ' $url'}';
  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'authors': authors, 'year': year, 'url': url};
  factory Ref.fromJson(Map<String, dynamic> j) =>
      Ref(id: j['id'], title: j['title'], authors: j['authors'], year: j['year'], url: j['url']);
}

class Member {
  final String userId, name, emoji;
  const Member(this.userId, this.name, this.emoji);
}

class Store extends ChangeNotifier {
  late SharedPreferences _p;

  // ---- Données du projet (partagées dans le groupe) ----
  String title = 'Mon PFE';
  String projectType = 'PFE'; // PFA ou PFE, partagé avec le groupe
  String supervisor = '';
  int talkMin = 15;
  DateTime startDate = DateTime.now();
  DateTime? defense, nextMeeting;
  List<Task> tasks = [];
  List<Session> sessions = [];
  List<Ref> refs = [];
  List<int> runs = [];
  List<int> focus = []; // minutes de chaque session de concentration
  Map<String, int> activity = {}; // jour -> nombre d'actions
  int rev = 0; // horodatage de la dernière modification (le plus récent gagne)

  // ---- Données propres à cet appareil / ce compte ----
  String? groupCode;
  String myName = '';
  String myEmoji = 'f';
  List<Member> members = [];
  String? syncError;
  Profile? profile; // profil du compte connecté (étudiant ou enseignant)
  List<Appointment> appointments = []; // rendez-vous du groupe (table appointments)

  /// Prochain rendez-vous : celui planifié dans l'espace d'encadrement, sinon la date saisie à la main.
  DateTime? get upcomingMeeting {
    final now = DateTime.now();
    final next = appointments.where((a) => a.startsAt.isAfter(now)).toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    if (next.isNotEmpty) return next.first.startsAt;
    final m = nextMeeting;
    return m != null && m.isAfter(now) ? m : null;
  }

  Timer? _poll, _push;
  SupabaseClient? get _sb => cloudConfigured ? Supabase.instance.client : null;

  // ================= Chargement / sauvegarde locale =================
  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    groupCode = _p.getString('group');
    myName = _p.getString('myName') ?? '';
    myEmoji = _p.getString('myEmoji') ?? 'f';
    darkMode.value = _p.getBool('dark') ?? false;
    final raw = _p.getString('data');
    if (raw == null) {
      _seed();
      _persist();
    } else {
      fromDoc(jsonDecode(raw) as Map<String, dynamic>);
    }
  }

  void setProfile(Profile? p) {
    profile = p;
    if (p != null) {
      myName = p.fullName;
      _p.setString('myName', p.fullName);
    }
    notifyListeners();
  }

  bool get onboarded => _p.getBool('onboarded') ?? false;
  Future<void> setOnboarded() => _p.setBool('onboarded', true);
  Future<void> setDark(bool v) async {
    darkMode.value = v;
    await _p.setBool('dark', v);
  }

  void _seed() {
    const seed = [
      [0, 'Recherche et lecture des articles clés'],
      [0, 'Rédiger la synthèse de l’état de l’art'],
      [1, 'Définir l’architecture globale'],
      [1, 'Diagrammes UML / maquettes'],
      [2, 'Développer le prototype'],
      [2, 'Tests et corrections'],
      [3, 'Rédiger le plan du rapport'],
      [3, 'Rédiger et relire le rapport final'],
      [4, 'Créer les diapositives'],
      [4, 'S’entraîner à l’oral'],
    ];
    tasks = [];
    for (final s in seed) {
      tasks.add(Task(id: newId() + tasks.length.toString(), title: s[1] as String, stage: s[0] as int));
    }
  }

  Map<String, dynamic> toDoc() => {
        'title': title,
        'projectType': projectType,
        'supervisor': supervisor,
        'talkMin': talkMin,
        'start': startDate.toIso8601String(),
        'defense': defense?.toIso8601String(),
        'next': nextMeeting?.toIso8601String(),
        'tasks': tasks.map((e) => e.toJson()).toList(),
        'sessions': sessions.map((e) => e.toJson()).toList(),
        'refs': refs.map((e) => e.toJson()).toList(),
        'runs': runs,
        'focus': focus,
        'activity': activity,
        'rev': rev,
      };

  void fromDoc(Map<String, dynamic> j) {
    title = j['title'] ?? 'Mon PFE';
    projectType = (j['projectType'] == 'PFA' || j['projectType'] == 'PFE') ? j['projectType'] as String : 'PFE';
    supervisor = j['supervisor'] ?? '';
    talkMin = j['talkMin'] ?? 15;
    startDate = j['start'] == null ? DateTime.now() : DateTime.parse(j['start']);
    defense = j['defense'] == null ? null : DateTime.parse(j['defense']);
    nextMeeting = j['next'] == null ? null : DateTime.parse(j['next']);
    tasks = ((j['tasks'] ?? []) as List).map((e) => Task.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    sessions =
        ((j['sessions'] ?? []) as List).map((e) => Session.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    refs = ((j['refs'] ?? []) as List).map((e) => Ref.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    runs = ((j['runs'] ?? []) as List).map((e) => (e as num).toInt()).toList();
    focus = ((j['focus'] ?? []) as List).map((e) => (e as num).toInt()).toList();
    activity = Map<String, dynamic>.from((j['activity'] ?? {}) as Map).map((k, v) => MapEntry(k, (v as num).toInt()));
    rev = (j['rev'] as num?)?.toInt() ?? 0;
  }

  void _persist() => _p.setString('data', jsonEncode(toDoc()));

  /// Appelée après chaque modification : sauvegarde locale + envoi au groupe.
  void save() {
    rev = DateTime.now().microsecondsSinceEpoch;
    _persist();
    notifyListeners();
    if (groupCode != null && _sb != null) {
      _push?.cancel();
      _push = Timer(const Duration(milliseconds: 700), pushNow);
    }
  }

  // ================= Synchronisation du groupe (Supabase) =================
  Future<void> pushNow() async {
    final sb = _sb, g = groupCode;
    if (sb == null || g == null) return;
    try {
      await sb.from('groups').upsert({'code': g, 'data': toDoc(), 'updated_at': DateTime.now().toUtc().toIso8601String()});
      if (syncError != null) {
        syncError = null;
        notifyListeners();
      }
    } catch (_) {
      syncError = 'Synchronisation impossible (connexion ?)';
      notifyListeners();
    }
  }

  Future<void> pull() async {
    final sb = _sb, g = groupCode;
    if (sb == null || g == null) return;
    try {
      var changed = false;
      final row = await sb.from('groups').select('data').eq('code', g).maybeSingle();
      if (row != null) {
        final d = Map<String, dynamic>.from(row['data'] as Map);
        final r = (d['rev'] as num?)?.toInt() ?? 0;
        if (r > rev) {
          fromDoc(d);
          _persist();
          changed = true;
        }
      }
      final ms = await sb.from('members').select('user_id,name,emoji').eq('code', g);
      final list = (ms as List).map((e) => Member(e['user_id'] as String, e['name'] as String, e['emoji'] as String)).toList();
      final sig = (List<Member> l) => l.map((m) => '${m.userId}${m.name}${m.emoji}').join('|');
      if (sig(list) != sig(members)) {
        members = list;
        changed = true;
      }
      final appts = await cloud.appointments([g]);
      final asig = (List<Appointment> l) => l.map((a) => '${a.id}${a.startsAt}${a.title}${a.place}').join('|');
      if (asig(appts) != asig(appointments)) {
        appointments = appts;
        changed = true;
      }
      if (syncError != null) {
        syncError = null;
        changed = true;
      }
      if (changed) notifyListeners();
    } catch (_) {}
  }

  void startSync() {
    _poll?.cancel();
    if (groupCode == null || _sb == null) return;
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => pull());
    pull();
  }

  Future<void> _setGroup(String code, String name, String emoji) async {
    groupCode = code;
    myName = name;
    myEmoji = emoji;
    await _p.setString('group', code);
    await _p.setString('myName', name);
    await _p.setString('myEmoji', emoji);
    notifyListeners();
    startSync();
  }

  String _genCode() {
    const a = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return 'PFA-${List.generate(5, (_) => a[r.nextInt(a.length)]).join()}';
  }

  /// Retourne un message d'erreur, ou null si tout va bien.
  Future<String?> createGroup(String name, String emoji) async {
    final sb = _sb;
    final uid = sb?.auth.currentUser?.id;
    if (sb == null || uid == null) return 'Non connecté';
    final code = _genCode();
    try {
      await sb.from('members').insert({'user_id': uid, 'code': code, 'name': name, 'emoji': emoji});
      final p = profile;
      if (p != null && p.supervisorName.isNotEmpty) supervisor = p.supervisorName;
      rev = DateTime.now().microsecondsSinceEpoch;
      await sb.from('groups').insert({'code': code, 'data': toDoc()});
      await _setGroup(code, name, emoji);
      return null;
    } catch (e) {
      return 'Création impossible : $e';
    }
  }

  Future<String?> joinGroup(String code, String name, String emoji) async {
    final sb = _sb;
    final uid = sb?.auth.currentUser?.id;
    if (sb == null || uid == null) return 'Non connecté';
    code = code.trim().toUpperCase();
    if (code.isEmpty) return 'Entre le code du groupe';
    try {
      await sb.from('members').upsert({'user_id': uid, 'code': code, 'name': name, 'emoji': emoji});
      final row = await sb.from('groups').select('data').eq('code', code).maybeSingle();
      if (row == null) {
        await sb.from('members').delete().eq('user_id', uid).eq('code', code);
        return 'Code de groupe introuvable';
      }
      fromDoc(Map<String, dynamic>.from(row['data'] as Map));
      _persist();
      await _setGroup(code, name, emoji);
      return null;
    } catch (e) {
      return 'Impossible de rejoindre : $e';
    }
  }

  /// Après une reconnexion : retrouve le groupe de l'utilisateur.
  Future<void> restoreGroup() async {
    final sb = _sb;
    final uid = sb?.auth.currentUser?.id;
    if (sb == null || uid == null) return;
    try {
      final rows = await sb.from('members').select('code,name,emoji').eq('user_id', uid).limit(1) as List;
      if (rows.isEmpty) return;
      final r = Map<String, dynamic>.from(rows.first as Map);
      final g = await sb.from('groups').select('data').eq('code', r['code']).maybeSingle();
      if (g != null) {
        fromDoc(Map<String, dynamic>.from(g['data'] as Map));
        _persist();
      }
      await _setGroup(r['code'] as String, r['name'] as String, r['emoji'] as String);
    } catch (_) {}
  }

  Future<void> signOut() async {
    _poll?.cancel();
    _push?.cancel();
    await pushNow();
    groupCode = null;
    members = [];
    profile = null;
    appointments = [];
    await _p.remove('group');
    title = 'Mon PFE';
    projectType = 'PFE';
    supervisor = '';
    talkMin = 15;
    defense = null;
    nextMeeting = null;
    sessions = [];
    refs = [];
    runs = [];
    focus = [];
    activity = {};
    startDate = DateTime.now();
    _seed();
    rev = 0;
    _persist();
    notifyListeners();
    try {
      await _sb?.auth.signOut();
    } catch (_) {}
  }

  // ================= Actions métier =================
  void markActivity([int n = 1]) {
    final k = dayKey(DateTime.now());
    activity[k] = (activity[k] ?? 0) + n;
  }

  /// Change le statut d'une tâche (0 à faire, 1 en cours, 2 validé) et mémorise la date.
  void setStatus(Task t, int s) {
    if (t.status == s) return;
    t.status = s;
    t.doneAt = s == 2 ? DateTime.now() : null;
    markActivity();
    save();
  }

  void addFocus(int minutes) {
    focus.add(minutes);
    markActivity(2);
    save();
  }

  int get focusMinutes => focus.fold(0, (a, b) => a + b);

  /// Intensité d'activité d'un jour (actions enregistrées ou, à défaut, tâches/séances datées).
  int activityOn(DateTime d) {
    final k = dayKey(d);
    var derived = tasks.where((t) => t.doneAt != null && dayKey(t.doneAt!) == k).length +
        sessions.where((s) => dayKey(s.date) == k).length;
    return max(activity[k] ?? 0, derived);
  }

  /// Courbe d'avancement réel : (date, part de tâches validées).
  List<(DateTime, double)> get burnUp {
    final done = tasks.where((t) => t.status == 2 && t.doneAt != null).toList()
      ..sort((a, b) => a.doneAt!.compareTo(b.doneAt!));
    final n = tasks.isEmpty ? 1 : tasks.length;
    final pts = <(DateTime, double)>[(startDate, 0.0)];
    for (var i = 0; i < done.length; i++) {
      pts.add((done[i].doneAt!, (i + 1) / n));
    }
    pts.add((DateTime.now(), progress));
    return pts;
  }

  // ================= Règles métier =================
  static double _w(int s) => s == 2 ? 1 : (s == 1 ? 0.5 : 0);
  double progressOf(Iterable<Task> l) => l.isEmpty ? 0 : l.fold<double>(0, (a, t) => a + _w(t.status)) / l.length;
  double get progress => progressOf(tasks);
  double stageProgress(int s) => progressOf(tasks.where((t) => t.stage == s));
  int get remaining => tasks.where((t) => t.status != 2).length;
  int get validated => tasks.where((t) => t.status == 2).length;
  int doneBy(String name) => tasks.where((t) => t.status == 2 && t.assignee == name).length;

  String emojiOf(String name) {
    for (final m in members) {
      if (m.name == name) return m.emoji;
    }
    return name == myName ? myEmoji : 'f';
  }

  Task? get nextAction {
    final l = tasks.where((t) => t.status != 2).toList()
      ..sort((a, b) {
        final c = b.status.compareTo(a.status);
        return c != 0 ? c : b.priority.compareTo(a.priority);
      });
    return l.isEmpty ? null : l.first;
  }

  /// (icône, message) : situation du projet par rapport au planning.
  (IconData, String) get weatherInfo {
    final d = defense;
    if (d == null) return (Icons.event_outlined, 'Date de soutenance à définir');
    final total = d.difference(startDate).inMinutes;
    if (total <= 0) return (Icons.explore_outlined, '');
    final elapsed = (DateTime.now().difference(startDate).inMinutes / total).clamp(0.0, 1.0);
    final gap = progress - elapsed;
    if (gap >= 0) return (Icons.check_circle_outline, 'Planning respecté');
    if (gap > -0.15) return (Icons.schedule, 'Léger retard sur le planning');
    return (Icons.warning_amber_rounded, 'Retard significatif : prioriser les tâches clés');
  }

  String get weather => weatherInfo.$2;
}

final store = Store();

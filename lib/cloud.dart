import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, SupabaseClient, FileOptions;
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';
import 'store.dart';

// ======================= Modèles =======================

/// Profil d'un compte : étudiant (école, filière, année, encadrant) ou enseignant.
class Profile {
  final String userId, role, email, fullName, school, filiere, studyYear, supervisorName, supervisorEmail, department;
  const Profile({
    required this.userId,
    required this.role,
    required this.email,
    required this.fullName,
    this.school = '',
    this.filiere = '',
    this.studyYear = '',
    this.supervisorName = '',
    this.supervisorEmail = '',
    this.department = '',
  });
  bool get isTeacher => role == 'teacher';
  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'role': role,
        'email': email,
        'full_name': fullName,
        'school': school,
        'filiere': filiere,
        'study_year': studyYear,
        'supervisor_name': supervisorName,
        'supervisor_email': supervisorEmail.trim().toLowerCase(),
        'department': department,
      };
  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        userId: j['user_id'] as String,
        role: j['role'] as String,
        email: (j['email'] ?? '') as String,
        fullName: (j['full_name'] ?? '') as String,
        school: (j['school'] ?? '') as String,
        filiere: (j['filiere'] ?? '') as String,
        studyYear: (j['study_year'] ?? '') as String,
        supervisorName: (j['supervisor_name'] ?? '') as String,
        supervisorEmail: (j['supervisor_email'] ?? '') as String,
        department: (j['department'] ?? '') as String,
      );
}

class Appointment {
  final int id;
  final String code, title, place;
  final DateTime startsAt;
  final int durationMin;
  final bool visio;
  const Appointment(this.id, this.code, this.title, this.place, this.startsAt, this.durationMin, this.visio);
  factory Appointment.fromJson(Map<String, dynamic> j) => Appointment(
        (j['id'] as num).toInt(),
        j['code'] as String,
        (j['title'] ?? '') as String,
        (j['place'] ?? '') as String,
        DateTime.parse(j['starts_at'] as String).toLocal(),
        ((j['duration_min'] ?? 60) as num).toInt(),
        (j['visio'] ?? false) as bool,
      );
}

class ChatMessage {
  final int id;
  final String code, senderId, senderName, senderRole, body;
  final DateTime at;
  const ChatMessage(this.id, this.code, this.senderId, this.senderName, this.senderRole, this.body, this.at);
  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        (j['id'] as num).toInt(),
        j['code'] as String,
        j['sender_id'] as String,
        (j['sender_name'] ?? '') as String,
        (j['sender_role'] ?? 'student') as String,
        (j['body'] ?? '') as String,
        DateTime.parse(j['created_at'] as String).toLocal(),
      );
  bool get isVisio => body.startsWith(visioPrefix);
  String get visioUrl => body.substring(visioPrefix.length).trim();
}

const visioPrefix = '[visio] ';

/// Types de documents échangés entre étudiants et encadrant.
const docKinds = {
  'avancement': 'Rapport d’avancement',
  'appreciation': 'Fiche d’appréciation',
  'final': 'Livrable final',
  'autre': 'Autre document',
};

class SharedDoc {
  final int id;
  final String code, kind, title, path, uploaderName, uploaderRole, note, uploadedBy;
  final DateTime at;
  const SharedDoc(this.id, this.code, this.kind, this.title, this.path, this.uploaderName, this.uploaderRole, this.note,
      this.uploadedBy, this.at);
  factory SharedDoc.fromJson(Map<String, dynamic> j) => SharedDoc(
        (j['id'] as num).toInt(),
        j['code'] as String,
        j['kind'] as String,
        (j['title'] ?? '') as String,
        j['path'] as String,
        (j['uploader_name'] ?? '') as String,
        (j['uploader_role'] ?? 'student') as String,
        (j['note'] ?? '') as String,
        (j['uploaded_by'] ?? '') as String,
        DateTime.parse(j['created_at'] as String).toLocal(),
      );
}

/// Groupe encadré, vu par un enseignant.
class SupervisedGroup {
  final String code;
  final Map<String, dynamic> data;
  final List<Profile> students;
  const SupervisedGroup(this.code, this.data, this.students);

  String get title => (data['title'] ?? 'Projet sans titre') as String;
  String get projectType {
    final value = data['projectType'];
    return value == 'PFA' || value == 'PFE' ? value as String : 'Type non précisé';
  }
  List<Task> get tasks =>
      ((data['tasks'] ?? []) as List).map((e) => Task.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  List<Session> get sessions =>
      ((data['sessions'] ?? []) as List).map((e) => Session.fromJson(Map<String, dynamic>.from(e as Map))).toList();
  DateTime? get defense => data['defense'] == null ? null : DateTime.tryParse(data['defense'] as String);
  double get progress => store.progressOf(tasks);
  double stageProgress(int s) => store.progressOf(tasks.where((t) => t.stage == s));
  String get studentNames => students.isEmpty ? 'Aucun étudiant' : students.map((s) => s.fullName).join(', ');
  String get filiere => students.isEmpty ? '' : students.first.filiere;
  String get school => students.isEmpty ? '' : students.first.school;
  String get year => students.isEmpty ? '' : students.first.studyYear;
}

// ======================= Accès Supabase =======================

class Cloud {
  SupabaseClient? get _sb => cloudConfigured ? Supabase.instance.client : null;
  String? get uid => _sb?.auth.currentUser?.id;
  String get email => _sb?.auth.currentUser?.email ?? '';

  // ---- Profils ----
  Future<Profile?> myProfile() async {
    final sb = _sb, id = uid;
    if (sb == null || id == null) return null;
    final row = await sb.from('profiles').select().eq('user_id', id).maybeSingle();
    return row == null ? null : Profile.fromJson(Map<String, dynamic>.from(row));
  }

  Future<void> saveProfile(Profile p) async => _sb?.from('profiles').upsert(p.toJson());

  // ---- Enseignant : groupes encadrés ----
  Future<List<SupervisedGroup>> supervisedGroups() async {
    final sb = _sb;
    if (sb == null) return [];
    final rows = await sb.rpc('supervised_groups') as List;
    if (rows.isEmpty) return [];
    final codes = [for (final r in rows) r['code'] as String];
    final mem = await sb.from('members').select('user_id,code').inFilter('code', codes) as List;
    final ids = {for (final m in mem) m['user_id'] as String}.toList();
    final profs = ids.isEmpty ? <dynamic>[] : await sb.from('profiles').select().inFilter('user_id', ids) as List;
    final byId = {for (final p in profs) p['user_id'] as String: Profile.fromJson(Map<String, dynamic>.from(p as Map))};
    return [
      for (final r in rows)
        SupervisedGroup(
          r['code'] as String,
          Map<String, dynamic>.from(r['data'] as Map),
          [
            for (final m in mem)
              if (m['code'] == r['code'] && byId[m['user_id']] != null) byId[m['user_id']]!,
          ],
        ),
    ];
  }

  // ---- Rendez-vous ----
  Future<List<Appointment>> appointments(List<String> codes) async {
    final sb = _sb;
    if (sb == null || codes.isEmpty) return [];
    final rows = await sb.from('appointments').select().inFilter('code', codes).order('starts_at') as List;
    return [for (final r in rows) Appointment.fromJson(Map<String, dynamic>.from(r as Map))];
  }

  Future<void> addAppointment(String code, String title, DateTime at, int minutes, String place, bool visio) async {
    await _sb?.from('appointments').insert({
      'code': code,
      'title': title,
      'starts_at': at.toUtc().toIso8601String(),
      'duration_min': minutes,
      'place': place,
      'visio': visio,
    });
  }

  Future<void> deleteAppointment(int id) async => _sb?.from('appointments').delete().eq('id', id);

  // ---- Messagerie ----
  Future<List<ChatMessage>> messages(String code) async {
    final sb = _sb;
    if (sb == null) return [];
    final rows = await sb.from('messages').select().eq('code', code).order('created_at', ascending: false).limit(300) as List;
    return [for (final r in rows.reversed) ChatMessage.fromJson(Map<String, dynamic>.from(r as Map))];
  }

  Future<void> send(String code, String body) async {
    final p = store.profile;
    await _sb?.from('messages').insert({
      'code': code,
      'sender_name': p?.fullName ?? store.myName,
      'sender_role': p?.role ?? 'student',
      'body': body,
    });
  }

  // ---- Documents (Supabase Storage, bucket privé « documents ») ----
  Future<List<SharedDoc>> documents(List<String> codes) async {
    final sb = _sb;
    if (sb == null || codes.isEmpty) return [];
    final rows = await sb.from('documents').select().inFilter('code', codes).order('created_at', ascending: false) as List;
    return [for (final r in rows) SharedDoc.fromJson(Map<String, dynamic>.from(r as Map))];
  }

  Future<void> uploadDoc(String code, String kind, String title, String fileName, Uint8List bytes, {String note = ''}) async {
    final sb = _sb;
    if (sb == null) throw StateError('Non connecté');
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final path = '$code/${DateTime.now().millisecondsSinceEpoch}_$safe';
    final lower = safe.toLowerCase();
    final type = lower.endsWith('.pdf')
        ? 'application/pdf'
        : lower.endsWith('.zip')
            ? 'application/zip'
            : 'application/octet-stream';
    await sb.storage.from('documents').uploadBinary(path, bytes, fileOptions: FileOptions(contentType: type));
    final p = store.profile;
    await sb.from('documents').insert({
      'code': code,
      'kind': kind,
      'title': title,
      'path': path,
      'uploader_name': p?.fullName ?? store.myName,
      'uploader_role': p?.role ?? 'student',
      'note': note,
    });
  }

  Future<void> openDoc(SharedDoc d) async {
    final sb = _sb;
    if (sb == null) return;
    final url = await sb.storage.from('documents').createSignedUrl(d.path, 3600);
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> deleteDoc(SharedDoc d) async {
    final sb = _sb;
    if (sb == null) return;
    await sb.storage.from('documents').remove([d.path]);
    await sb.from('documents').delete().eq('id', d.id);
  }

  // ---- Visioconférence (Jitsi Meet, sans installation) ----
  String visioUrl(String code) => 'https://meet.jit.si/MonPFM-Encadrement-${code.replaceAll('-', '')}';

  Future<void> openVisio(String code) async =>
      launchUrl(Uri.parse(visioUrl(code)), mode: LaunchMode.externalApplication);
}

final cloud = Cloud();

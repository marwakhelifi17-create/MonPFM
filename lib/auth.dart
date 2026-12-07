import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase, AuthException;
import 'cloud.dart';
import 'fx.dart';
import 'moroccan.dart';
import 'store.dart';
import 'theme.dart';

/// Espace choisi sur l'écran d'accueil ('student' ou 'teacher'), vérifié après la connexion.
final pendingRole = ValueNotifier<String?>(null);

/// Message affiché sur l'écran d'accueil (ex. : mauvais espace de connexion).
final authNotice = ValueNotifier<String?>(null);

/// Choisit l'écran : accueil -> connexion -> profil -> (groupe) -> espace étudiant ou enseignant.
class AuthGate extends StatefulWidget {
  final Widget studentHome, teacherHome;
  const AuthGate({super.key, required this.studentHome, required this.teacherHome});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool signedIn = Supabase.instance.client.auth.currentSession != null;
  bool loading = false;
  String? error;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((s) {
      if (!mounted) return;
      final now = s.session != null;
      if (now == signedIn) return;
      setState(() => signedIn = now);
      if (now) _load();
    });
    if (signedIn) _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final p = await cloud.myProfile();
      final wanted = pendingRole.value;
      if (p != null && wanted != null && p.role != wanted) {
        authNotice.value = p.isTeacher
            ? 'Ce compte est un compte enseignant. Utilisez l’espace enseignant.'
            : 'Ce compte est un compte étudiant. Utilisez l’espace étudiant.';
        await store.signOut();
        if (mounted) setState(() => loading = false);
        return;
      }
      store.setProfile(p);
      if (p != null && !p.isTeacher && store.groupCode == null) await store.restoreGroup();
    } catch (e) {
      error = 'Impossible de charger le profil. Vérifiez la connexion et que le script supabase.sql (V3) a bien été exécuté.\n$e';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          if (!signedIn) return const RoleChooser();
          if (loading) return const _Loading();
          if (error != null) {
            return _AuthShell(
              title: 'Connexion interrompue',
              subtitle: 'Une erreur est survenue.',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(error!, style: TextStyle(color: Colors.red.shade700)),
                const SizedBox(height: 16),
                FilledButton(onPressed: _load, child: const Text('Réessayer')),
                TextButton(onPressed: () => store.signOut(), child: const Text('Se déconnecter')),
              ]),
            );
          }
          final p = store.profile;
          if (p == null) return ProfileSetupPage(role: pendingRole.value ?? 'student');
          if (p.isTeacher) return widget.teacherHome;
          if (store.groupCode == null) return const GroupPage();
          return widget.studentHome;
        },
      );
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: const Padding(
              padding: EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Skeleton(height: 150, radius: 14),
                SizedBox(height: 16),
                Skeleton(height: 90),
                SizedBox(height: 12),
                Skeleton(height: 56),
              ]),
            ),
          ),
        ),
      );
}

/// Mise en page des écrans d'accès : panneau institutionnel à gauche (grand écran) ou en haut (téléphone).
class _AuthShell extends StatelessWidget {
  final String title, subtitle;
  final Widget child;
  final VoidCallback? onBack;
  const _AuthShell({required this.title, required this.subtitle, required this.child, this.onBack});

  Widget _brand(bool wide) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            const Logo(size: 46),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('MonPFM', style: titleFont(24, color: Colors.white)),
              const Text('Plateforme de suivi des projets de fin d’études',
                  style: TextStyle(color: Colors.white70, fontSize: 12)),
            ]),
          ]),
          if (wide) ...[
            const SizedBox(height: 40),
            Text('مرحبا بك', style: titleFont(26, color: kGoldLight)),
            const SizedBox(height: 6),
            Text('Encadrement,\nsuivi et évaluation\ndu PFE.', style: titleFont(34, color: Colors.white, height: 1.2)),
            const SizedBox(height: 18),
            for (final l in const [
              (Icons.timeline_outlined, 'Suivi de l’avancement par étape'),
              (Icons.forum_outlined, 'Échanges et visioconférences avec l’encadrant'),
              (Icons.description_outlined, 'Rapports d’avancement et fiches d’appréciation'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [
                  Icon(l.$1, color: kGoldLight, size: 20),
                  const SizedBox(width: 10),
                  Text(l.$2, style: const TextStyle(color: Colors.white, fontSize: 14)),
                ]),
              ),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (onBack != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(onPressed: onBack, icon: const Icon(Icons.arrow_back, size: 18), label: const Text('Retour')),
        ),
      Text(title, style: titleFont(26)),
      const SizedBox(height: 4),
      Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.outline)),
      const SizedBox(height: 12),
      const StarDivider(),
      const SizedBox(height: 18),
      child,
    ]);
    return Scaffold(
      body: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 900;
        final panel = Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kPrimaryLight, kDeep]),
          ),
          child: Stack(children: [
            const Positioned.fill(child: ZelligePattern(opacity: 0.06, cell: 64)),
            Positioned(right: -70, bottom: -70, child: ZelligeStar(size: 320, color: Colors.white.withOpacity(0.05))),
            const Positioned(left: 0, right: 0, bottom: 0, child: ZelligeBorder(height: 8)),
            SafeArea(
              child: Align(
                alignment: wide ? Alignment.centerLeft : Alignment.topLeft,
                child: Padding(padding: EdgeInsets.fromLTRB(wide ? 56 : 28, 28, 28, 28), child: _brand(wide)),
              ),
            ),
          ]),
        );
        final formArea = Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: form),
          ),
        );
        if (wide) {
          return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: 5, child: panel), Expanded(flex: 6, child: formArea)]);
        }
        return Column(children: [panel, Expanded(child: formArea)]);
      }),
    );
  }
}

// ======================= Accueil : choix de l'espace =======================

class RoleChooser extends StatefulWidget {
  const RoleChooser({super.key});
  @override
  State<RoleChooser> createState() => _RoleChooserState();
}

class _RoleChooserState extends State<RoleChooser> {
  String? role;

  @override
  Widget build(BuildContext context) {
    if (role != null) {
      return AuthPage(role: role!, onBack: () => setState(() => role = null));
    }
    return _AuthShell(
      title: 'Bienvenue',
      subtitle: 'Choisissez votre espace de connexion.',
      child: ValueListenableBuilder<String?>(
        valueListenable: authNotice,
        builder: (context, notice, _) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (notice != null) _Notice(notice),
          _RoleCard(
            icon: Icons.school_outlined,
            title: 'Espace étudiant',
            text: 'Planifier et suivre votre PFE, échanger avec votre encadrant, déposer vos rapports.',
            onTap: () => setState(() {
              authNotice.value = null;
              role = 'student';
            }),
          ),
          const SizedBox(height: 14),
          _RoleCard(
            icon: Icons.co_present_outlined,
            title: 'Espace enseignant',
            text: 'Suivre les groupes encadrés, planifier les rendez-vous, évaluer l’avancement.',
            onTap: () => setState(() {
              authNotice.value = null;
              role = 'teacher';
            }),
          ),
        ]),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final String text;
  const _Notice(this.text);
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4E0),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE9C46A)),
        ),
        child: Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFF8A5A00), size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: Color(0xFF5C3D00)))),
        ]),
      );
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final VoidCallback onTap;
  const _RoleCard({required this.icon, required this.title, required this.text, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return HoverLift(
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: cs.primary, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(text, style: TextStyle(color: cs.outline, fontSize: 13, height: 1.35)),
                ]),
              ),
              Icon(Icons.chevron_right, color: cs.outline),
            ]),
          ),
        ),
      ),
    );
  }
}

// ======================= Connexion / inscription =======================

class AuthPage extends StatefulWidget {
  final String role;
  final VoidCallback onBack;
  const AuthPage({super.key, required this.role, required this.onBack});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final email = TextEditingController();
  final pass = TextEditingController();
  bool signup = false, busy = false, hide = true, isErr = true;
  String? msg;

  bool get teacher => widget.role == 'teacher';

  Future<void> _go() async {
    final e = email.text.trim(), p = pass.text;
    if (!e.contains('@') || p.length < 6) {
      setState(() {
        msg = 'Saisissez une adresse email valide et un mot de passe de 6 caractères minimum.';
        isErr = true;
      });
      return;
    }
    setState(() {
      busy = true;
      msg = null;
    });
    pendingRole.value = widget.role;
    try {
      final auth = Supabase.instance.client.auth;
      if (signup) {
        final r = await auth.signUp(email: e, password: p);
        if (r.session == null) {
          setState(() {
            msg = 'Compte créé. Confirmez votre adresse email, puis connectez-vous.';
            isErr = false;
            signup = false;
          });
        }
      } else {
        await auth.signInWithPassword(email: e, password: p);
      }
    } on AuthException catch (ex) {
      setState(() {
        msg = ex.message == 'Invalid login credentials' ? 'Email ou mot de passe incorrect.' : ex.message;
        isErr = true;
      });
    } catch (_) {
      setState(() {
        msg = 'Erreur réseau, veuillez réessayer.';
        isErr = true;
      });
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => _AuthShell(
        onBack: widget.onBack,
        title: teacher ? 'Espace enseignant' : 'Espace étudiant',
        subtitle: signup
            ? (teacher ? 'Créez votre compte encadrant.' : 'Créez votre compte étudiant.')
            : 'Connectez-vous avec votre adresse email${teacher ? ' institutionnelle' : ''}.',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: fieldDeco(context, 'Adresse email', icon: Icons.mail_outline),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: pass,
            obscureText: hide,
            onSubmitted: (_) => _go(),
            decoration: fieldDeco(context, 'Mot de passe (6 caractères min.)',
                icon: Icons.lock_outline,
                suffix: IconButton(
                    icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => hide = !hide))),
          ),
          if (teacher && signup)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                'Utilisez l’adresse que vos étudiants indiqueront comme email de leur encadrant : leurs groupes apparaîtront automatiquement.',
                style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5),
              ),
            ),
          if (msg != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(msg!, style: TextStyle(color: isErr ? Colors.red.shade700 : Colors.green.shade700, fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: busy ? null : _go,
            child: busy
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(signup ? 'Créer mon compte' : 'Se connecter'),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => setState(() {
              signup = !signup;
              msg = null;
            }),
            child: Text(signup ? 'J’ai déjà un compte' : 'Pas encore de compte ? S’inscrire'),
          ),
        ]),
      );
}

// ======================= Profil (première connexion ou modification) =======================

class ProfileSetupPage extends StatefulWidget {
  final String role;
  final Profile? existing;
  const ProfileSetupPage({super.key, required this.role, this.existing});
  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  late final p = widget.existing;
  late final name = TextEditingController(text: p?.fullName ?? '');
  late final school = TextEditingController(text: p?.school ?? '');
  late final filiere = TextEditingController(text: p?.filiere ?? '');
  late final supName = TextEditingController(text: p?.supervisorName ?? '');
  late final supEmail = TextEditingController(text: p?.supervisorEmail ?? '');
  late final dept = TextEditingController(text: p?.department ?? '');
  late String year = p?.studyYear.isNotEmpty == true ? p!.studyYear : studyYears[2];
  late String role = p?.role ?? widget.role;
  bool busy = false;
  String? err;

  bool get teacher => role == 'teacher';

  Future<void> _save() async {
    final n = name.text.trim();
    if (n.split(RegExp(r'\s+')).length < 2) return setState(() => err = 'Indiquez votre prénom et votre nom.');
    if (school.text.trim().isEmpty) return setState(() => err = 'Indiquez votre établissement.');
    if (!teacher) {
      if (filiere.text.trim().isEmpty) return setState(() => err = 'Indiquez votre filière.');
      if (supName.text.trim().isEmpty) return setState(() => err = 'Indiquez le nom de votre encadrant.');
      if (!supEmail.text.contains('@')) {
        return setState(() => err = 'Indiquez l’email de votre encadrant : il lui permet de suivre votre groupe.');
      }
    }
    setState(() {
      busy = true;
      err = null;
    });
    final profile = Profile(
      userId: cloud.uid ?? '',
      role: role,
      email: cloud.email,
      fullName: n,
      school: school.text.trim(),
      filiere: teacher ? '' : filiere.text.trim(),
      studyYear: teacher ? '' : year,
      supervisorName: teacher ? '' : supName.text.trim(),
      supervisorEmail: teacher ? '' : supEmail.text.trim(),
      department: teacher ? dept.text.trim() : '',
    );
    try {
      await cloud.saveProfile(profile);
      if (!teacher && store.groupCode != null && profile.supervisorName != store.supervisor) {
        store.supervisor = profile.supervisorName;
        store.save();
      }
      store.setProfile(profile);
      if (widget.existing != null && mounted) Navigator.pop(context);
    } catch (e) {
      setState(() => err = 'Enregistrement impossible : $e');
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    final fields = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.existing == null) ...[
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'student', icon: Icon(Icons.school_outlined), label: Text('Étudiant')),
            ButtonSegment(value: 'teacher', icon: Icon(Icons.co_present_outlined), label: Text('Enseignant')),
          ],
          selected: {role},
          onSelectionChanged: (s) => setState(() => role = s.first),
        ),
        const SizedBox(height: 18),
      ],
      TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: fieldDeco(context, 'Nom complet (prénom et nom)', icon: Icons.badge_outlined)),
      gap,
      TextField(
        controller: school,
        textCapitalization: TextCapitalization.words,
        decoration: fieldDeco(context, 'Établissement', icon: Icons.account_balance_outlined, hint: 'Ex. ENSA Rabat, Université Mohammed V…'),
      ),
      gap,
      if (teacher)
        TextField(controller: dept, decoration: fieldDeco(context, 'Département / spécialité (facultatif)', icon: Icons.apartment_outlined))
      else ...[
        TextField(controller: filiere, decoration: fieldDeco(context, 'Filière', icon: Icons.menu_book_outlined, hint: 'Ex. Génie informatique')),
        gap,
        DropdownButtonFormField<String>(
          value: studyYears.contains(year) ? year : studyYears.last,
          decoration: fieldDeco(context, 'Année d’études', icon: Icons.calendar_month_outlined),
          items: [for (final y in studyYears) DropdownMenuItem(value: y, child: Text(y))],
          onChanged: (v) => setState(() => year = v ?? year),
        ),
        const SizedBox(height: 20),
        sectionTitle(context, 'Encadrant'),
        TextField(controller: supName, textCapitalization: TextCapitalization.words, decoration: fieldDeco(context, 'Nom de l’encadrant', icon: Icons.person_outline, hint: 'Ex. Pr. Karim Benali')),
        gap,
        TextField(
          controller: supEmail,
          keyboardType: TextInputType.emailAddress,
          decoration: fieldDeco(context, 'Email de l’encadrant', icon: Icons.alternate_email),
        ),
        const SizedBox(height: 6),
        Text('Votre encadrant verra votre groupe dès qu’il se connectera à l’espace enseignant avec cette adresse.',
            style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5)),
      ],
      if (err != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(err!, style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600)),
        ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: busy ? null : _save,
        child: busy
            ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : Text(widget.existing == null ? 'Enregistrer et continuer' : 'Enregistrer'),
      ),
      if (widget.existing == null) TextButton(onPressed: () => store.signOut(), child: const Text('Se déconnecter')),
    ]);
    if (widget.existing != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Mon profil')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: fields),
          ),
        ),
      );
    }
    return _AuthShell(
      title: 'Votre profil',
      subtitle: teacher
          ? 'Ces informations sont visibles par les étudiants que vous encadrez.'
          : 'Ces informations identifient votre projet auprès de votre encadrant.',
      child: fields,
    );
  }
}

// ======================= Groupe de projet (étudiants) =======================

class GroupPage extends StatefulWidget {
  const GroupPage({super.key});
  @override
  State<GroupPage> createState() => _GroupPageState();
}

class _GroupPageState extends State<GroupPage> {
  final code = TextEditingController();
  bool busy = false;
  String? err;

  String get _name => store.profile?.fullName ?? store.myName;

  Future<void> _run(Future<String?> Function() f) async {
    setState(() {
      busy = true;
      err = null;
    });
    final r = await f();
    if (mounted) {
      setState(() {
        busy = false;
        err = r;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _AuthShell(
      title: 'Groupe de projet',
      subtitle: 'Créez le groupe de votre PFE ou rejoignez celui de votre binôme.',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Nouveau projet', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text('Un code de groupe sera généré pour l’envoyer à votre binôme.', style: TextStyle(color: cs.outline, fontSize: 13)),
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.add),
                onPressed: busy ? null : () => _run(() => store.createGroup(_name, 'f')),
                label: const Text('Créer le groupe'),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Rejoindre un groupe existant', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              TextField(
                controller: code,
                textCapitalization: TextCapitalization.characters,
                decoration: fieldDeco(context, 'Code du groupe', icon: Icons.key_outlined, hint: 'Ex. PFA-X7K2M'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: busy ? null : () => _run(() => store.joinGroup(code.text, _name, 'f')),
                child: const Text('Rejoindre'),
              ),
            ]),
          ),
        ),
        if (err != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(err!, style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 8),
        TextButton(onPressed: () => store.signOut(), child: const Text('Se déconnecter')),
      ]),
    );
  }
}

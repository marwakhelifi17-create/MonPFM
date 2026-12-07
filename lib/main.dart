import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;
import 'auth.dart';
import 'config.dart';
import 'dashboard.dart';
import 'encadrement.dart';
import 'fx.dart';
import 'journal.dart';
import 'kanban.dart';
import 'launch.dart';
import 'search.dart';
import 'stats.dart';
import 'teacher.dart';
import 'store.dart';
import 'theme.dart';
import 'tools.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (cloudConfigured) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  }
  await store.load();
  if (cloudConfigured && Supabase.instance.client.auth.currentSession != null && store.groupCode != null) {
    store.startSync();
  }
  runApp(const MonPFMApp());
}

class MonPFMApp extends StatelessWidget {
  const MonPFMApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: darkMode,
        builder: (context, dark, _) => MaterialApp(
          title: 'MonPFM',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: Launch(child: cloudConfigured ? const AuthGate(studentHome: Home(), teacherHome: TeacherHome()) : const Home()),
        ),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int _i = 0;
  final _pagesKey = GlobalKey();

  static const _items = [
    (Icons.home_outlined, Icons.home, 'Accueil'),
    (Icons.view_kanban_outlined, Icons.view_kanban, 'Kanban'),
    (Icons.edit_note, Icons.edit_note, 'Journal'),
    (Icons.forum_outlined, Icons.forum, 'Encadrement'),
    (Icons.mic_none, Icons.mic, 'Soutenance'),
    (Icons.insights_outlined, Icons.insights, 'Bilan'),
  ];

  @override
  void initState() {
    super.initState();
    searchRequests.addListener(_search);
  }

  @override
  void dispose() {
    searchRequests.removeListener(_search);
    super.dispose();
  }

  Future<void> _search() async {
    final r = await showSearchPalette(context);
    if (r != null && mounted) setState(() => _i = r);
  }

  @override
  Widget build(BuildContext context) {
    final pages = IndexedStack(
      key: _pagesKey,
      index: _i,
      children: const [Dashboard(), KanbanPage(), JournalPage(), EncadrementPage(), ToolsPage(), StatsPage()],
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): _search,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): _search,
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(builder: (context, box) {
          if (box.maxWidth < 860) {
            return Scaffold(
              body: pages,
              bottomNavigationBar: NavigationBar(
                labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
                selectedIndex: _i,
                onDestinationSelected: (v) => setState(() => _i = v),
                destinations: [
                  for (final it in _items) NavigationDestination(icon: Icon(it.$1), selectedIcon: Icon(it.$2), label: it.$3),
                ],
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
                leading: const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Logo(size: 44)),
                trailing: const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: ThemeToggle(),
                ),
                destinations: [
                  for (final it in _items)
                    NavigationRailDestination(icon: Icon(it.$1), selectedIcon: Icon(it.$2), label: Text(it.$3)),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: Center(
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1240), child: pages),
                ),
              ),
            ]),
          );
        }),
      ),
    );
  }
}

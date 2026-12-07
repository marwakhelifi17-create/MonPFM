import 'package:flutter/material.dart';
import 'fx.dart';
import 'moroccan.dart';
import 'store.dart';
import 'theme.dart';

/// Écran de lancement animé, puis présentation (la toute première fois), puis l'application.
class Launch extends StatefulWidget {
  final Widget child;
  const Launch({super.key, required this.child});
  @override
  State<Launch> createState() => _LaunchState();
}

class _LaunchState extends State<Launch> {
  bool _splash = true;
  late bool _onboarding;

  @override
  void initState() {
    super.initState();
    _onboarding = !store.onboarded;
    Future.delayed(const Duration(milliseconds: 2100), () {
      if (mounted) setState(() => _splash = false);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 600),
        child: _splash
            ? const _Splash(key: ValueKey('splash'))
            : _onboarding
                ? Onboarding(
                    key: const ValueKey('onboarding'),
                    onDone: () {
                      store.setOnboarded();
                      setState(() => _onboarding = false);
                    },
                  )
                : KeyedSubtree(key: const ValueKey('app'), child: widget.child),
      );
}

class _Splash extends StatelessWidget {
  const _Splash({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kDeep,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kPrimaryLight, kDeep]),
          ),
          child: Stack(children: [
            const Positioned.fill(child: ZelligePattern(opacity: 0.06, cell: 64)),
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Opacity(
                  opacity: v,
                  child: Transform.translate(
                    offset: Offset(0, (1 - v) * 10),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Logo(size: 96),
                      const SizedBox(height: 22),
                      Text('MonPFM', style: titleFont(38, color: Colors.white)),
                      Text('مشروعي', style: titleFont(26, color: kGoldLight)),
                      const SizedBox(height: 10),
                      const SizedBox(width: 120, child: StarDivider()),
                      const SizedBox(height: 12),
                      const Text('Suivi et encadrement des projets de fin d’études',
                          style: TextStyle(color: Colors.white70, letterSpacing: 0.3)),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );
}

class Onboarding extends StatefulWidget {
  final VoidCallback onDone;
  const Onboarding({super.key, required this.onDone});
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _ctl = PageController();
  int _page = 0;

  static const _pages = [
    (Icons.view_kanban_outlined, 'Planifier le projet', 'Un tableau Kanban par étape : état de l’art, conception, développement, rapport, présentation.'),
    (Icons.forum_outlined, 'Échanger avec l’encadrant', 'Messagerie, visioconférences, rendez-vous planifiés et dépôt des rapports d’avancement.'),
    (Icons.insights_outlined, 'Mesurer l’avancement', 'Avancement réel comparé au planning, journal d’encadrement et préparation de la soutenance.'),
  ];

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final last = _page == _pages.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: widget.onDone, child: const Text('Passer')),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _ctl,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) {
                    final pg = _pages[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        SizedBox(
                          width: 190,
                          height: 190,
                          child: Stack(alignment: Alignment.center, children: [
                            ZelligeStar(size: 190, color: cs.primary.withOpacity(0.08)),
                            ZelligeStar(size: 150, color: kGold.withOpacity(0.22)),
                            ArchBadge(
                              width: 92,
                              height: 108,
                              child: Padding(padding: const EdgeInsets.only(top: 14), child: Icon(pg.$1, color: Colors.white, size: 40)),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 32),
                        Text(pg.$2, textAlign: TextAlign.center, style: titleFont(24)),
                        const SizedBox(height: 14),
                        Text(pg.$3, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.5, color: cs.outline)),
                      ]),
                    );
                  },
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == _page ? cs.primary : cs.outlineVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.all(24),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      if (last) {
                        widget.onDone();
                      } else {
                        _ctl.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
                      }
                    },
                    child: Text(last ? 'Commencer' : 'Suivant'),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

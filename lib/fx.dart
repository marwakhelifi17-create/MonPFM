import 'package:flutter/material.dart';
import 'moroccan.dart';
import 'store.dart';
import 'theme.dart';

/// Carte qui se soulève très légèrement au survol (retour visuel discret).
class HoverLift extends StatefulWidget {
  final Widget child;
  const HoverLift({super.key, required this.child});
  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _h = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _h = true),
        onExit: (_) => setState(() => _h = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            boxShadow: _h
                ? [BoxShadow(color: kDeep.withOpacity(0.08), blurRadius: 16, offset: const Offset(0, 6))]
                : const [],
          ),
          child: widget.child,
        ),
      );
}

/// Apparition en fondu (le retard grandit avec [index]).
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: Duration(milliseconds: 300 + index * 60),
        curve: Curves.easeOutCubic,
        builder: (context, v, ch) => Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, (1 - v) * 8), child: ch),
        ),
        child: child,
      );
}

/// Monogramme de l'application : arche mauresque bleu Majorelle, étoile zellige dorée et initiale.
class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 44});
  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Center(
          child: ArchBadge(
            width: size * 0.88,
            height: size,
            child: Padding(
              padding: EdgeInsets.only(top: size * 0.12),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                ZelligeStar(size: size * 0.2, color: kGold),
                SizedBox(height: size * 0.02),
                Text('M', style: titleFont(size * 0.46, color: Colors.white, w: FontWeight.w700, height: 1)),
              ]),
            ),
          ),
        ),
      );
}

/// Bandeau (dégradé Majorelle, motif zellige, frise dorée) utilisé en tête d'écran.
class HeaderBand extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const HeaderBand({super.key, required this.child, this.padding = const EdgeInsets.all(22)});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kPrimaryLight, kDeep]),
          ),
          child: Stack(children: [
            const Positioned.fill(child: ZelligePattern(opacity: 0.07, cell: 60)),
            const Positioned(left: 0, right: 0, bottom: 0, child: ZelligeBorder(height: 7)),
            Positioned(right: -28, top: -28, child: ZelligeStar(size: 150, color: Colors.white.withOpacity(0.06))),
            Padding(padding: EdgeInsets.fromLTRB(padding.left, padding.top, padding.right, padding.bottom + 7), child: child),
          ]),
        ),
      );
}

/// Bouton clair / sombre.
class ThemeToggle extends StatelessWidget {
  const ThemeToggle({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: darkMode,
        builder: (context, d, _) => IconButton(
          tooltip: d ? 'Mode clair' : 'Mode sombre',
          icon: Icon(d ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
          onPressed: () => store.setDark(!d),
        ),
      );
}

/// Écran vide : icône dans un cercle pâle, titre et explication.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title, text;
  const EmptyState({super.key, required this.icon, required this.title, this.text = ''});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(alignment: Alignment.center, children: [
              ZelligeStar(size: 84, color: cs.primaryContainer),
              Icon(icon, size: 32, color: cs.primary),
            ]),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          if (text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: cs.outline)),
            ),
        ]),
      ),
    );
  }
}

/// Bloc de chargement qui pulse.
class Skeleton extends StatefulWidget {
  final double height;
  final double? width;
  final double radius;
  const Skeleton({super.key, this.height = 16, this.width, this.radius = 10});
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: Color.lerp(cs.outlineVariant, cs.surfaceContainerHighest, _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Confirmation sobre après une action (remplace l'ancienne animation de célébration).
void celebrate(BuildContext context, String message) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
    content: Row(children: [
      const Icon(Icons.check_circle_outline, color: kGoldLight, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text(message)),
    ]),
    duration: const Duration(seconds: 2),
  ));
}

/// Message d'information court.
void toast(BuildContext context, String message) =>
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(message)));

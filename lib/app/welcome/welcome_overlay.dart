import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Welcome screen shown once when the app starts: "Gurbani Sagar" on top, the
/// Khanda in the middle and "ੴ ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ ॥" below it. It then fades away,
/// revealing the app (already loading underneath). A tap skips it.
class WelcomeOverlay extends StatefulWidget {
  const WelcomeOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<WelcomeOverlay> createState() => _WelcomeOverlayState();
}

class _WelcomeOverlayState extends State<WelcomeOverlay> with SingleTickerProviderStateMixin {
  /// Transparent PNG, drawn straight on the page background.
  static const _image = 'assets/images/khanda.png';

  /// Fade-out starts at this point of the animation (0..1): the screen is
  /// fully shown for ~3.3 s, then fades for ~0.7 s.
  static const _fadeOutStart = 0.82;

  // The end is detected with a status listener, not forward().whenComplete:
  // a tap restarts the animation (see [_skip]), and the first forward()'s
  // future then never completes, which left an invisible welcome screen on
  // top that swallowed every tap.
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 4000))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) setState(() => _done = true);
        })
        ..forward();

  bool _done = false;

  Animation<double> _part(double from, double to, [Curve curve = Curves.easeOut]) =>
      CurvedAnimation(parent: _c, curve: Interval(from, to, curve: curve));

  late final _title = _part(0.0, 0.25);
  late final _khanda = _part(0.05, 0.35);
  late final _khandaScale = Tween(begin: 0.8, end: 1.0).animate(_part(0.05, 0.4, Curves.easeOutBack));
  late final _glow = _part(0.2, 0.55, Curves.easeInOut);
  late final _mantar = _part(0.3, 0.5);
  late final _fadeOut = _part(_fadeOutStart, 1.0, Curves.easeIn);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    precacheImage(const AssetImage(_image), context);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _skip() {
    if (_c.value < _fadeOutStart) _c.forward(from: _fadeOutStart);
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _c,
            // Once fading, taps already reach the app underneath.
            builder: (context, _) => IgnorePointer(
              ignoring: _c.value >= _fadeOutStart,
              child: Opacity(
                opacity: 1 - _fadeOut.value,
                child: Transform.scale(
                  scale: 1 + 0.06 * _fadeOut.value,
                  child: _buildWelcome(context),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWelcome(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? AppPalette.cream : AppPalette.surmai;
    final accent = isDark ? AppPalette.basantiBright : AppPalette.basanti;
    final size = MediaQuery.sizeOf(context);
    final khandaSize = (size.shortestSide * 0.5).clamp(140.0, 260.0);

    return GestureDetector(
      onTap: _skip,
      child: Material(
        child: Container(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 1.1,
              colors: isDark
                  ? const [Color(0xFF1B2638), AppPalette.surmaiNight]
                  : const [Colors.white, AppPalette.ivory],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 2),
                _fadeSlide(
                  _title,
                  -16,
                  Text(
                    'Gurbani Sagar',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: titleColor,
                    ),
                  ),
                ),
                const Spacer(flex: 2),
                Opacity(
                  opacity: _khanda.value,
                  child: Transform.scale(
                    scale: _khandaScale.value,
                    child: Container(
                      width: khandaSize,
                      height: khandaSize,
                      // Soft golden glow behind the Khanda, same page background around it.
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            accent.withValues(alpha: (isDark ? 0.30 : 0.22) * _glow.value),
                            accent.withValues(alpha: 0),
                          ],
                        ),
                      ),
                      child: Image.asset(_image, fit: BoxFit.contain),
                    ),
                  ),
                ),
                const SizedBox(height: 36),
                _fadeSlide(
                  _mantar,
                  16,
                  Text(
                    'ੴ ਸਤਿਗੁਰ ਪ੍ਰਸਾਦਿ ॥',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'NotoSansGurmukhi',
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      color: isDark ? accent : AppPalette.surmai,
                    ),
                  ),
                ),
                const Spacer(flex: 3),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Fades [child] in while sliding it [dy] pixels into place.
  Widget _fadeSlide(Animation<double> a, double dy, Widget child) => Opacity(
        opacity: a.value,
        child: Transform.translate(offset: Offset(0, dy * (1 - a.value)), child: child),
      );
}

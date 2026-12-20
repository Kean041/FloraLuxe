import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../widgets/common_widgets.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({required this.onGetStarted, super.key});
  final VoidCallback onGetStarted;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entrance.value = 1;
    } else if (_entrance.isDismissed && !_entrance.isAnimating) {
      _entrance.forward();
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Animation<double> _phase(double start, double end) => _entrance.drive(
    CurveTween(curve: Interval(start, end, curve: Curves.easeOutCubic)),
  );

  Widget _reveal(double start, Widget child) {
    final progress = _phase(start, start + .45);
    return FadeTransition(
      opacity: progress,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, .20),
          end: Offset.zero,
        ).animate(progress),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final bloom = _phase(0, .55);
    final introduction = SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(26, 24, 26, wide ? 24 : 18),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  RotationTransition(
                    turns: Tween(begin: -.12, end: 0.0).animate(bloom),
                    child: ScaleTransition(
                      scale: Tween(begin: .45, end: 1.0).animate(bloom),
                      child: Image.asset(
                        'assets/images/floraluxe_flower.png',
                        height: 36,
                        width: 36,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  _reveal(
                    .04,
                    Text(
                      'FloraLuxe',
                      style: displayStyle.copyWith(
                        fontSize: 26,
                        color: floraRose,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              _reveal(
                .15,
                Text(
                  'Flowers, made\npersonal.',
                  style: displayStyle.copyWith(
                    fontSize: wide ? 58 : 46,
                    height: 1.04,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _reveal(
                .29,
                const Text(
                  'Choose a bouquet or design your own, then schedule delivery in Davao City.',
                  style: TextStyle(
                    color: floraMuted,
                    height: 1.5,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(height: 26),
              _reveal(
                .42,
                FloraActionButton(
                  label: 'Get Started',
                  onPressed: widget.onGetStarted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final cover = ClipRect(
      child: FadeTransition(
        opacity: _phase(0, .64),
        child: ScaleTransition(
          scale: Tween(begin: 1.09, end: 1.0).animate(_phase(0, 1)),
          child: Image.asset(
            'assets/images/cover.jpg',
            cacheWidth: 900,
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
    return Scaffold(
      body: wide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: cover),
                Expanded(child: Center(child: introduction)),
              ],
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: Alignment.topCenter,
                  child: FractionallySizedBox(
                    heightFactor: .72,
                    widthFactor: 1,
                    child: cover,
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [.17, .48, .71],
                      colors: [
                        Colors.transparent,
                        Color(0xA321161D),
                        floraPlum,
                      ],
                    ),
                  ),
                ),
                Align(alignment: Alignment.bottomCenter, child: introduction),
              ],
            ),
    );
  }
}

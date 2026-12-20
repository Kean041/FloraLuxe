import 'package:floraluxe/screens/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('flower unfolds once while the welcome screen opens', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: SplashScreen(onGetStarted: () {})),
    );
    final flower = find.ancestor(
      of: find.image(const AssetImage('assets/images/floraluxe_flower.png')),
      matching: find.byType(RotationTransition),
    );
    double turns() => tester.widget<RotationTransition>(flower).turns.value;
    final start = turns();
    expect(start, lessThan(0));
    await tester.pump(const Duration(milliseconds: 320));
    expect(turns(), greaterThan(start));
    expect(turns(), lessThan(0));
    await tester.pumpAndSettle();
    expect(turns(), 0);
    expect(find.text('FloraLuxe'), findsOneWidget);
    expect(find.text('Get Started').hitTestable(), findsOneWidget);
  });

  testWidgets('reduced motion shows the final splash immediately', (
    tester,
  ) async {
    var started = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: SplashScreen(onGetStarted: () => started = true),
        ),
      ),
    );
    final fades = tester.widgetList<FadeTransition>(
      find.descendant(
        of: find.byType(SplashScreen),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fades.map((fade) => fade.opacity.value), everyElement(1.0));
    await tester.tap(find.text('Get Started'));
    expect(started, isTrue);
  });
}

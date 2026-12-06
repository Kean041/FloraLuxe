import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:floraluxe/app_theme.dart';
import 'package:floraluxe/main.dart';

void main() {
  testWidgets('admin catalog starts empty and can add a product', (
    tester,
  ) async {
    await _signIn(tester, 'admin@floraluxe.test');

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('🏠'), findsOneWidget);
    expect(find.text('💐'), findsOneWidget);
    expect(find.text('📦'), findsOneWidget);
    expect(find.text('🛒'), findsOneWidget);
    expect(find.textContaining('Good day,'), findsNothing);
    expect(
      tester
          .widgetList<Text>(find.text('0'))
          .every((text) => text.textAlign == TextAlign.end),
      isTrue,
    );
    expect(
      tester.getCenter(find.byIcon(Icons.local_florist_outlined).first).dx,
      lessThan(tester.getCenter(find.text('0').first).dx),
    );
    await tester.tap(find.text('Products').last);
    await tester.pumpAndSettle();
    expect(find.text('Your catalog starts here'), findsOneWidget);

    await tester.tap(find.text('Add your first product'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Garden roses');
    await tester.enterText(find.byType(TextField).at(2), '24.50');
    await tester.enterText(find.byType(TextField).at(3), '8');
    await tester.tap(find.text('Save product'));
    await tester.pumpAndSettle();

    expect(find.text('Garden roses'), findsOneWidget);
    expect(find.textContaining('8 in stock'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('Garden roses')).style?.color,
      floraPlum,
    );
    expect(
      tester.widget<Text>(find.textContaining('8 in stock')).style?.color,
      floraBorder,
    );

    await tester.tap(find.text('Inventory').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Garden roses')).style?.color,
      floraPlum,
    );
    expect(
      tester.widget<Text>(find.text('8 available')).style?.color,
      floraBorder,
    );
    expect(tester.widget<Text>(find.text('8')).style?.color, floraPlum);

    await tester.tap(find.text('Overview').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();

    await _enterCredentials(tester, 'customer@floraluxe.test');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garden roses').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to Cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cart'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('customer-nav-cart')), findsOneWidget);
    expect(find.text('My Cart (1)'), findsOneWidget);
    await tester.ensureVisible(find.text('Proceed to Checkout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to Checkout'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '123 Garden Lane');
    await tester.drag(find.byType(ListView).last, const Offset(0, -180));
    await tester.pumpAndSettle();
    await tester.tap(find.text('mm/dd/yyyy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -80));
    await tester.pumpAndSettle();
    await tester.tap(find.text('--:-- --'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Place Order'));
    await tester.pumpAndSettle();

    expect(find.text('#FL-1001'), findsOneWidget);
    expect(find.text('Pending'), findsWidgets);
  });

  testWidgets('customer starts with no seeded flowers', (tester) async {
    await _signIn(tester, 'customer@floraluxe.test');

    expect(find.text('No bouquets yet'), findsOneWidget);
    expect(
      find.text('New bouquets will appear here when the florist adds them.'),
      findsOneWidget,
    );
  });

  testWidgets('Firebase starter catalog requires a Firebase admin session', (
    tester,
  ) async {
    await _signIn(tester, 'admin@floraluxe.test');

    await tester.tap(find.text('Products').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load starter catalog'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Sign in with your Firebase Admin account to add cloud products.',
      ),
      findsOneWidget,
    );
    expect(find.text('Your catalog starts here'), findsOneWidget);
  });

  testWidgets('customer controls open profile and settings logout', (
    tester,
  ) async {
    await _signIn(tester, 'customer@floraluxe.test');

    expect(find.text('🔍'), findsOneWidget);
    expect(find.text('🏠'), findsOneWidget);
    expect(find.text('💐'), findsOneWidget);
    expect(find.text('🛒'), findsOneWidget);
    expect(find.text('📦'), findsOneWidget);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(find.text('💐'), findsWidgets);

    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Customer account'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(find.text('Log In'), findsOneWidget);
  });

  testWidgets('rider demo account opens delivery module', (tester) async {
    await _signIn(tester, 'rider@floraluxe.test');

    expect(find.text('Rider deliveries'), findsOneWidget);
    expect(find.text('All caught up, Rider'), findsOneWidget);
  });
}

Future<void> _signIn(WidgetTester tester, String email) async {
  await tester.pumpWidget(const FloraLuxeApp());
  await tester.tap(find.text('Get Started'));
  await tester.pumpAndSettle();
  await _enterCredentials(tester, email);
}

Future<void> _enterCredentials(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), 'flora123');
  await tester.tap(find.text('Log In'));
  await tester.pumpAndSettle();
}

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:floraluxe/app_theme.dart';
import 'package:floraluxe/main.dart';
import 'package:floraluxe/services/sales_report.dart';
import 'package:floraluxe/services/local_florist_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'product creation through checkout, delivery and verified review',
    (tester) async {
      final proof = File('assets/images/mini.jpg').readAsBytesSync();
      await _signIn(
        tester,
        'admin@floraluxe.test',
        app: FloraLuxeApp(pickDeliveryPhoto: (_) async => proof),
      );

      Future<void> viewProof() async {
        await _tap(tester, find.text('View proof of delivery'));
        expect(find.text('Proof of delivery'), findsOneWidget);
        expect(find.textContaining('#FL-1001 · Rider'), findsOneWidget);
        expect(find.textContaining('Delivered '), findsOneWidget);
        final image = tester.widget<Image>(
          find.descendant(
            of: find.byType(InteractiveViewer),
            matching: find.byType(Image),
          ),
        );
        expect((image.image as MemoryImage).bytes, proof);
        await _tap(tester, find.byType(CloseButton));
      }

      expect(find.text('Dashboard'), findsNWidgets(2));
      expect(find.text('Quick actions'), findsNothing);
      expect(find.text('SHOP OVERVIEW'), findsNothing);
      await tester.tap(find.text('Products').first);
      await tester.pumpAndSettle();
      expect(find.text('Signature Red Rose Bouquet'), findsOneWidget);

      await tester.tap(find.byTooltip('Add product'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Garden roses');
      await tester.enterText(find.byType(TextField).at(2), '8');
      await tester.enterText(find.byType(TextField).at(3), '24.50');
      await _tap(tester, find.text('Save product'));
      await tester.pumpAndSettle();

      expect(find.text('Garden roses'), findsOneWidget);
      expect(find.textContaining('8 in stock'), findsWidgets);
      expect(
        tester.widget<Text>(find.text('Garden roses')).style?.color,
        floraInk,
      );
      expect(
        tester
            .widget<Text>(find.textContaining('8 in stock').last)
            .style
            ?.color,
        floraMuted,
      );

      await tester.tap(find.text('Stock').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.text('Garden roses')).style?.color,
        floraInk,
      );
      expect(
        tester.widget<Text>(find.text('8 available').last).style?.color,
        floraMuted,
      );
      expect(
        tester.getTopRight(find.byTooltip('Increase stock').last).dx,
        lessThan(tester.getTopRight(find.text('8 available').last).dx),
      );

      await tester.tap(find.text('Dashboard').last);
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('My Profile'));
      await _tap(tester, find.text('Sign out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out').last);
      await tester.pumpAndSettle();

      await _enterCredentials(tester, 'customer@floraluxe.test');
      await tester.ensureVisible(find.text('Garden roses').last);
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
      await _tap(tester, find.textContaining('Place Order'));
      expect(find.textContaining('Philippine mobile'), findsOneWidget);
      await _tap(tester, find.text('OK'));
      await tester.enterText(find.byType(TextField).at(0), 'Ana Reyes');
      await tester.enterText(find.byType(TextField).at(1), '09171234567');
      await tester.enterText(find.byType(TextField).at(2), '123 Garden Lane');
      await _tap(tester, find.text('mm/dd/yyyy'));
      await _tap(tester, find.text('OK').last);
      await _tap(tester, find.text('--:-- --'));
      await _tap(tester, find.text('OK').last);
      await _tap(tester, find.text('Cash on delivery'));
      await _tap(tester, find.text('GCash').last);
      expect(find.textContaining('FloraLuxe will'), findsNothing);
      await _tap(tester, find.text('Poblacion'));
      await _tap(tester, find.text('Matina').last);
      await tester.drag(find.byType(ListView).first, const Offset(0, 750));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Back'));
      await _tap(tester, find.text('Proceed to Checkout'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Proceed to Checkout'));
      expect(find.text('Ana Reyes'), findsOneWidget);
      expect(find.text('09171234567'), findsOneWidget);
      expect(find.text('123 Garden Lane'), findsOneWidget);
      expect(find.text('Matina'), findsOneWidget);
      expect(find.text('mm/dd/yyyy'), findsNothing);
      expect(find.text('--:-- --'), findsNothing);
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      await tester.pumpAndSettle();
      expect(find.text('GCash'), findsOneWidget);
      await _tap(tester, find.text('Place Order · ₱104.50'));
      expect(find.textContaining('GC-FL-1001'), findsOneWidget);
      expect(find.text('#FL-1001'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.textContaining('Ana Reyes'), findsOneWidget);
      expect(find.textContaining('123 Garden Lane, Matina'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await _customerLogout(tester);
      await _enterCredentials(tester, 'admin@floraluxe.test');
      await _tap(tester, find.text('Stock').last);
      expect(find.text('7 available'), findsWidgets);
      await _tap(tester, find.text('Orders').last);
      await _tap(tester, find.text('Start preparing'));
      await _tap(tester, find.text('Assign rider'));
      await _tap(tester, find.text('Rider'));
      await _tap(tester, find.text('Dashboard').last);
      await _tap(tester, find.byTooltip('Manage Riders'));
      await _tap(
        tester,
        find.byTooltip('Remove rider access for rider@floraluxe.test'),
      );
      await _tap(tester, find.text('Remove access'));
      expect(find.textContaining('active deliveries'), findsOneWidget);
      await _tap(tester, find.text('OK'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('My Profile'));
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.text('Sign out').last);
      await _enterCredentials(tester, 'rider@floraluxe.test');
      await _tap(tester, find.text('Accept delivery'));
      await _tap(tester, find.text('Pick up order'));
      await _tap(tester, find.text('Mark delivered'));
      expect(find.textContaining('GCash reference'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Confirm delivery'),
            )
            .onPressed,
        isNull,
      );
      await _tap(tester, find.text('Choose photo'));
      await _tap(tester, find.text('Cancel'));
      expect(find.text('On the way'), findsOneWidget);
      expect(find.text('View proof of delivery'), findsNothing);
      await _tap(tester, find.text('Mark delivered'));
      await _tap(tester, find.text('Choose photo'));
      await _tap(tester, find.text('Confirm delivery'));
      await _tap(tester, find.text('History'));
      expect(find.text('Delivered'), findsOneWidget);
      await viewProof();
      await _tap(tester, find.text('Profile'));
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.text('Sign out').last);
      await _enterCredentials(tester, 'admin@floraluxe.test');
      await _tap(tester, find.text('Orders').last);
      await viewProof();
      await _tap(tester, find.text('Dashboard').last);
      await _tap(tester, find.byTooltip('My Profile'));
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.text('Sign out').last);
      await _enterCredentials(tester, 'customer@floraluxe.test');
      await _tap(tester, find.text('Orders'));
      await viewProof();
      await _tap(tester, find.text('Review Garden roses'));
      await _tap(tester, find.byTooltip('5 stars'));
      await tester.enterText(find.byType(TextField), 'Beautiful!');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Save review'));
      await tester.pump(const Duration(seconds: 5));
      await _tap(tester, find.text('Home'));
      await _tap(tester, find.text('Garden roses'));
      await tester.drag(find.byType(ListView).last, const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('Beautiful!'), findsOneWidget);
    },
  );

  testWidgets('mobile catalog, search, favorites and cart quantities', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FloraLuxeApp());
    await _tap(tester, find.text('Get Started'));
    expect(find.text('Demo accounts'), findsNothing);
    await LocalFloristStore().load(initialize: true);
    await _enterCredentials(tester, 'customer@floraluxe.test');
    await _tap(tester, find.text('Roses'));
    expect(find.text('3 items'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'blush');
    await tester.pumpAndSettle();
    expect(find.text('1 item'), findsOneWidget);
    await _tap(tester, find.byTooltip('Save Blush Pink Rose Bouquet'));
    await _tap(tester, find.byTooltip('Favorites'));
    expect(find.text('1 item'), findsOneWidget);
    await _tap(tester, find.byTooltip('Add Blush Pink Rose Bouquet to cart'));
    await tester.pump(const Duration(seconds: 3));
    await _tap(tester, find.text('Cart'));
    expect(find.text('Your cart is empty.'), findsNothing);
    await _tap(tester, find.byTooltip('Increase quantity'));
    expect(find.text('₱2,678'), findsOneWidget);
    await _tap(tester, find.byTooltip('Remove Blush Pink Rose Bouquet'));
    expect(find.text('Your cart is empty.'), findsOneWidget);
    await _tap(tester, find.text('Browse bouquets'));
    await _tap(tester, find.text('Custom'));
    await _tap(tester, find.byTooltip('Add Rose'));
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'For you');
    expect(
      tester.widget<TextField>(find.byType(TextField)).textAlign,
      TextAlign.center,
    );
    await _tap(tester, find.text('Add Custom Bouquet - ₱110'));
    expect(find.textContaining('Rose x 1'), findsOneWidget);
    expect(find.text('₱190'), findsOneWidget);
  });

  testWidgets('customer starts with no seeded flowers', (tester) async {
    await _signIn(tester, 'customer@floraluxe.test');

    expect(find.text('No bouquets yet'), findsOneWidget);
    expect(
      find.text('New bouquets will appear here when the florist adds them.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'successful florist retry leaves no password dialog on the dashboard',
    (tester) async {
      await tester.pumpWidget(const FloraLuxeApp());
      await _tap(tester, find.text('Get Started'));
      await tester.enterText(
        find.byType(TextField).first,
        'admin@floraluxe.test',
      );
      await tester.enterText(find.byType(TextField).last, 'wrong password');
      await _tap(tester, find.text('Log In'));
      expect(find.text('Email or password is incorrect.'), findsOneWidget);
      await _tap(tester, find.text('OK'));

      await tester.enterText(find.byType(TextField).last, 'flora123');
      await _tap(tester, find.text('Log In'));
      expect(find.text('Dashboard'), findsWidgets);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Email or password is incorrect.'), findsNothing);
    },
  );

  testWidgets(
    'invalid credentials and local recovery keep the user signed out',
    (tester) async {
      await tester.pumpWidget(const FloraLuxeApp());
      await _tap(tester, find.text('Get Started'));
      await tester.enterText(
        find.byType(TextField).first,
        'customer@floraluxe.test',
      );
      await tester.enterText(find.byType(TextField).last, 'wrong password');
      await _tap(tester, find.text('Log In'));
      expect(find.text('Email or password is incorrect.'), findsOneWidget);
      await _tap(tester, find.text('OK'));
      await _tap(tester, find.text('Forgot password?'));
      await _tap(tester, find.text('Send reset link'));
      expect(
        find.textContaining('unavailable for local accounts'),
        findsOneWidget,
      );
      expect(find.textContaining('flora123'), findsNothing);
      expect(find.text('Log In'), findsOneWidget);
    },
  );

  testWidgets(
    'florist metrics put icons left and values against the right edge',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await _signIn(tester, 'admin@floraluxe.test');

      for (final icon in [
        Icons.local_florist_outlined,
        Icons.receipt_long_outlined,
        Icons.pending_actions_outlined,
        Icons.trending_up_rounded,
      ]) {
        final card = find.ancestor(
          of: find.byIcon(icon),
          matching: find.byType(Card),
        );
        final leading = find.descendant(of: card, matching: find.byIcon(icon));
        final number = find
            .descendant(of: card, matching: find.byType(Text))
            .first;
        final bounds = tester.getRect(card);
        expect(tester.getCenter(leading).dx, lessThan(bounds.center.dx));
        expect(tester.getTopRight(number).dx, closeTo(bounds.right - 14, 2));
      }
      final report = find.ancestor(
        of: find.text('Total collected'),
        matching: find.byType(Card),
      );
      final values = find.descendant(
        of: report,
        matching: find.textContaining('0'),
      );
      final right = tester.getTopRight(report).dx;
      for (final number in values.evaluate().where(
        (element) => element.widget is Text,
      )) {
        final amount = number.widget as Text;
        if (amount.data == '₱0' || amount.data == '0') {
          expect(
            tester.getTopRight(find.byWidget(amount)).dx,
            closeTo(right - 16, 2),
          );
        }
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sales trend filters the dashboard by preset or custom dates', (
    tester,
  ) async {
    await _signIn(tester, 'admin@floraluxe.test');
    final filter = find.byTooltip('Filter sales trend');
    await _tap(tester, filter);
    await _tap(tester, find.text('30 days').last);
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - 29);
    expect(
      find.text('${reportDate(start)} to ${reportDate(now)}'),
      findsOneWidget,
    );
    await _tap(tester, filter);
    await _tap(tester, find.text('Choose custom dates'));
    expect(find.byType(DateRangePickerDialog), findsOneWidget);
    await _tap(tester, find.text('APPLY'));
    expect(
      find.text('${reportDate(start)} to ${reportDate(now)}'),
      findsOneWidget,
    );
    await _tap(tester, filter);
    await _tap(tester, find.text('All time').last);
    expect(find.text('All time'), findsWidgets);
  });

  testWidgets('florist filters, profile and numeric product modal', (
    tester,
  ) async {
    await _signIn(tester, 'admin@floraluxe.test');
    await _tap(tester, find.text('To prepare'));
    expect(find.byTooltip('Clear filter'), findsOneWidget);
    await _tap(tester, find.byTooltip('Clear filter'));
    await _tap(tester, find.text('Dashboard').last);
    await _tap(tester, find.text('Delivered sales'));
    expect(find.byTooltip('Clear filter'), findsOneWidget);
    await _tap(tester, find.text('Dashboard').last);
    await _tap(tester, find.text('Orders').first);
    expect(find.byTooltip('Clear filter'), findsNothing);
    await _tap(tester, find.byTooltip('My Profile'));
    await _tap(tester, find.text('My profile'));
    await tester.enterText(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          )
          .first,
      'Ana',
    );
    await _tap(tester, find.text('Save profile'));
    await _tap(tester, find.byTooltip('My Profile'));
    expect(find.text('Ana'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Products').last);
    expect(find.text('Load starter catalog'), findsNothing);
    await _tap(tester, find.byTooltip('Add product'));
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Add photo'), findsOneWidget);
    expect(find.text('₱'), findsOneWidget);
    final fields = find.byType(TextField);
    expect(tester.widget<TextField>(fields.at(1)).textAlign, TextAlign.left);
    expect(
      tester.widget<TextField>(fields.at(2)).decoration?.labelText,
      'Stock',
    );
    for (final index in [2, 3]) {
      final field = tester.widget<TextField>(fields.at(index));
      expect(field.textAlign, TextAlign.right);
      expect(field.decoration?.prefixIcon, isNotNull);
    }
    await tester.enterText(fields.first, 'Rose box');
    await tester.enterText(fields.at(2), '4.75');
    await tester.enterText(fields.at(2), '4.75abc');
    await tester.enterText(fields.at(3), '32.50');
    await tester.enterText(fields.at(3), '32.501');
    await _tap(tester, find.text('Save product'));
    expect(find.textContaining('₱32.50'), findsOneWidget);
    expect(find.textContaining('4.75 in stock'), findsWidgets);
    expect(tester.widget<Text>(find.text('₱32.50')).textAlign, TextAlign.right);
    expect(
      tester.widget<Text>(find.text('4.75 in stock').last).textAlign,
      TextAlign.right,
    );
    await _tap(tester, find.text('Dashboard').last);
    await tester.dragUntilVisible(
      find.text('Low stock'),
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Low stock').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Low stock').last);
    await tester.pumpAndSettle();
    expect(find.text('4.75 available'), findsOneWidget);
    final roseRow = find.widgetWithText(ListTile, 'Rose box');
    await _tap(
      tester,
      find.descendant(of: roseRow, matching: find.byTooltip('Decrease stock')),
    );
    expect(find.text('3.75 available'), findsOneWidget);

    // Destroy the app state and load a new instance from saved storage.
    await tester.pumpWidget(const SizedBox.shrink());
    await _signIn(tester, 'admin@floraluxe.test');
    await _tap(tester, find.byTooltip('My Profile'));
    expect(find.text('Ana'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Products').last);
    expect(find.text('Rose box'), findsOneWidget);
    expect(find.textContaining('3.75 in stock'), findsWidgets);
  });

  testWidgets('customer controls open profile and settings logout', (
    tester,
  ) async {
    await _signIn(tester, 'customer@floraluxe.test');

    expect(find.byIcon(Icons.search), findsOneWidget);
    final avatar = tester.getRect(find.byType(CircleAvatar));
    final arrow = tester.getRect(find.byIcon(Icons.keyboard_arrow_down));
    expect(arrow.left - avatar.right, 4);
    await _tap(tester, find.text('Custom'));
    expect(find.text('Custom Bouquet'), findsOneWidget);
    await _customerLogout(tester);
    expect(find.text('Log In'), findsOneWidget);
  });

  testWidgets(
    'florist finds, approves and removes riders without changing login',
    (tester) async {
      await _signIn(tester, 'admin@floraluxe.test');
      await _tap(tester, find.byTooltip('My Profile'));
      await _tap(tester, find.text('Manage Riders'));
      Future<void> search(String email) async {
        await tester.enterText(find.byType(TextField), email);
        await _tap(tester, find.text('Find account'));
      }

      await search('unknown@example.com');
      expect(find.textContaining('No account found'), findsOneWidget);
      await search('admin@floraluxe.test');
      expect(find.textContaining('florist account'), findsOneWidget);
      await search('rider@floraluxe.test');
      expect(find.textContaining('already an approved rider'), findsOneWidget);
      await search(' CUSTOMER@floraluxe.test ');
      await _tap(tester, find.text('Cancel'));
      await search('customer@floraluxe.test');
      await _tap(tester, find.text('Approve rider'));
      expect(find.textContaining('Customer is approved'), findsOneWidget);
      final remove = find.byTooltip(
        'Remove rider access for customer@floraluxe.test',
      );
      await _tap(tester, remove);
      await _tap(tester, find.text('Remove access'));
      expect(remove, findsNothing);
      await search('customer@floraluxe.test');
      await _tap(tester, find.text('Approve rider'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('My Profile'));
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.text('Sign out').last);
      await _enterCredentials(tester, 'customer@floraluxe.test');
      expect(find.text('Rider deliveries'), findsOneWidget);
      expect(find.byTooltip('Manage Riders'), findsNothing);
    },
  );

  for (final approve in [true, false]) {
    testWidgets('rider registration with florist approval = $approve', (
      tester,
    ) async {
      await tester.pumpWidget(const FloraLuxeApp());
      await _tap(tester, find.text('Get Started'));
      await _tap(tester, find.text('Create Account'));
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      const email = 'lina@example.com';
      const values = [
        'Lina Reyes',
        email,
        '09171234567',
        'flora123',
        'flora123',
      ];
      for (var i = 0; i < values.length; i++) {
        await tester.enterText(fields.at(i), values[i]);
      }
      await _tap(tester, find.text('Request rider access'));
      await _tap(tester, find.text('Create'));
      expect(find.textContaining('pending florist approval'), findsOneWidget);
      expect(find.text('Rider deliveries'), findsNothing);
      await _customerLogout(tester);
      await _enterCredentials(tester, 'admin@floraluxe.test');
      await _tap(tester, find.byTooltip('Manage Riders'));
      expect(find.text('Pending rider requests'), findsOneWidget);
      await _tap(
        tester,
        find.byTooltip(approve ? 'Approve $email' : 'Decline $email'),
      );
      await _tap(
        tester,
        find.text(approve ? 'Approve rider' : 'Decline request'),
      );
      expect(find.text('Pending rider requests'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('My Profile'));
      await _tap(tester, find.text('Sign out'));
      await _tap(tester, find.text('Sign out').last);
      await _enterCredentials(tester, email);
      expect(find.text(approve ? 'Rider deliveries' : 'Home'), findsOneWidget);
      expect(find.textContaining('pending florist approval'), findsNothing);
    });
  }

  testWidgets('rider demo account opens delivery module', (tester) async {
    await _signIn(tester, 'rider@floraluxe.test');

    expect(find.text('Rider deliveries'), findsOneWidget);
    expect(find.text('All caught up, Rider'), findsOneWidget);
    await _tap(tester, find.text('Profile'));
    await _tap(tester, find.text('Edit profile'));
    expect(find.byTooltip('Add or update photo'), findsOneWidget);
  });

  testWidgets(
    'registration validates passwords and saves customer contact details',
    (tester) async {
      await tester.pumpWidget(const FloraLuxeApp());
      await _tap(tester, find.text('Get Started'));
      await _tap(tester, find.text('Create Account'));
      final fields = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      expect(fields, findsNWidgets(5));
      await tester.enterText(fields.at(0), 'Lina Reyes');
      await tester.enterText(fields.at(1), 'lina@example.com');
      await tester.enterText(fields.at(2), '0917 123 4567');
      await tester.enterText(fields.at(3), 'flora123');
      await _tap(tester, find.text('Create'));
      expect(find.text('The passwords do not match.'), findsOneWidget);
      await _tap(tester, find.text('OK'));
      await tester.enterText(fields.last, 'flora123');
      await _tap(tester, find.text('Create'));
      await _tap(tester, find.byTooltip('My Profile'));
      await _tap(tester, find.text('My Profile'));
      expect(find.text('Account role'), findsNothing);
      expect(find.text('09171234567'), findsOneWidget);
    },
  );
}

Future<void> _signIn(
  WidgetTester tester,
  String email, {
  FloraLuxeApp app = const FloraLuxeApp(),
}) async {
  await tester.pumpWidget(app);
  await tester.tap(find.text('Get Started'));
  await tester.pumpAndSettle();
  await _enterCredentials(tester, email);
}

Future<void> _enterCredentials(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), 'flora123');
  await tester.ensureVisible(find.text('Log In'));
  await tester.tap(find.text('Log In'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _customerLogout(WidgetTester tester) async {
  await _tap(tester, find.text('Home'));
  await _tap(tester, find.byTooltip('My Profile'));
  expect(find.text('My Profile'), findsOneWidget);
  await _tap(tester, find.text('Log out'));
  await _tap(tester, find.text('Sign out').last);
}

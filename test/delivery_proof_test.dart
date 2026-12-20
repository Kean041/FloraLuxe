import 'dart:io';

import 'package:floraluxe/app_theme.dart';
import 'package:floraluxe/models/flora_models.dart';
import 'package:floraluxe/screens/delivery_proof_dialog.dart';
import 'package:floraluxe/services/shop_photo.dart';
import 'package:floraluxe/widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

void main() {
  FloraOrder order() => FloraOrder(
    id: 'FL-4210',
    customer: 'Customer',
    address: 'Davao City',
    lines: [],
    total: 480,
    deliveryAt: DateTime(2026, 12, 21),
    status: OrderStatus.pickedUp,
  );

  test('shop photos fit the delivery rules and omit camera EXIF', () {
    final original = img.Image(width: 1400, height: 700);
    original.exif.imageIfd.make = 'Test Camera';
    final bytes = prepareShopPhoto(img.encodeJpg(original));
    expect(bytes.take(3), [255, 216, 255]);
    expect(bytes.length, inInclusiveRange(256, 307200));
    final decoded = img.decodeJpg(bytes)!;
    expect(decoded.width, 900);
    expect(decoded.height, 450);
    expect(decoded.exif.imageIfd.make, isNull);
  });

  testWidgets('camera cancellation and failed COD submission allow retry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bytes = File('assets/images/mini.jpg').readAsBytesSync();
    final sources = <ImageSource>[];
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: floraTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => DeliveryProofDialog(
                  order: order(),
                  pickPhoto: (source) async {
                    sources.add(source);
                    return sources.length == 1 ? null : bytes;
                  },
                  onConfirm: (photo) async {
                    expect(photo, bytes);
                    if (++attempts == 1) throw StateError('Offline');
                  },
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Open');
    expect(find.textContaining('collection of'), findsOneWidget);
    await tap('Take a photo');
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tap('Choose photo');
    expect(sources, [ImageSource.camera, ImageSource.gallery]);
    await tap('Confirm delivery');
    expect(find.textContaining('Could not confirm delivery'), findsOneWidget);
    expect(find.text('Change photo'), findsOneWidget);
    await tap('Confirm delivery');
    expect(attempts, 2);
    expect(find.byType(DeliveryProofDialog), findsNothing);
  });

  testWidgets('past deliveries stay readable and proof loads only on demand', (
    tester,
  ) async {
    final completed = order()..status = OrderStatus.delivered;
    Future<void> showCard() => tester.pumpWidget(
      MaterialApp(
        theme: floraTheme(),
        home: Scaffold(body: OrderCard(order: completed)),
      ),
    );
    await showCard();
    expect(find.text('Delivered'), findsOneWidget);
    expect(find.text('View proof of delivery'), findsNothing);
    var reads = 0;
    completed.loadDeliveryProof = () async {
      if (++reads == 1) throw StateError('Offline');
      return File('assets/images/mini.jpg').readAsBytesSync();
    };
    await showCard();
    expect(reads, 0);
    await tester.tap(find.text('View proof of delivery'));
    await tester.pumpAndSettle();
    expect(reads, 1);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });
}

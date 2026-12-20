import 'dart:io';

import 'package:floraluxe/models/flora_models.dart';
import 'package:floraluxe/data/starter_catalog.dart';
import 'package:floraluxe/services/shop_photo.dart';
import 'package:floraluxe/services/sales_report.dart';
import 'package:floraluxe/services/local_florist_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final today = DateTime(2026, 12, 18, 15);
  final product = FlowerProduct(
    id: 'rose',
    name: 'Blush roses',
    category: 'Roses',
    description: '',
    stock: 3.75,
    price: 1250.25,
  );
  FloraOrder makeOrder(int i, {OrderStatus status = OrderStatus.delivered}) =>
      FloraOrder(
        id: 'FL-${1000 + i}',
        customer: 'Customer',
        address: 'Sample address',
        lines: [CartLine(product: product, quantity: 2)],
        total: 2580.5,
        deliveryAt: today,
        deliveredAt: today.subtract(Duration(days: i)),
        status: status,
      );

  test('saved listings keep photos and prices, including after deleting all products', () async {
    SharedPreferences.setMockInitialValues({});
    final store = LocalFloristStore();
    final photo = File('assets/images/mini.jpg').readAsBytesSync();
    await store.save([product.copyWith(photo: photo)]);
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final saved = (await LocalFloristStore().load(initialize: true)).single;
    expect(saved.photo, photo);
    expect(saved.price, product.price);
    expect(saved.id, product.id);
    expect(saved.stock, product.stock);
    await store.save([]);
    await prefs.reload();
    expect(await LocalFloristStore().load(initialize: true), isEmpty);
  });

  test('starter catalog provides at least ten products', () {
    expect(starterCatalog.length, greaterThanOrEqualTo(10));
    expect(
      starterCatalog.where((product) => product.photoAsset != null).length,
      starterCatalog.length,
    );
  });

  test('partial inventory limits cart quantity to complete bouquets', () {
    expect(product.cartLimit, 3);
    expect(product.copyWith(stock: 0.75).cartLimit, 0);
    expect(stockValue(3.14 - 1), 2.14);
  });

  test('listing photo is compressed and retained after a stock adjustment', () {
    final photo = prepareShopPhoto(
      File('assets/images/cover.jpg').readAsBytesSync(),
    );
    expect(photo.length, lessThanOrEqualTo(300 * 1024));
    final listing = FlowerProduct(
      id: 'a',
      name: 'Gift',
      category: 'Other',
      description: '',
      stock: 12,
      price: 25,
      photo: photo,
    );
    expect(listing.copyWith(stock: 11).photo, photo);
  });

  test('report includes completed sales in the selected calendar days', () {
    final report = SalesReport(
      [
        makeOrder(0),
        makeOrder(6),
        makeOrder(7),
        makeOrder(1, status: OrderStatus.ready),
      ],
      SalesPeriod.week,
      today,
    );
    expect(report.gross, 5161);
    expect(report.fees, 160);
    expect(report.average, 2580.5);
    expect(report.customers, 1);
    expect(report.ranking.single.value, 4);
    expect(report.label, '2026-12-12 to 2026-12-18');
  });

  test(
    'custom dates include both endpoints and all sales days beyond seven',
    () {
      final report = SalesReport(
        List.generate(12, makeOrder),
        SalesPeriod.custom,
        today,
        start: DateTime(2026, 12, 8),
        end: DateTime(2026, 12, 17),
      );
      expect(report.delivered.length, 10);
      expect(reportDate(report.delivered.first.salesDate), '2026-12-17');
      expect(reportDate(report.delivered.last.salesDate), '2026-12-08');
    },
  );

  test('empty and multi-page sales reports export to PDF', () async {
    for (final size in [0, 5, 75]) {
      final bytes = await buildSalesPdf(
        SalesReport(List.generate(size, makeOrder), SalesPeriod.all, today),
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      if (const bool.fromEnvironment('PREVIEW_REPORT')) {
        await File('build/sales-$size.pdf').writeAsBytes(bytes);
      }
    }
  });
}

import 'dart:typed_data';

enum AccountRole { customer, admin, rider }

enum OrderStatus { placed, preparing, ready, accepted, pickedUp, delivered }

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
    OrderStatus.placed => 'Pending',
    OrderStatus.preparing => 'Being prepared',
    OrderStatus.ready => 'Ready for pickup',
    OrderStatus.accepted => 'Rider accepted',
    OrderStatus.pickedUp => 'On the way',
    OrderStatus.delivered => 'Delivered',
  };
}

class FlowerProduct {
  FlowerProduct({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.price,
    required this.stock,
    this.photo,
    this.photoAsset,
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final double price;
  final num stock;
  final Uint8List? photo;
  final String? photoAsset;

  // Inventory can be fractional, but customers buy complete bouquets.
  int get available => stock.floor();
  int get cartLimit => available.clamp(0, 99);

  FlowerProduct copyWith({
    String? name,
    String? category,
    String? description,
    double? price,
    num? stock,
    Uint8List? photo,
    String? photoAsset,
  }) {
    return FlowerProduct(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      photo: photo ?? this.photo,
      photoAsset: photoAsset ?? this.photoAsset,
    );
  }
}

class CartLine {
  const CartLine({required this.product, required this.quantity});

  final FlowerProduct product;
  final int quantity;

  double get total => product.price * quantity;
}

class CustomBouquetOptions {
  static const flowerPrices = {'Rose': 60.0, 'Tulip': 45.0, 'Lily': 70.0};

  const CustomBouquetOptions({
    required this.flowers,
    required this.wrapper,
    required this.ribbon,
    required this.size,
    required this.message,
  });

  final Map<String, int> flowers;
  final String wrapper;
  final String ribbon;
  final String size;
  final String message;

  factory CustomBouquetOptions.fromMap(Map<String, dynamic> data) {
    final rawFlowers = data['flowers'];
    if (rawFlowers is! Map) {
      throw const FormatException('Custom bouquet flower list is invalid.');
    }
    final flowers = <String, int>{};
    for (final entry in rawFlowers.entries) {
      final quantity = entry.value;
      if (entry.key is! String ||
          quantity is! num ||
          quantity % 1 != 0 ||
          quantity < 0) {
        throw const FormatException(
          'Custom bouquet flower quantities are invalid.',
        );
      }
      flowers[entry.key as String] = quantity.toInt();
    }

    final wrapper = data['wrapper'];
    final ribbon = data['ribbon'];
    final size = data['size'];
    final message = data['message'];
    if (wrapper is! String ||
        ribbon is! String ||
        size is! String ||
        message is! String) {
      throw const FormatException('Custom bouquet options are invalid.');
    }
    return CustomBouquetOptions(
      flowers: flowers,
      wrapper: wrapper,
      ribbon: ribbon,
      size: size,
      message: message,
    );
  }

  Map<String, dynamic> toMap() => {
    'flowers': flowers,
    'wrapper': wrapper,
    'ribbon': ribbon,
    'size': size,
    'message': message,
  };

  String get description {
    final selection = flowerPrices.keys
        .where((name) => (flowers[name] ?? 0) > 0)
        .map((name) => '$name x ${flowers[name]}')
        .join(', ');
    return '$selection, $wrapper wrapper, $ribbon, $size size'
        '${message.isEmpty ? '' : ', message: $message'}';
  }

  double get displayPrice {
    final flowerTotal = flowers.entries.fold<double>(0, (total, entry) {
      final price = flowerPrices[entry.key];
      if (price == null) {
        throw StateError('Unsupported custom bouquet flower: ${entry.key}');
      }
      return total + price * entry.value;
    });
    final sizePrice = switch (size) {
      'Small' => 0.0,
      'Medium' => 50.0,
      'Large' => 100.0,
      _ => throw StateError('Unsupported custom bouquet size: $size'),
    };
    final wrapperPrice = switch (wrapper) {
      'Kraft' => 0.0,
      'Cellophane' => 30.0,
      _ => throw StateError('Unsupported custom bouquet wrapper: $wrapper'),
    };
    if (!const {'Pink Ribbon', 'White Ribbon', 'No Ribbon'}.contains(ribbon)) {
      throw StateError('Unsupported custom bouquet ribbon: $ribbon');
    }
    return flowerTotal + sizePrice + wrapperPrice;
  }

  static double priceForFlower(String name) {
    final price = flowerPrices[name];
    if (price == null) {
      throw StateError('Unsupported custom bouquet flower: $name');
    }
    return price;
  }
}

enum PaymentMethod {
  cod('Cash on delivery'),
  gcash('GCash');

  const PaymentMethod(this.label);
  final String label;
}

class FloraOrder {
  FloraOrder({
    required this.id,
    required this.customer,
    required this.address,
    required this.lines,
    required this.total,
    required this.deliveryAt,
    this.paymentMethod = PaymentMethod.cod,
    this.documentId,
    this.deliveredAt,
    this.loadDeliveryProof,
    this.riderId,
    this.riderName,
    this.customerId,
    this.status = OrderStatus.placed,
  });

  final String id;
  final PaymentMethod paymentMethod;
  String? get paymentReference =>
      paymentMethod == PaymentMethod.gcash ? 'GC-${documentId ?? id}' : null;
  final String? documentId;
  final String? customerId;
  String? riderId;
  String? riderName;
  final String customer;
  final String address;
  final List<CartLine> lines;
  final double total;
  final DateTime deliveryAt;
  DateTime? deliveredAt;
  // Only fetch a photo when someone opens it. Older orders have no proof.
  Future<Uint8List> Function()? loadDeliveryProof;
  DateTime get salesDate => deliveredAt ?? deliveryAt;
  bool get toPrepare =>
      status == OrderStatus.placed || status == OrderStatus.preparing;
  OrderStatus status;

  // Older orders may already be in delivery without a rider ID.
  bool get needsAssignment =>
      status == OrderStatus.preparing ||
      (riderId == null &&
          (status == OrderStatus.ready || status == OrderStatus.pickedUp));
}

class ProfileDetails {
  const ProfileDetails({
    this.phone = '',
    this.photo,
    this.notifications = true,
  });
  final String phone;
  final Uint8List? photo;
  final bool notifications;
}

typedef SaveProfile = Future<void> Function(
  String name,
  ProfileDetails details,
);

String normalizePhone(String value) => value.replaceAll(RegExp(r'[\s()-]'), '');
bool validMobile(String value) => RegExp(r'^(09|\+639)\d{9}$').hasMatch(value);

class DemoAccount {
  const DemoAccount(
    this.role,
    this.name,
    this.email, {
    this.details = const ProfileDetails(),
    this.riderRequested = false,
  });
  final ProfileDetails details;
  final bool riderRequested;

  final AccountRole role;
  final String name;
  final String email;
}

const demoAccounts = [
  DemoAccount(AccountRole.admin, 'Admin', 'admin@floraluxe.test'),
  DemoAccount(AccountRole.customer, 'Customer', 'customer@floraluxe.test'),
  DemoAccount(AccountRole.rider, 'Rider', 'rider@floraluxe.test'),
];

const deliveryFee = 80.0;
// Keep in sync with the per-order checks in firestore.rules.
const maxCheckoutLines = 4;

class ProductReview {
  const ProductReview(this.productId, this.rating, this.comment);
  final String productId;
  final int rating;
  final String comment;
}

num stockValue(num value) {
  final hundredths = (value * 100).round();
  return hundredths % 100 == 0 ? hundredths ~/ 100 : hundredths / 100;
}

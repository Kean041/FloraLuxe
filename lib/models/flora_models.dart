enum AccountRole { customer, admin, rider }

enum OrderStatus { placed, preparing, ready, pickedUp, delivered }

extension OrderStatusLabel on OrderStatus {
  String get label => switch (this) {
    OrderStatus.placed => 'Order placed',
    OrderStatus.preparing => 'Being prepared',
    OrderStatus.ready => 'Ready for pickup',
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
  });

  final String id;
  final String name;
  final String category;
  final String description;
  final double price;
  final int stock;

  FlowerProduct copyWith({
    String? name,
    String? category,
    String? description,
    double? price,
    int? stock,
  }) {
    return FlowerProduct(
      id: id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      price: price ?? this.price,
      stock: stock ?? this.stock,
    );
  }
}

class CartLine {
  const CartLine({required this.product, required this.quantity});

  final FlowerProduct product;
  final int quantity;

  double get total => product.price * quantity;
}

class FloraOrder {
  FloraOrder({
    required this.id,
    required this.customer,
    required this.address,
    required this.lines,
    required this.total,
    required this.deliveryAt,
    this.documentId,
    this.status = OrderStatus.placed,
  });

  final String id;
  final String? documentId;
  final String customer;
  final String address;
  final List<CartLine> lines;
  final double total;
  final DateTime deliveryAt;
  OrderStatus status;
}

class DemoAccount {
  const DemoAccount(this.role, this.name, this.email);

  final AccountRole role;
  final String name;
  final String email;
}

const demoAccounts = [
  DemoAccount(AccountRole.admin, 'Admin', 'admin@floraluxe.test'),
  DemoAccount(AccountRole.customer, 'Customer', 'customer@floraluxe.test'),
  DemoAccount(AccountRole.rider, 'Rider', 'rider@floraluxe.test'),
];

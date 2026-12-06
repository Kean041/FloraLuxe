import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/flora_models.dart';

class FirebaseAccount {
  const FirebaseAccount({required this.uid, required this.account});

  final String uid;
  final DemoAccount account;
}

class FirebaseCart {
  const FirebaseCart({
    required this.quantities,
    required this.customProducts,
    required this.favorites,
  });

  final Map<String, int> quantities;
  final Map<String, FlowerProduct> customProducts;
  final Set<String> favorites;
}

class FirebaseDataException implements Exception {
  const FirebaseDataException(this.message);

  final String message;

  @override
  String toString() => message;
}

class FirebaseFloraRepository {
  FirebaseFloraRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _auth = auth ?? FirebaseAuth.instance,
      _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Future<FirebaseAccount?> restoreAccount() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return _loadAccount(user);
  }

  Future<FirebaseAccount> signIn(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw const FirebaseDataException(
        'Firebase Authentication returned no user.',
      );
    }
    return _loadAccount(user);
  }

  Future<FirebaseAccount> createAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw const FirebaseDataException(
        'Firebase Authentication returned no user.',
      );
    }
    await user.updateDisplayName(name);
    await _firestore.collection('users').doc(user.uid).set({
      'name': name,
      'email': email,
      'role': AccountRole.customer.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return FirebaseAccount(
      uid: user.uid,
      account: DemoAccount(AccountRole.customer, name, email),
    );
  }

  Future<void> signOut() => _auth.signOut();

  Stream<List<FlowerProduct>> watchProducts() {
    return _firestore
        .collection('products')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((document) => _productFromMap(document.id, document.data()))
              .toList(),
        );
  }

  Stream<List<FloraOrder>> watchOrders({
    required String uid,
    required AccountRole role,
  }) {
    Query<Map<String, dynamic>> query = _firestore.collection('orders');
    if (role == AccountRole.customer) {
      query = query.where('customerId', isEqualTo: uid);
    }
    return query.snapshots().map(
      (snapshot) => snapshot.docs
          .map((document) => _orderFromMap(document.id, document.data()))
          .toList(),
    );
  }

  Future<FirebaseCart> loadCart(String uid) async {
    final document = await _firestore.collection('carts').doc(uid).get();
    return _cartFromDocument(document);
  }

  Stream<FirebaseCart> watchCart(String uid) {
    return _firestore
        .collection('carts')
        .doc(uid)
        .snapshots()
        .map(_cartFromDocument);
  }

  static FirebaseCart _cartFromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    if (!document.exists) {
      return const FirebaseCart(
        quantities: {},
        customProducts: {},
        favorites: {},
      );
    }
    final data = document.data();
    if (data == null) {
      throw const FirebaseDataException('The saved cart is empty or invalid.');
    }

    final rawQuantities = data['items'];
    if (rawQuantities != null && rawQuantities is! Map) {
      throw const FirebaseDataException(
        'The saved cart has an invalid items field.',
      );
    }
    final quantities = <String, int>{};
    if (rawQuantities is Map) {
      for (final entry in rawQuantities.entries) {
        final value = entry.value;
        if (entry.key is! String || value is! num || value < 1) {
          throw const FirebaseDataException(
            'The saved cart contains an invalid quantity.',
          );
        }
        quantities[entry.key as String] = value.toInt();
      }
    }

    final rawCustomProducts = data['customProducts'];
    if (rawCustomProducts != null && rawCustomProducts is! Map) {
      throw const FirebaseDataException(
        'The saved cart has invalid custom products.',
      );
    }
    final customProducts = <String, FlowerProduct>{};
    if (rawCustomProducts is Map) {
      for (final entry in rawCustomProducts.entries) {
        if (entry.key is! String || entry.value is! Map) {
          throw const FirebaseDataException(
            'The saved cart contains an invalid custom product.',
          );
        }
        customProducts[entry.key as String] = _productFromMap(
          entry.key as String,
          Map<String, dynamic>.from(entry.value as Map),
        );
      }
    }
    final rawFavorites = data['favorites'];
    if (rawFavorites != null &&
        (rawFavorites is! List ||
            rawFavorites.any((value) => value is! String))) {
      throw const FirebaseDataException(
        'The saved cart has invalid favorites.',
      );
    }
    return FirebaseCart(
      quantities: quantities,
      customProducts: customProducts,
      favorites: rawFavorites == null
          ? <String>{}
          : Set<String>.from(rawFavorites as List),
    );
  }

  Future<void> saveCart({
    required String uid,
    required Map<String, int> quantities,
    required Map<String, FlowerProduct> customProducts,
    required Set<String> favorites,
  }) {
    return _firestore.collection('carts').doc(uid).set({
      'items': quantities,
      'customProducts': {
        for (final entry in customProducts.entries)
          entry.key: _productToMap(entry.value),
      },
      'favorites': favorites.toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addProduct(FlowerProduct product) {
    return _firestore.collection('products').doc(product.id).set({
      ..._productToMap(product),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<int> seedStarterCatalog(List<FlowerProduct> products) async {
    final collection = _firestore.collection('products');
    final references = [
      for (final product in products) collection.doc(product.id),
    ];
    final existingProducts = await collection.limit(1).get();
    if (existingProducts.docs.isNotEmpty) {
      final existingStarterProducts = await Future.wait(
        references.map((reference) => reference.get()),
      );
      if (existingStarterProducts.every((snapshot) => snapshot.exists)) {
        return 0;
      }
      throw const FirebaseDataException(
        'The catalog already contains products. Starter items were not added.',
      );
    }

    return _firestore.runTransaction((transaction) async {
      final snapshots = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final reference in references) {
        snapshots.add(await transaction.get(reference));
      }
      if (snapshots.every((snapshot) => snapshot.exists)) {
        return 0;
      }
      if (snapshots.any((snapshot) => snapshot.exists)) {
        throw const FirebaseDataException(
          'Some starter products already exist. No products were added.',
        );
      }
      for (var index = 0; index < products.length; index++) {
        transaction.set(references[index], {
          ..._productToMap(products[index]),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      return products.length;
    });
  }

  Future<void> updateProduct(FlowerProduct product) {
    return _firestore.collection('products').doc(product.id).update({
      ..._productToMap(product),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteProduct(String productId) {
    return _firestore.collection('products').doc(productId).delete();
  }

  Future<void> adjustStock(String productId, int change) async {
    final reference = _firestore.collection('products').doc(productId);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        throw const FirebaseDataException(
          'This product no longer exists in the catalog.',
        );
      }
      final data = snapshot.data();
      if (data == null || data['stock'] is! num) {
        throw const FirebaseDataException(
          'This product has an invalid stock value.',
        );
      }
      final stock = (data['stock'] as num).toInt();
      final newStock = (stock + change).clamp(0, 9999);
      transaction.update(reference, {
        'stock': newStock,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> placeOrder({
    required String uid,
    required String customer,
    required List<CartLine> lines,
    required String address,
    required DateTime deliveryAt,
  }) async {
    final orderReference = _firestore.collection('orders').doc();
    final cartReference = _firestore.collection('carts').doc(uid);
    final productReferences = <String, DocumentReference<Map<String, dynamic>>>{
      for (final line in lines)
        if (!line.product.id.startsWith('custom_'))
          line.product.id: _firestore
              .collection('products')
              .doc(line.product.id),
    };

    await _firestore.runTransaction((transaction) async {
      final productSnapshots =
          <String, DocumentSnapshot<Map<String, dynamic>>>{};
      final cartSnapshot = await transaction.get(cartReference);
      for (final entry in productReferences.entries) {
        productSnapshots[entry.key] = await transaction.get(entry.value);
      }

      for (final line in lines) {
        if (line.product.id.startsWith('custom_')) continue;
        final snapshot = productSnapshots[line.product.id]!;
        final data = snapshot.data();
        if (!snapshot.exists || data == null || data['stock'] is! num) {
          throw FirebaseDataException(
            '${line.product.name} is no longer available.',
          );
        }
        if ((data['stock'] as num).toInt() < line.quantity) {
          throw FirebaseDataException(
            'There is not enough stock for ${line.product.name}.',
          );
        }
      }

      for (final line in lines) {
        if (line.product.id.startsWith('custom_')) continue;
        final reference = productReferences[line.product.id]!;
        final stock =
            (productSnapshots[line.product.id]!.data()!['stock'] as num)
                .toInt();
        transaction.update(reference, {
          'stock': stock - line.quantity,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      final orderNumber =
          'FL-${orderReference.id.substring(0, 8).toUpperCase()}';
      transaction.set(orderReference, {
        'id': orderNumber,
        'customerId': uid,
        'customer': customer,
        'address': address,
        'lines': [
          for (final line in lines)
            {
              'productId': line.product.id,
              'name': line.product.name,
              'category': line.product.category,
              'description': line.product.description,
              'price': line.product.price,
              'stock': line.product.stock,
              'quantity': line.quantity,
            },
        ],
        'total': lines.fold<double>(80, (total, line) => total + line.total),
        'deliveryAt': Timestamp.fromDate(deliveryAt),
        'status': OrderStatus.placed.name,
        'createdAt': FieldValue.serverTimestamp(),
      });
      final existingFavorites = cartSnapshot.data()?['favorites'];
      if (existingFavorites != null && existingFavorites is! List) {
        throw const FirebaseDataException(
          'The saved cart has invalid favorites.',
        );
      }
      transaction.set(cartReference, {
        'items': <String, int>{},
        'customProducts': <String, Map<String, dynamic>>{},
        'favorites': existingFavorites ?? <String>[],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateOrderStatus(String documentId, OrderStatus status) {
    return _firestore.collection('orders').doc(documentId).update({
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<FirebaseAccount> _loadAccount(User user) async {
    final reference = _firestore.collection('users').doc(user.uid);
    final document = await reference.get();
    if (!document.exists) {
      final email = user.email;
      if (email == null || email.isEmpty) {
        throw const FirebaseDataException(
          'Your Firebase account does not have an email address.',
        );
      }
      final name = user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : email.split('@').first;
      await reference.set({
        'name': name,
        'email': email,
        'role': AccountRole.customer.name,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return FirebaseAccount(
        uid: user.uid,
        account: DemoAccount(AccountRole.customer, name, email),
      );
    }

    final data = document.data();
    if (data == null) {
      throw const FirebaseDataException('Your user profile is empty.');
    }
    final roleName = data['role'];
    final role = AccountRole.values.where((value) => value.name == roleName);
    if (role.isEmpty) {
      throw const FirebaseDataException(
        'Your profile has no valid role. Ask an administrator to check it.',
      );
    }
    final email = data['email'];
    final name = data['name'];
    if (email is! String || name is! String) {
      throw const FirebaseDataException(
        'Your Firebase profile is missing its name or email.',
      );
    }
    return FirebaseAccount(
      uid: user.uid,
      account: DemoAccount(role.first, name, email),
    );
  }

  static FlowerProduct _productFromMap(String id, Map<String, dynamic> data) {
    final price = data['price'];
    final stock = data['stock'];
    if (data['name'] is! String ||
        data['category'] is! String ||
        data['description'] is! String ||
        price is! num ||
        stock is! num) {
      throw FirebaseDataException('Product $id has invalid fields.');
    }
    return FlowerProduct(
      id: id,
      name: data['name'] as String,
      category: data['category'] as String,
      description: data['description'] as String,
      price: price.toDouble(),
      stock: stock.toInt(),
    );
  }

  static FloraOrder _orderFromMap(
    String documentId,
    Map<String, dynamic> data,
  ) {
    final rawLines = data['lines'];
    if (data['id'] is! String ||
        data['customer'] is! String ||
        data['address'] is! String ||
        data['total'] is! num ||
        rawLines is! List) {
      throw FirebaseDataException('Order $documentId has invalid fields.');
    }
    final lines = <CartLine>[];
    for (final rawLine in rawLines) {
      if (rawLine is! Map) {
        throw FirebaseDataException('Order $documentId has an invalid item.');
      }
      final line = Map<String, dynamic>.from(rawLine);
      final price = line['price'];
      final stock = line['stock'];
      final quantity = line['quantity'];
      if (line['productId'] is! String ||
          line['name'] is! String ||
          line['category'] is! String ||
          line['description'] is! String ||
          price is! num ||
          stock is! num ||
          quantity is! num) {
        throw FirebaseDataException('Order $documentId has an invalid item.');
      }
      lines.add(
        CartLine(
          product: FlowerProduct(
            id: line['productId'] as String,
            name: line['name'] as String,
            category: line['category'] as String,
            description: line['description'] as String,
            price: price.toDouble(),
            stock: stock.toInt(),
          ),
          quantity: quantity.toInt(),
        ),
      );
    }
    final statusName = data['status'];
    final status = OrderStatus.values.where(
      (value) => value.name == statusName,
    );
    if (status.isEmpty) {
      throw FirebaseDataException('Order $documentId has an invalid status.');
    }
    final deliveryAt = data['deliveryAt'];
    final date = switch (deliveryAt) {
      Timestamp value => value.toDate(),
      DateTime value => value,
      _ => throw FirebaseDataException(
        'Order $documentId has an invalid delivery date.',
      ),
    };
    return FloraOrder(
      id: data['id'] as String,
      documentId: documentId,
      customer: data['customer'] as String,
      address: data['address'] as String,
      lines: lines,
      total: (data['total'] as num).toDouble(),
      deliveryAt: date,
      status: status.first,
    );
  }

  static Map<String, dynamic> _productToMap(FlowerProduct product) => {
    'name': product.name,
    'category': product.category,
    'description': product.description,
    'price': product.price,
    'stock': product.stock,
  };
}

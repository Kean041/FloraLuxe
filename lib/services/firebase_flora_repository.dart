import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:firebase_auth/firebase_auth.dart';

import '../models/flora_models.dart';
import 'shop_photo.dart';

class FirebaseAccount {
  const FirebaseAccount({required this.uid, required this.account});

  final String uid;
  final DemoAccount account;
}

class FirebaseCart {
  const FirebaseCart({
    required this.quantities,
    required this.customProducts,
    required this.customizations,
    required this.favorites,
  });

  final Map<String, int> quantities;
  final Map<String, FlowerProduct> customProducts;
  final Map<String, CustomBouquetOptions> customizations;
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
    required String phone,
    required bool requestRider,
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
      'phone': phone,
      if (requestRider) 'riderRequested': true,
      'email': email,
      'role': AccountRole.customer.name,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return FirebaseAccount(
      uid: user.uid,
      account: DemoAccount(
        AccountRole.customer,
        name,
        email,
        details: ProfileDetails(phone: phone),
        riderRequested: requestRider,
      ),
    );
  }

  Future<void> resetPassword(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  Future<List<FirebaseAccount>> riders() async {
    final result = await _firestore
        .collection('users')
        .where('role', isEqualTo: AccountRole.rider.name)
        .get(const GetOptions(source: Source.server));
    return result.docs.map(_readProfile).toList();
  }

  Future<List<FirebaseAccount>> riderRequests() async {
    final result = await _firestore
        .collection('users')
        .where('riderRequested', isEqualTo: true)
        .get(const GetOptions(source: Source.server));
    return result.docs
        .map(_readProfile)
        .where((a) => a.account.role == AccountRole.customer)
        .toList();
  }

  Future<FirebaseAccount?> findByEmail(String email) async {
    final result = await _firestore
        .collection('users')
        .where('email', isEqualTo: email)
        .limit(2)
        .get(const GetOptions(source: Source.server));
    if (result.docs.length > 1) {
      throw const FirebaseDataException(
        'More than one profile matches this email. Check the accounts before approving.',
      );
    }
    return result.docs.isEmpty ? null : _readProfile(result.docs.single);
  }

  Future<void> changeRiderAccess(
    FirebaseAccount target, {
    required bool decline,
  }) async {
    final role = target.account.role;
    if ((decline &&
            (!target.account.riderRequested || role != AccountRole.customer)) ||
        role == AccountRole.admin ||
        target.uid == _auth.currentUser?.uid) {
      throw const FirebaseDataException(
        'Florist accounts cannot be changed here.',
      );
    }
    final ref = _firestore.collection('users').doc(target.uid);
    final removing = role == AccountRole.rider;
    Timestamp? lastAssignment;
    if (removing) {
      const server = GetOptions(source: Source.server);
      lastAssignment =
          (await ref.get(server)).data()?['lastAssignmentAt'] as Timestamp?;
      final orders = await _firestore
          .collection('orders')
          .where('riderId', isEqualTo: target.uid)
          .get(server);
      if (orders.docs.any(
        (d) => d.data()['status'] != OrderStatus.delivered.name,
      )) {
        throw const FirebaseDataException(
          'This rider still has active deliveries. Finish them before removing access.',
        );
      }
    }
    await _firestore.runTransaction((tx) async {
      final data = (await tx.get(ref)).data();
      if (data == null ||
          data['email'] != target.account.email ||
          data['role'] != role.name ||
          (data['riderRequested'] == true) != target.account.riderRequested ||
          (removing && data['lastAssignmentAt'] != lastAssignment)) {
        throw const FirebaseDataException(
          'The account or its assignments changed. Refresh and try again.',
        );
      }
      tx.update(ref, {
        'riderRequested': FieldValue.delete(),
        'role': removing || decline
            ? AccountRole.customer.name
            : AccountRole.rider.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Stream<List<ProductReview>> watchReviews(String id) => _firestore
      .collection('reviews')
      .where('productId', isEqualTo: id)
      .snapshots()
      .map(
        (snapshot) => snapshot.docs.map((doc) {
          final data = doc.data();
          return ProductReview(
            id,
            data['rating'] as int,
            data['comment'] as String,
          );
        }).toList(),
      );

  Future<void> saveReview(String orderId, int index, ProductReview review) =>
      _firestore.collection('reviews').doc('${orderId}_$index').set({
        'orderId': orderId,
        'line': index,
        'productId': review.productId,
        'rating': review.rating,
        'comment': review.comment,
      });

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
    if (role == AccountRole.rider) {
      query = query.where('riderId', isEqualTo: uid);
    }
    return query.snapshots().map(
      (snapshot) =>
          (snapshot.docs.toList()..sort((a, b) {
                int time(Map<String, dynamic> data) =>
                    (data['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                    0;
                return time(b.data()).compareTo(time(a.data()));
              }))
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
        customizations: {},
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
    final rawCustomizations = data['customizations'];
    if (rawCustomizations != null && rawCustomizations is! Map) {
      throw const FirebaseDataException(
        'The saved cart has invalid customizations.',
      );
    }
    final customizations = <String, CustomBouquetOptions>{};
    if (rawCustomizations is Map) {
      for (final entry in rawCustomizations.entries) {
        if (entry.key is! String || entry.value is! Map) {
          throw const FirebaseDataException(
            'The saved cart contains invalid customizations.',
          );
        }
        try {
          customizations[entry.key as String] = CustomBouquetOptions.fromMap(
            Map<String, dynamic>.from(entry.value as Map),
          );
        } on FormatException catch (error) {
          throw FirebaseDataException(error.message);
        }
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
      customizations: customizations,
      favorites: rawFavorites == null
          ? <String>{}
          : Set<String>.from(rawFavorites as List),
    );
  }

  Future<void> saveCart({
    required String uid,
    required Map<String, int> quantities,
    required Map<String, FlowerProduct> customProducts,
    required Map<String, CustomBouquetOptions> customizations,
    required Set<String> favorites,
  }) {
    return _firestore.collection('carts').doc(uid).set({
      'items': quantities,
      'customProducts': {
        for (final entry in customProducts.entries)
          entry.key: _productToMap(entry.value),
      },
      'customizations': {
        for (final entry in customizations.entries)
          entry.key: entry.value.toMap(),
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

  Future<void> updateDisplayName(
    String uid,
    String name,
    ProfileDetails? details,
  ) => _firestore.collection('users').doc(uid).update({
    'name': name,
    if (details != null) ...{
      'phone': details.phone,
      'notifications': details.notifications,
      if (details.photo != null) 'photo': Blob(details.photo!),
    },
    'updatedAt': FieldValue.serverTimestamp(),
  });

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
      final stock = data['stock'] as num;
      final newStock = stockValue((stock + change).clamp(0, 9999));
      transaction.update(reference, {
        'stock': newStock,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> placeOrder({
    required List<CartLine> lines,
    required String address,
    required DateTime deliveryAt,
    required PaymentMethod paymentMethod,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const FirebaseDataException('Sign in again to place an order.');
    }
    final cartRef = _firestore.collection('carts').doc(uid);
    final profileRef = _firestore.collection('users').doc(uid);
    final orderRef = _firestore.collection('orders').doc();
    const changed = FirebaseDataException(
      'Your cart changed. Go back and review the items before placing your order.',
    );
    if (lines.isEmpty || lines.length > maxCheckoutLines) throw changed;

    // Re-read everything on each Firestore retry. No writes until every
    // listing and the saved cart agree with the checkout the customer saw.
    await _firestore.runTransaction<void>((tx) async {
      final profile = (await tx.get(profileRef)).data();
      if (profile == null ||
          profile['role'] != 'customer' ||
          profile['name'] is! String) {
        throw const FirebaseDataException(
          'Sign in with a customer account to place an order.',
        );
      }
      final cart = _cartFromDocument(await tx.get(cartRef));
      final quantities = {
        for (final line in lines) line.product.id: line.quantity,
      };
      if (quantities.length != lines.length ||
          !mapEquals(quantities, cart.quantities)) {
        throw changed;
      }
      final items = <Map<String, dynamic>>[];
      final sales =
          <DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>{};
      var cents = (deliveryFee * 100).round();
      for (final line in lines) {
        final p = line.product;
        final qty = line.quantity;
        if (qty < 1 || qty > 99) throw changed;
        final options = cart.customizations[p.id];
        if (options != null) {
          if (!p.id.startsWith('custom_') ||
              !cart.customProducts.containsKey(p.id) ||
              qty != 1 ||
              p.price != options.displayPrice ||
              p.description != options.description) {
            throw changed;
          }
          items.add({
            'productId': p.id,
            'name': 'Custom Bouquet',
            'category': 'Custom',
            'stock': 1,
            'description': options.description,
            'options': options.toMap(),
            'quantity': 1,
            'price': options.displayPrice,
          });
        } else {
          if (cart.customProducts.containsKey(p.id)) throw changed;
          final ref = _firestore.collection('products').doc(p.id);
          final data = (await tx.get(ref)).data();
          if (data == null) {
            throw FirebaseDataException(
              '${p.name} is no longer available. Remove it from your cart.',
            );
          }
          final product = _productFromMap(p.id, data);
          if (product.price != p.price ||
              product.name != p.name ||
              product.category != p.category ||
              product.description != p.description ||
              product.price <= 0) {
            throw changed;
          }
          if (product.stock < qty) {
            throw FirebaseDataException(
              'Not enough stock for ${p.name}. Update your cart.',
            );
          }
          sales[ref] = {
            'stock': stockValue(product.stock - qty),
            'saleLine': items.length,
            'updatedAt': FieldValue.serverTimestamp(),
          };
          items.add({
            'productId': p.id,
            'name': product.name,
            'category': product.category,
            'description': product.description,
            'stock': product.stock,
            'price': product.price,
            'quantity': qty,
          });
        }
        cents += (p.price * 100).round() * qty;
      }
      for (final sale in sales.entries) {
        tx.update(sale.key, sale.value);
      }
      tx.set(orderRef, {
        'id': 'FL-${orderRef.id.substring(0, 8).toUpperCase()}',
        'customerId': uid,
        'customer': profile['name'],
        'address': address.trim(),
        'deliveryAt': Timestamp.fromDate(deliveryAt),
        'paymentMethod': paymentMethod.name,
        'status': OrderStatus.placed.name,
        'createdAt': FieldValue.serverTimestamp(),
        'lines': items,
        'total': cents / 100,
      });
      tx.update(cartRef, {
        'items': <String, int>{},
        'customProducts': <String, dynamic>{},
        'customizations': <String, dynamic>{},
        'lastOrderId': orderRef.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> updateOrderStatus(
    String documentId,
    OrderStatus status, {
    String? riderId,
    String? riderName,
  }) {
    if (status == OrderStatus.delivered) {
      throw const FirebaseDataException('A delivery photo is required.');
    }
    final order = _firestore.collection('orders').doc(documentId);
    final changes = <String, dynamic>{
      'status': status.name,
      'riderId': ?riderId,
      'riderName': ?riderName,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (riderId == null) return order.update(changes);
    // A concurrent removal must see the assignment, or the assignment must fail.
    final batch = _firestore.batch();
    batch.update(order, changes);
    batch.update(_firestore.collection('users').doc(riderId), {
      'lastAssignmentAt': FieldValue.serverTimestamp(),
    });
    return batch.commit();
  }

  Future<void> confirmDelivery(String documentId, Uint8List photo) async {
    if (photo.isEmpty || photo.length > maxShopPhotoBytes) {
      throw const FirebaseDataException('Choose a different delivery photo.');
    }
    final order = _firestore.collection('orders').doc(documentId);
    // A transaction requires the server to confirm the handoff. Do not
    // optimistically show a delivered order while the photo is still offline.
    await _firestore.runTransaction((tx) async {
      final data = (await tx.get(order)).data();
      if (data == null ||
          data['status'] != OrderStatus.pickedUp.name ||
          data['riderId'] != _auth.currentUser?.uid) {
        throw const FirebaseDataException(
          'This delivery has changed. Close this window and check your orders.',
        );
      }
      tx.set(order.collection('proof').doc('delivery'), {'photo': Blob(photo)});
      tx.update(order, {
        'status': OrderStatus.delivered.name,
        'hasDeliveryProof': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<Uint8List> _loadDeliveryProof(String documentId) async {
    final proof = await _firestore
        .doc('orders/$documentId/proof/delivery')
        .get(const GetOptions(source: Source.server));
    final photo = proof.data()?['photo'];
    if (photo is! Blob) {
      throw const FirebaseDataException('The delivery photo is unavailable.');
    }
    return photo.bytes;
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

    return _readProfile(document);
  }

  static FirebaseAccount _readProfile(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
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
      uid: document.id,
      account: DemoAccount(
        role.first,
        name,
        email,
        riderRequested: data['riderRequested'] == true,
        details: ProfileDetails(
          phone: data['phone'] as String? ?? '',
          photo: (data['photo'] as Blob?)?.bytes,
          notifications: data['notifications'] as bool? ?? true,
        ),
      ),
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
      stock: stockValue(stock),
      photo: (data['photo'] as Blob?)?.bytes,
      photoAsset: data['photoAsset'] is String
          ? data['photoAsset'] as String
          : null,
    );
  }

  FloraOrder _orderFromMap(String documentId, Map<String, dynamic> data) {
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
      if (line['options'] is Map) {
        final options = CustomBouquetOptions.fromMap(
          Map<String, dynamic>.from(line['options'] as Map),
        );
        line.addAll({
          'name': 'Custom Bouquet',
          'category': 'Custom',
          'description': options.description,
        });
      }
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
            stock: stockValue(stock),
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
      paymentMethod: data['paymentMethod'] == 'gcash'
          ? PaymentMethod.gcash
          : PaymentMethod.cod,
      customerId: data['customerId'] as String?,
      riderId: data['riderId'] as String?,
      riderName: data['riderName'] as String?,
      customer: data['customer'] as String,
      address: data['address'] as String,
      lines: lines,
      total: (data['total'] as num).toDouble(),
      deliveryAt: date,
      deliveredAt: status.first == OrderStatus.delivered
          ? (data['updatedAt'] as Timestamp?)?.toDate()
          : null,
      loadDeliveryProof:
          status.first == OrderStatus.delivered &&
              data['hasDeliveryProof'] == true
          ? () => _loadDeliveryProof(documentId)
          : null,
      status: status.first,
    );
  }

  static Map<String, dynamic> _productToMap(FlowerProduct product) => {
    'name': product.name,
    'category': product.category,
    'description': product.description,
    'price': product.price,
    'stock': product.stock,
    'photo': product.photo == null ? null : Blob(product.photo!),
    'photoAsset': product.photoAsset,
  };
}

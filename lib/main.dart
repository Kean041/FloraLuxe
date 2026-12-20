import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'firebase_options.dart';
import 'models/flora_models.dart';
import 'screens/admin_screens.dart';
import 'screens/delivery_proof_dialog.dart';
import 'screens/manage_riders.dart';
import 'screens/product_editor.dart';
import 'screens/customer_screens.dart';
import 'screens/login_screen.dart';
import 'screens/rider_screens.dart';
import 'screens/splash_screen.dart';
import 'services/local_florist_store.dart';
import 'services/firebase_flora_repository.dart';
import 'services/shop_photo.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const FloraLuxeApp(firebaseEnabled: true));
}

class FloraLuxeApp extends StatefulWidget {
  const FloraLuxeApp({
    super.key,
    this.firebaseEnabled = false,
    this.pickDeliveryPhoto = pickShopPhoto,
  });

  final bool firebaseEnabled;
  final ShopPhotoPicker pickDeliveryPhoto;

  @override
  State<FloraLuxeApp> createState() => _FloraLuxeAppState();
}

class _FloraLuxeAppState extends State<FloraLuxeApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  AccountRole? _role;
  ProfileDetails _details = const ProfileDetails();
  String _name = '';
  String _email = '';
  String? _uid;
  bool _showLogin = false;
  FirebaseFloraRepository? _firebase;
  StreamSubscription<List<FlowerProduct>>? _productsSubscription;
  StreamSubscription<List<FloraOrder>>? _ordersSubscription;
  StreamSubscription<FirebaseCart>? _cartSubscription;
  bool _cartError = false;
  bool _cartLoaded = false;
  bool _cartLoadFailed = false;
  int _pendingWrites = 0;
  Future<void> _cartWriteQueue = Future<void>.value();
  String? _localEmail;
  final _localCarts = <String, FirebaseCart>{};
  final _localShop = LocalFloristStore();
  Future<void> _catalogWrites = Future.value();
  final _demoOrders = <FloraOrder>[];
  final _demoReviews = <String, ProductReview>{};
  // In the running shop, Firebase authenticates every role, including florists.
  late final List<DemoAccount> _accounts = widget.firebaseEnabled
      ? []
      : List.of(demoAccounts);
  late final Map<String, String> _passwords = {
    for (final account in _accounts) account.email: 'flora123',
  };
  final List<FlowerProduct> _products = [];
  final Map<String, FlowerProduct> _customProducts = {};
  final Map<String, CustomBouquetOptions> _customizations = {};
  final List<FloraOrder> _orders = [];
  final Map<String, int> _cart = {};
  final Set<String> _favorites = {};
  int _nextOrder = 1001;

  @override
  void initState() {
    super.initState();
    if (widget.firebaseEnabled) {
      _initializeFirebase();
    }
  }

  Future<void> _initializeFirebase() async {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    if (!mounted) return;
    _firebase = FirebaseFloraRepository();
    await _restoreFirebaseSession();
  }

  @override
  void dispose() {
    unawaited(_productsSubscription?.cancel());
    unawaited(_ordersSubscription?.cancel());
    unawaited(_cartSubscription?.cancel());
    super.dispose();
  }

  Future<void> _restoreFirebaseSession() async {
    try {
      final account = await _firebase!.restoreAccount();
      if (account != null && mounted && _role == null) {
        await _activateFirebaseAccount(account);
      }
    } on FirebaseAuthException catch (error) {
      _reportFirebaseError(error);
    } on FirebaseException catch (error) {
      _reportFirebaseError(error);
    } on FirebaseDataException catch (error) {
      _reportFirebaseError(error);
    }
  }

  Future<void> _activateFirebaseAccount(FirebaseAccount account) async {
    _cancelDataSubscriptions();
    _demoOrders
      ..clear()
      ..addAll(_orders);
    setState(() {
      _uid = account.uid;
      _cartError = false;
      _cartLoaded = false;
      _cartLoadFailed = false;
      _role = account.account.role;
      _name = account.account.name;
      _details = account.account.details;
      _email = account.account.email;
      _showLogin = true;
      _products.clear();
      _orders.clear();
      _cart.clear();
      _customProducts.clear();
      _customizations.clear();
      _favorites.clear();
    });

    _productsSubscription = _firebase!.watchProducts().listen(
      (products) {
        if (mounted && _uid == account.uid) {
          setState(() {
            _products
              ..clear()
              ..addAll(products);
          });
        }
      },
      onError: (Object error, StackTrace stackTrace) =>
          _reportFirebaseError(error),
    );
    _ordersSubscription = _firebase!
        .watchOrders(uid: account.uid, role: account.account.role)
        .listen(
          (orders) {
            if (mounted && _uid == account.uid) {
              setState(() {
                _orders
                  ..clear()
                  ..addAll(orders);
              });
            }
          },
          onError: (Object error, StackTrace stackTrace) =>
              _reportFirebaseError(error),
        );
    if (account.account.role != AccountRole.customer) return;
    if (account.account.riderRequested) _showPendingRequest();
    _cartSubscription = _firebase!
        .watchCart(account.uid)
        .listen(
          (cart) {
            if (mounted && _uid == account.uid && _pendingWrites == 0) {
              setState(() {
                _cartLoaded = true;
                _cart
                  ..clear()
                  ..addAll(cart.quantities);
                _customProducts
                  ..clear()
                  ..addAll(cart.customProducts);
                _customizations
                  ..clear()
                  ..addAll(cart.customizations);
                _favorites
                  ..clear()
                  ..addAll(cart.favorites);
              });
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!mounted || _uid != account.uid) return;
            setState(() => _cartLoadFailed = true);
            _reportFirebaseError(error);
          },
        );
  }

  void _cancelDataSubscriptions() {
    unawaited(_productsSubscription?.cancel());
    unawaited(_ordersSubscription?.cancel());
    unawaited(_cartSubscription?.cancel());
    _productsSubscription = null;
    _ordersSubscription = null;
    _cartSubscription = null;
  }

  String _firebaseErrorMessage(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' => 'Email or password is incorrect.',
        'email-already-in-use' => 'An account already uses that email.',
        'weak-password' => 'Choose a stronger password.',
        'invalid-email' => 'Enter a valid email address.',
        _ => error.message ?? 'Firebase Authentication failed (${error.code}).',
      };
    }
    if (error is FirebaseDataException) return error.message;
    if (error is FirebaseException) {
      return error.message ?? 'Firebase request failed (${error.code}).';
    }
    return error.toString();
  }

  void _reportFirebaseError(Object error) {
    if (!mounted) return;
    final message = _firebaseErrorMessage(error);
    _messengerKey.currentState?.showSnackBar(SnackBar(content: Text(message)));
  }

  void _reportOnFailure(Future<void> operation) {
    operation.catchError((Object error, StackTrace stackTrace) {
      _reportFirebaseError(error);
    });
  }

  void _persistCart() {
    final uid = _uid;
    if (uid == null) return;
    final quantities = Map<String, int>.of(_cart);
    final customProducts = Map<String, FlowerProduct>.of(_customProducts);
    final customizations = Map<String, CustomBouquetOptions>.of(
      _customizations,
    );
    final favorites = Set<String>.of(_favorites);
    _pendingWrites++;
    _cartWriteQueue = _cartWriteQueue.then((_) async {
      try {
        await _firebase!.saveCart(
          uid: uid,
          quantities: quantities,
          customProducts: customProducts,
          customizations: customizations,
          favorites: favorites,
        );
        _cartError = false;
      } catch (error) {
        _cartError = true;
        _reportFirebaseError(error);
      } finally {
        _pendingWrites--;
      }
    });
  }

  Future<void> _signIn(DemoAccount account) async {
    final florist = account.role == AccountRole.admin;
    late final List<FlowerProduct> catalog;
    String? savedName;
    try {
      await _catalogWrites;
      catalog = await _localShop.load(initialize: florist);
      if (florist) savedName = await _localShop.loadName();
    } catch (_) {
      throw StateError('Could not open the saved catalog. Please try again.');
    }
    if (!mounted || _role != null) return;
    _products
      ..clear()
      ..addAll(catalog);
    final saved = _localCarts[account.email];
    setState(() {
      _localEmail = account.email;
      if (saved != null) {
        _cart.addAll(saved.quantities);
        _customProducts.addAll(saved.customProducts);
        _customizations.addAll(saved.customizations);
        _favorites.addAll(saved.favorites);
      }
      _role = account.role;
      _name = savedName ?? account.name;
      _details = account.details;
      _email = account.email;
      _showLogin = true;
    });
    if (account.riderRequested) _showPendingRequest();
  }

  void _showPendingRequest() {
    _messengerKey.currentState?.showSnackBar(
      const SnackBar(content: Text('Rider request pending florist approval.')),
    );
  }

  Future<String?> _signInWithCredentials(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    final localMatches = _accounts.where(
      (account) => account.email == normalizedEmail,
    );
    if (localMatches.isNotEmpty) {
      if (_passwords[normalizedEmail] != password) {
        return 'Email or password is incorrect.';
      }
      try {
        await _signIn(localMatches.first);
        return null;
      } on StateError catch (error) {
        return error.message;
      }
    }
    if (_firebase == null) {
      return 'Sign-in is unavailable. Please try again.';
    }
    try {
      final account = await _firebase!.signIn(normalizedEmail, password);
      if (mounted) {
        await _activateFirebaseAccount(account);
      }
      return null;
    } on FirebaseException catch (error) {
      return _role == null ? _firebaseErrorMessage(error) : null;
    } on FirebaseDataException catch (error) {
      return _role == null ? error.message : null;
    }
  }

  Future<void> _createAccount(
    String name,
    String email,
    String password,
    String phone,
    bool requestRider,
  ) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (_accounts.any((account) => account.email == normalizedEmail)) {
      throw StateError('An account already uses that email.');
    }
    if (_firebase != null) {
      final account = await _firebase!.createAccount(
        name: name,
        email: normalizedEmail,
        phone: phone,
        requestRider: requestRider,
        password: password,
      );
      if (mounted) {
        await _activateFirebaseAccount(account);
      }
      return;
    }
    if (widget.firebaseEnabled) {
      throw StateError(
        'Account registration is unavailable. Please try again.',
      );
    }
    final account = DemoAccount(
      AccountRole.customer,
      name,
      normalizedEmail,
      details: ProfileDetails(phone: phone),
      riderRequested: requestRider,
    );
    setState(() {
      _accounts.add(account);
      _passwords[normalizedEmail] = password;
    });
    await _signIn(account);
  }

  Future<void> _renameProfile(String name, [ProfileDetails? details]) async {
    final updated = details ?? _details;
    final uid = _uid;
    if (uid != null) {
      await _firebase!.updateDisplayName(uid, name, details);
    } else {
      if (_role == AccountRole.admin) await _localShop.saveName(name);
      final index = _accounts.indexWhere((a) => a.email == _email);
      if (index >= 0) {
        _accounts[index] = DemoAccount(
          _role!,
          name,
          _email,
          details: updated,
          riderRequested: _accounts[index].riderRequested,
        );
      }
    }
    if (mounted && uid == _uid) {
      setState(() {
        _name = name;
        _details = updated;
      });
    }
  }

  // Serialize rapid stock taps and commit only after durable storage succeeds.
  Future<void> _changeCatalog(void Function(List<FlowerProduct>) change) {
    final email = _localEmail;
    final result = _catalogWrites.then((_) async {
      if (!mounted || email == null || email != _localEmail || _uid != null) {
        return;
      }
      final next = List.of(_products);
      change(next);
      try {
        await _localShop.save(next);
      } catch (_) {
        throw const FirebaseDataException(
          'Could not save the catalog. Check available storage and try again.',
        );
      }
      if (mounted && email == _localEmail && _uid == null) {
        setState(() {
          _products
            ..clear()
            ..addAll(next);
        });
      }
    });
    _catalogWrites = result.catchError((Object _) {});
    return result;
  }

  void _adjustStock(FlowerProduct product, int amount) {
    final index = _products.indexWhere((item) => item.id == product.id);
    if (index < 0) return;
    if (_uid != null) {
      _reportOnFailure(_firebase!.adjustStock(product.id, amount));
      return;
    }
    _reportOnFailure(
      _changeCatalog((products) {
        final i = products.indexWhere((item) => item.id == product.id);
        if (i < 0) return;
        final stock = (products[i].stock + amount).clamp(0, 9999);
        products[i] = products[i].copyWith(stock: stockValue(stock));
      }),
    );
  }

  void _addToCart(FlowerProduct product) {
    if ((_cart[product.id] ?? 0) >= product.cartLimit) {
      return;
    }
    setState(
      () => _cart.update(product.id, (count) => count + 1, ifAbsent: () => 1),
    );
    _persistCart();
  }

  void _toggleFavorite(FlowerProduct product) {
    setState(() {
      if (!_favorites.add(product.id)) _favorites.remove(product.id);
    });
    _persistCart();
  }

  void _updateCartQuantity(String productId, int quantity) {
    setState(() {
      if (quantity <= 0) {
        _cart.remove(productId);
        _customProducts.remove(productId);
        _customizations.remove(productId);
      } else if (_customProducts.containsKey(productId)) {
        _cart[productId] = 1;
      } else {
        final index = _products.indexWhere((item) => item.id == productId);
        if (index < 0 || _products[index].stock < 1) {
          _cart.remove(productId);
        } else {
          _cart[productId] = quantity.clamp(1, _products[index].cartLimit);
        }
      }
    });
    _persistCart();
  }

  void _addCustomBouquet(CustomBouquetOptions options) {
    final product = FlowerProduct(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: 'Custom Bouquet',
      category: 'Custom',
      description: options.description,
      price: options.displayPrice,
      stock: 1,
    );
    setState(() {
      _customProducts[product.id] = product;
      _customizations[product.id] = options;
      _cart[product.id] = 1;
    });
    _persistCart();
  }

  Future<void> _placeOrder(
    List<CartLine> lines,
    String address,
    DateTime deliveryAt,
    PaymentMethod paymentMethod,
  ) async {
    final uid = _uid;
    if (lines.isEmpty ||
        lines.length > maxCheckoutLines ||
        lines.length != _cart.length ||
        lines.any((line) {
          final current =
              _customProducts[line.product.id] ??
              _products.where((p) => p.id == line.product.id).firstOrNull;
          return current == null ||
              current.name != line.product.name ||
              current.description != line.product.description ||
              current.price != line.product.price ||
              current.stock < line.quantity ||
              line.quantity > 99 ||
              _cart[line.product.id] != line.quantity;
        })) {
      throw const FirebaseDataException(
        'Cart or stock changed. Go back and review your items.',
      );
    }
    if (uid != null) {
      try {
        await _cartWriteQueue.timeout(const Duration(seconds: 15));
      } on TimeoutException {
        throw const FirebaseDataException(
          'Cart sync is taking too long. Check your connection and try again.',
        );
      }
      if (_cartError || uid != _uid) {
        throw const FirebaseDataException(
          'Cart could not sync. Update it and try again.',
        );
      }
      await _firebase!.placeOrder(
        lines: lines,
        address: address,
        deliveryAt: deliveryAt,
        paymentMethod: paymentMethod,
      );
      // The cart listener receives the committed empty cart and any subsequent
      // edits from another device. Never overwrite those edits after checkout.
      return;
    }
    if (lines.any((line) => !_customProducts.containsKey(line.product.id))) {
      await _changeCatalog((products) {
        for (final line in lines) {
          final index = products.indexWhere(
            (product) => product.id == line.product.id,
          );
          if (index >= 0) {
            final product = products[index];
            products[index] = product.copyWith(
              stock: stockValue(product.stock - line.quantity),
            );
          }
        }
      });
      if (!mounted || _localEmail == null) return;
    }
    setState(() {
      _orders.insert(
        0,
        FloraOrder(
          id: 'FL-${_nextOrder++}',
          customer: _name,
          customerId: _localEmail,
          address: address,
          lines: List.unmodifiable(lines),
          total: lines.fold(deliveryFee, (total, line) => total + line.total),
          deliveryAt: deliveryAt,
          paymentMethod: paymentMethod,
        ),
      );
      _customProducts.clear();
      _customizations.clear();
      _cart.clear();
    });
  }

  void _signOut() {
    final wasFirebaseSignedIn = _uid != null;
    _cancelDataSubscriptions();
    setState(() {
      _role = null;
      _name = '';
      _email = '';
      _uid = null;
      _showLogin = true;
      if (wasFirebaseSignedIn) {
        _products.clear();
        _orders
          ..clear()
          ..addAll(_demoOrders);
      } else if (_localEmail != null) {
        _localCarts[_localEmail!] = FirebaseCart(
          quantities: Map.of(_cart),
          customProducts: Map.of(_customProducts),
          customizations: Map.of(_customizations),
          favorites: Set.of(_favorites),
        );
      }
      _localEmail = null;
      _cart.clear();
      _customProducts.clear();
      _customizations.clear();
      _favorites.clear();
    });
    if (wasFirebaseSignedIn) _reportOnFailure(_signOutFirebase());
  }

  Future<void> _signOutFirebase() async {
    await _cartWriteQueue;
    await _firebase!.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final Widget home;
    if (_role == null && !_showLogin) {
      home = SplashScreen(
        key: const ValueKey('splash'),
        onGetStarted: () => setState(() => _showLogin = true),
      );
    } else if (_role == null) {
      home = LoginScreen(
        key: const ValueKey('login'),
        onReset: (email) async {
          if (_accounts.any((a) => a.email == email)) {
            return 'Password reset is unavailable for local accounts.';
          }
          if (_firebase == null) {
            return 'Password reset requires a Firebase account.';
          }
          if (!email.contains('@')) return 'Enter your account email.';
          try {
            await _firebase!.resetPassword(email);
            return 'If the account exists, check your inbox for a reset link.';
          } on FirebaseAuthException catch (e) {
            return _firebaseErrorMessage(e);
          }
        },
        onSignIn: _signInWithCredentials,
        onCreateAccount: _createAccount,
      );
    } else if (_role == AccountRole.customer && _uid != null && !_cartLoaded) {
      home = Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!_cartLoadFailed) const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                _cartLoadFailed
                    ? 'Unable to load your cart. Sign in again.'
                    : 'Loading your cart…',
              ),
              TextButton(onPressed: _signOut, child: const Text('Sign out')),
            ],
          ),
        ),
      );
    } else {
      home = switch (_role!) {
        AccountRole.customer => CustomerShell(
          key: const ValueKey('customer'),
          name: _name,
          email: _email,
          details: _details,
          onSave: _renameProfile,
          products: _products,
          cartProducts: [..._products, ..._customProducts.values],
          quantities: Map.of(_cart),
          orders: _uid != null
              ? _orders
              : _orders.where((o) => o.customerId == _localEmail).toList(),
          reviews: _uid != null ? _firebase!.watchReviews : _watchDemoReviews,
          onReview: _saveReview,
          favorites: _favorites,
          onFavorite: _toggleFavorite,
          onAddToCart: _addToCart,
          onCartQuantityChanged: _updateCartQuantity,
          onAddCustomBouquet: _addCustomBouquet,
          onPlaceOrder: _placeOrder,
          onSignOut: _signOut,
        ),
        AccountRole.admin => AdminShell(
          key: const ValueKey('admin'),
          products: _products,
          orders: _orders,
          onAddProduct: (context) => _showProductEditor(context),
          onEditProduct: (context, product) =>
              _showProductEditor(context, product),
          onDeleteProduct: _deleteProduct,
          onAdjustStock: _adjustStock,
          onAdvanceOrder: _advanceAdminOrder,
          onManageRiders: _manageRiders,
          name: _name,
          email: _email,
          onRename: _renameProfile,
          accountId: _uid ?? _email,
          onSignOut: _signOut,
        ),
        AccountRole.rider => RiderShell(
          key: const ValueKey('rider'),
          name: _name,
          email: _email,
          details: _details,
          onSave: _renameProfile,
          orders: _uid != null
              ? _orders
              : _orders.where((order) => order.riderId == _email).toList(),
          onAdvanceOrder: _advanceRiderOrder,
          onSignOut: _signOut,
        ),
      };
    }

    return MaterialApp(
      title: 'FloraLuxe',
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      theme: floraTheme(),
      home: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: floraCream,
          systemNavigationBarColor: floraCream,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: home,
        ),
      ),
    );
  }

  Stream<List<ProductReview>> _watchDemoReviews(String id) => Stream.value(
    _demoReviews.values.where((review) => review.productId == id).toList(),
  );

  Future<void> _saveReview(
    FloraOrder order,
    int index,
    ProductReview review,
  ) async {
    if (_uid != null) {
      await _firebase!.saveReview(order.documentId!, index, review);
    } else {
      _demoReviews['${order.id}_$index'] = review;
    }
  }

  Future<List<FirebaseAccount>> _riders() async {
    if (_uid != null) return _firebase!.riders();
    return [
      for (final a in _accounts)
        if (a.role == AccountRole.rider)
          FirebaseAccount(uid: a.email, account: a),
    ];
  }

  void _manageRiders(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ManageRidersPage(
          loadRiders: _riders,
          loadRequests: () async {
            if (_uid != null) return _firebase!.riderRequests();
            return [
              for (final a in _accounts)
                if (a.riderRequested && a.role == AccountRole.customer)
                  FirebaseAccount(uid: a.email, account: a),
            ];
          },
          findAccount: (email) async {
            if (_uid != null) return _firebase!.findByEmail(email);
            final account = _accounts
                .where((a) => a.email == email)
                .firstOrNull;
            return account == null
                ? null
                : FirebaseAccount(uid: email, account: account);
          },
          changeAccess: (target, {required decline}) async {
            if (_role != AccountRole.admin ||
                target.account.role == AccountRole.admin) {
              throw const FirebaseDataException(
                'Only the florist can manage rider access.',
              );
            }
            if (_uid != null) {
              return _firebase!.changeRiderAccess(target, decline: decline);
            }
            if (_orders.any(
              (o) =>
                  o.riderId == target.uid && o.status != OrderStatus.delivered,
            )) {
              throw const FirebaseDataException(
                'This rider still has active deliveries. Finish them before removing access.',
              );
            }
            final a = target.account;
            final index = _accounts.indexOf(a);
            _accounts[index] = DemoAccount(
              decline || a.role == AccountRole.rider
                  ? AccountRole.customer
                  : AccountRole.rider,
              a.name,
              a.email,
              details: a.details,
            );
          },
        ),
      ),
    );
  }

  Future<void> _advanceAdminOrder(
    BuildContext context,
    FloraOrder order,
  ) async {
    if (order.status == OrderStatus.placed) {
      _updateOrderStatus(order, OrderStatus.preparing);
    } else if (order.needsAssignment) {
      final uid = _uid;
      try {
        final riders = await _riders();
        if (!context.mounted || uid != _uid) return;
        final selected = await showDialog<FirebaseAccount>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Assign a rider'),
            scrollable: true,
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (riders.isEmpty)
                  const Text(
                    'Approve a rider in Manage Riders before dispatch.',
                  ),
                for (final rider in riders)
                  ListTile(
                    leading: const Icon(Icons.delivery_dining),
                    title: Text(rider.account.name),
                    subtitle: Text(rider.account.email),
                    onTap: () => Navigator.pop(context, rider),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
        );
        if (selected == null || !mounted || uid != _uid) return;
        _updateOrderStatus(
          order,
          order.status == OrderStatus.pickedUp
              ? OrderStatus.pickedUp
              : OrderStatus.ready,
          riderId: selected.uid,
          riderName: selected.account.name,
        );
      } catch (e) {
        _reportFirebaseError(e);
      }
    }
  }

  void _advanceRiderOrder(BuildContext context, FloraOrder order) {
    if (order.status == OrderStatus.ready) {
      _updateOrderStatus(order, OrderStatus.accepted);
    } else if (order.status == OrderStatus.accepted) {
      _updateOrderStatus(order, OrderStatus.pickedUp);
    } else if (order.status == OrderStatus.pickedUp) {
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => DeliveryProofDialog(
          order: order,
          pickPhoto: widget.pickDeliveryPhoto,
          onConfirm: (photo) => _confirmDelivery(order, photo),
        ),
      );
    }
  }

  Future<void> _confirmDelivery(FloraOrder order, Uint8List photo) async {
    if (_role != AccountRole.rider ||
        order.riderId != (_uid ?? _localEmail) ||
        order.status != OrderStatus.pickedUp ||
        photo.isEmpty) {
      throw const FirebaseDataException(
        'Check your assigned delivery and photo.',
      );
    }
    if (_uid != null) {
      await _firebase!.confirmDelivery(order.documentId!, photo);
    } else {
      setState(() {
        order.status = OrderStatus.delivered;
        order.deliveredAt = DateTime.now();
        order.loadDeliveryProof = () async => photo;
      });
    }
    if (mounted) {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            'Delivery confirmed for #${order.id}. Photo saved in History.',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  void _updateOrderStatus(
    FloraOrder order,
    OrderStatus status, {
    String? riderId,
    String? riderName,
  }) {
    if (_uid == null) {
      setState(() {
        order.status = status;
        order.riderId ??= riderId;
        order.riderName ??= riderName;
      });
      return;
    }
    final documentId = order.documentId;
    if (documentId == null) {
      _reportFirebaseError(
        const FirebaseDataException('The order has no Firestore document ID.'),
      );
      return;
    }
    _reportOnFailure(
      _firebase!.updateOrderStatus(
        documentId,
        status,
        riderId: riderId,
        riderName: riderName,
      ),
    );
  }

  void _deleteProduct(FlowerProduct product) {
    if (_uid != null) {
      _reportOnFailure(_firebase!.deleteProduct(product.id));
      return;
    }
    _reportOnFailure(
      _changeCatalog(
        (products) => products.removeWhere((item) => item.id == product.id),
      ),
    );
  }

  void _showProductEditor(BuildContext context, [FlowerProduct? product]) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProductEditorDialog(
        product: product,
        onSave: (value) async {
          if (_uid != null) {
            if (product == null) {
              await _firebase!.addProduct(value);
            } else {
              await _firebase!.updateProduct(value);
            }
            return;
          }
          await _changeCatalog((products) {
            if (product == null) {
              products.insert(0, value);
            } else {
              final index = products.indexWhere((p) => p.id == value.id);
              products[index] = value;
            }
          });
        },
      ),
    );
  }
}

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_theme.dart';
import 'firebase_options.dart';
import 'models/flora_models.dart';
import 'screens/admin_screens.dart';
import 'screens/customer_screens.dart';
import 'screens/login_screen.dart';
import 'screens/rider_screens.dart';
import 'screens/splash_screen.dart';
import 'data/starter_catalog.dart';
import 'services/firebase_flora_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const FloraLuxeApp(firebaseEnabled: true));
}

class FloraLuxeApp extends StatefulWidget {
  const FloraLuxeApp({super.key, this.firebaseEnabled = false});

  final bool firebaseEnabled;

  @override
  State<FloraLuxeApp> createState() => _FloraLuxeAppState();
}

class _FloraLuxeAppState extends State<FloraLuxeApp> {
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  AccountRole? _role;
  String _name = '';
  String? _loginError;
  String? _uid;
  bool _showLogin = false;
  FirebaseFloraRepository? _firebase;
  StreamSubscription<List<FlowerProduct>>? _productsSubscription;
  StreamSubscription<List<FloraOrder>>? _ordersSubscription;
  StreamSubscription<FirebaseCart>? _cartSubscription;
  Future<void> _cartWriteQueue = Future<void>.value();
  final List<DemoAccount> _accounts = List.of(demoAccounts);
  final Map<String, String> _passwords = {
    for (final account in demoAccounts) account.email: 'flora123',
  };
  final List<FlowerProduct> _products = [];
  final Map<String, FlowerProduct> _customProducts = {};
  final List<FloraOrder> _orders = [];
  final Map<String, int> _cart = {};
  final Set<String> _favorites = {};
  int _nextOrder = 1001;

  @override
  void initState() {
    super.initState();
    if (widget.firebaseEnabled) {
      _firebase = FirebaseFloraRepository();
      _restoreFirebaseSession();
    }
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
      if (account != null && mounted) {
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
    setState(() {
      _uid = account.uid;
      _role = account.account.role;
      _name = account.account.name;
      _showLogin = true;
      _loginError = null;
      _products.clear();
      _orders.clear();
      _cart.clear();
      _customProducts.clear();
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
    _cartSubscription = _firebase!.watchCart(account.uid).listen(
      (cart) {
        if (mounted && _uid == account.uid) {
          setState(() {
            _cart
              ..clear()
              ..addAll(cart.quantities);
            _customProducts
              ..clear()
              ..addAll(cart.customProducts);
            _favorites
              ..clear()
              ..addAll(cart.favorites);
          });
        }
      },
      onError: (Object error, StackTrace stackTrace) =>
          _reportFirebaseError(error),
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
    if (_role == null) {
      setState(() => _loginError = message);
      return;
    }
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
    final favorites = Set<String>.of(_favorites);
    _cartWriteQueue = _cartWriteQueue.then((_) async {
      try {
        await _firebase!.saveCart(
          uid: uid,
          quantities: quantities,
          customProducts: customProducts,
          favorites: favorites,
        );
      } on FirebaseException catch (error) {
        _reportFirebaseError(error);
      } on FirebaseDataException catch (error) {
        _reportFirebaseError(error);
      }
    });
  }

  void _signIn(DemoAccount account) {
    setState(() {
      _role = account.role;
      _name = account.name;
      _showLogin = true;
      _loginError = null;
    });
  }

  Future<void> _signInWithCredentials(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    final localMatches = _accounts.where(
      (account) => account.email == normalizedEmail,
    );
    if (localMatches.isNotEmpty) {
      if (_passwords[normalizedEmail] == password) {
        _signIn(localMatches.first);
      } else {
        setState(() => _loginError = 'Email or password is incorrect.');
      }
      return;
    }
    if (_firebase == null) {
      setState(
        () => _loginError =
            'Firebase is not configured. Use a demo account to continue.',
      );
      return;
    }
    try {
      final account = await _firebase!.signIn(normalizedEmail, password);
      if (mounted) {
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

  Future<void> _createAccount(
    String name,
    String email,
    String password,
  ) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (_accounts.any((account) => account.email == normalizedEmail)) {
      throw StateError('An account already uses that email.');
    }
    if (_firebase != null) {
      final account = await _firebase!.createAccount(
        name: name,
        email: normalizedEmail,
        password: password,
      );
      if (mounted) {
        await _activateFirebaseAccount(account);
      }
      return;
    }
    final account = DemoAccount(AccountRole.customer, name, normalizedEmail);
    setState(() {
      _accounts.add(account);
      _passwords[normalizedEmail] = password;
      _role = account.role;
      _name = account.name;
      _showLogin = true;
      _loginError = null;
    });
  }

  void _addProduct(FlowerProduct product) {
    if (_uid != null) {
      _reportOnFailure(_firebase!.addProduct(product));
      return;
    }
    setState(() => _products.insert(0, product));
  }

  void _updateProduct(FlowerProduct updated) {
    if (_uid != null) {
      _reportOnFailure(_firebase!.updateProduct(updated));
      return;
    }
    final index = _products.indexWhere((product) => product.id == updated.id);
    if (index >= 0) {
      setState(() => _products[index] = updated);
    }
  }

  void _adjustStock(FlowerProduct product, int amount) {
    final index = _products.indexWhere((item) => item.id == product.id);
    if (index < 0) return;
    if (_uid != null) {
      _reportOnFailure(_firebase!.adjustStock(product.id, amount));
      return;
    }
    final stock = (_products[index].stock + amount).clamp(0, 9999);
    _updateProduct(_products[index].copyWith(stock: stock));
  }

  void _addToCart(FlowerProduct product) {
    if (product.stock < 1 || (_cart[product.id] ?? 0) >= product.stock) {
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
      } else if (_customProducts.containsKey(productId)) {
        _cart[productId] = 1;
      } else {
        final index = _products.indexWhere((item) => item.id == productId);
        if (index < 0 || _products[index].stock < 1) {
          _cart.remove(productId);
        } else {
          _cart[productId] = quantity.clamp(1, _products[index].stock);
        }
      }
    });
    _persistCart();
  }

  void _addCustomBouquet(String description, double price) {
    final product = FlowerProduct(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      name: 'Custom Bouquet',
      category: 'Custom',
      description: description,
      price: price,
      stock: 1,
    );
    setState(() {
      _customProducts[product.id] = product;
      _cart[product.id] = 1;
    });
    _persistCart();
  }

  Future<void> _placeOrder(
    List<CartLine> lines,
    String address,
    DateTime deliveryAt,
  ) async {
    final uid = _uid;
    if (uid != null) {
      await _cartWriteQueue;
      await _firebase!.placeOrder(
        uid: uid,
        customer: _name,
        lines: lines,
        address: address,
        deliveryAt: deliveryAt,
      );
      if (mounted) {
        setState(() {
          _customProducts.clear();
          _cart.clear();
        });
      }
      return;
    }
    setState(() {
      _orders.insert(
        0,
        FloraOrder(
          id: 'FL-${_nextOrder++}',
          customer: _name,
          address: address,
          lines: List.unmodifiable(lines),
          total: lines.fold(80.0, (total, line) => total + line.total),
          deliveryAt: deliveryAt,
        ),
      );
      for (final line in lines) {
        final index = _products.indexWhere(
          (product) => product.id == line.product.id,
        );
        if (index >= 0) {
          final product = _products[index];
          _products[index] = product.copyWith(
            stock: (product.stock - line.quantity).clamp(0, 9999),
          );
        }
      }
      _customProducts.clear();
      _cart.clear();
    });
  }

  void _signOut() {
    final wasFirebaseSignedIn = _uid != null;
    _cancelDataSubscriptions();
    setState(() {
      _role = null;
      _name = '';
      _uid = null;
      _showLogin = true;
      _loginError = null;
      if (wasFirebaseSignedIn) {
        _products.clear();
        _orders.clear();
        _cart.clear();
        _customProducts.clear();
        _favorites.clear();
      }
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
        error: _loginError,
        onDemoSignIn: _signIn,
        onSignIn: _signInWithCredentials,
        onCreateAccount: _createAccount,
      );
    } else {
      home = switch (_role!) {
        AccountRole.customer => CustomerShell(
          key: const ValueKey('customer'),
          name: _name,
          products: _products,
          cartProducts: [..._products, ..._customProducts.values],
          quantities: Map.of(_cart),
          orders: _orders,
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
          onSeedCatalog: _seedStarterCatalog,
          onSignOut: _signOut,
        ),
        AccountRole.rider => RiderShell(
          key: const ValueKey('rider'),
          name: _name,
          orders: _orders,
          onAdvanceOrder: _advanceRiderOrder,
          onSignOut: _signOut,
        ),
      };
    }

    return MaterialApp(
      title: 'FloraLuxe',
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: floraCream,
        colorScheme: ColorScheme.fromSeed(
          brightness: Brightness.dark,
          seedColor: floraRose,
          primary: floraRose,
          secondary: floraRose,
          surface: floraPlumLight,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: floraCream,
          foregroundColor: floraInk,
          elevation: 0,
          centerTitle: false,
          systemOverlayStyle: SystemUiOverlayStyle.light,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: floraPlumLight,
          indicatorColor: floraRosePale,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            return TextStyle(
              color: states.contains(WidgetState.selected)
                  ? floraRose
                  : floraMuted,
              fontSize: 10,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            return IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? floraRose
                  : floraMuted,
            );
          }),
        ),
        textTheme: const TextTheme(
          headlineSmall: TextStyle(
            color: floraInk,
            fontFamily: 'Georgia',
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
          titleLarge: TextStyle(
            color: floraInk,
            fontFamily: 'Georgia',
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
          bodyMedium: TextStyle(color: floraInk, fontSize: 14),
        ),
        inputDecorationTheme: InputDecorationTheme(
          labelStyle: const TextStyle(color: floraMuted),
          hintStyle: const TextStyle(color: floraMuted),
          filled: true,
          fillColor: floraPlumLight,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 11,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: floraBorder),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: floraBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: floraRose, width: 1.4),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: floraRosePale,
            foregroundColor: floraInk,
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: floraRose),
        ),
      ),
      home: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: floraCream,
          systemNavigationBarColor: floraCream,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: home,
        ),
      ),
    );
  }

  void _advanceAdminOrder(FloraOrder order) {
    if (order.status == OrderStatus.placed) {
      _updateOrderStatus(order, OrderStatus.preparing);
    } else if (order.status == OrderStatus.preparing) {
      _updateOrderStatus(order, OrderStatus.ready);
    }
  }

  void _advanceRiderOrder(FloraOrder order) {
    if (order.status == OrderStatus.ready) {
      _updateOrderStatus(order, OrderStatus.pickedUp);
    } else if (order.status == OrderStatus.pickedUp) {
      _updateOrderStatus(order, OrderStatus.delivered);
    }
  }

  void _updateOrderStatus(FloraOrder order, OrderStatus status) {
    if (_uid == null) {
      setState(() => order.status = status);
      return;
    }
    final documentId = order.documentId;
    if (documentId == null) {
      _reportFirebaseError(
        const FirebaseDataException('The order has no Firestore document ID.'),
      );
      return;
    }
    _reportOnFailure(_firebase!.updateOrderStatus(documentId, status));
  }

  void _deleteProduct(FlowerProduct product) {
    if (_uid != null) {
      _reportOnFailure(_firebase!.deleteProduct(product.id));
      return;
    }
    setState(() => _products.removeWhere((item) => item.id == product.id));
  }

  Future<void> _seedStarterCatalog(BuildContext context) async {
    if (_uid == null) {
      _messengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text(
            'Sign in with your Firebase Admin account to add cloud products.',
          ),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Load starter catalog?'),
        content: const Text(
          'This adds eight sample bouquets with example prices and stock. '
          'Replace these values with your shop’s actual details.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Add examples'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final added = await _firebase!.seedStarterCatalog(starterCatalog);
      if (!mounted) return;
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(
            added == 0
                ? 'Starter catalog is already loaded.'
                : 'Added $added starter products. Update the example prices and stock for your shop.',
          ),
        ),
      );
    } on FirebaseAuthException catch (error) {
      _reportFirebaseError(error);
    } on FirebaseException catch (error) {
      _reportFirebaseError(error);
    } on FirebaseDataException catch (error) {
      _reportFirebaseError(error);
    }
  }

  void _showProductEditor(BuildContext context, [FlowerProduct? product]) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: floraCream,
      builder: (context) => ProductEditorSheet(
        product: product,
        onSave: (name, category, description, price, stock) {
          if (product == null) {
            _addProduct(
              FlowerProduct(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                name: name,
                category: category,
                description: description,
                price: price,
                stock: stock,
              ),
            );
          } else {
            _updateProduct(
              product.copyWith(
                name: name,
                category: category,
                description: description,
                price: price,
                stock: stock,
              ),
            );
          }
        },
      ),
    );
  }
}

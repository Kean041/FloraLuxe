import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../services/firebase_flora_repository.dart';
import '../widgets/common_widgets.dart';

typedef ReviewSubmit = Future<void> Function(FloraOrder, int, ProductReview);

class CustomerShell extends StatefulWidget {
  const CustomerShell({
    required this.reviews,
    required this.onReview,
    required this.name,
    required this.email,
    required this.details,
    required this.onSave,
    required this.products,
    required this.cartProducts,
    required this.quantities,
    required this.orders,
    required this.favorites,
    required this.onFavorite,
    required this.onAddToCart,
    required this.onCartQuantityChanged,
    required this.onAddCustomBouquet,
    required this.onPlaceOrder,
    required this.onSignOut,
    super.key,
  });

  final Stream<List<ProductReview>> Function(String) reviews;
  final ReviewSubmit onReview;
  final String name, email;
  final ProfileDetails details;
  final SaveProfile onSave;
  final List<FlowerProduct> products;
  final List<FlowerProduct> cartProducts;
  final Map<String, int> quantities;
  final List<FloraOrder> orders;
  final Set<String> favorites;
  final ValueChanged<FlowerProduct> onFavorite;
  final ValueChanged<FlowerProduct> onAddToCart;
  final void Function(String productId, int quantity) onCartQuantityChanged;
  final ValueChanged<CustomBouquetOptions> onAddCustomBouquet;
  final Future<void> Function(
    List<CartLine> lines,
    String address,
    DateTime deliveryAt,
    PaymentMethod paymentMethod,
  )
  onPlaceOrder;
  final VoidCallback onSignOut;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _tab = 0;
  final _search = TextEditingController();
  String _category = 'All';
  bool _saved = false;
  bool _placing = false;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _add(FlowerProduct product) {
    widget.onAddToCart(product);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          persist: false,
          content: Text('${product.name} added to cart'),
          action: SnackBarAction(
            label: 'View cart',
            onPressed: () {
              if (mounted) _selectTab(2);
            },
          ),
        ),
      );
  }

  FlowerProduct? _selectedProduct;
  List<CartLine> _checkoutLines = const [];
  bool _isCheckingOut = false;
  _CheckoutDraft? _draft;

  void _openProduct(FlowerProduct product) {
    setState(() {
      _tab = 0;
      _selectedProduct = product;
    });
  }

  void _startCheckout(List<CartLine> lines) {
    setState(() {
      _checkoutLines = List.unmodifiable(lines);
      _draft ??= _CheckoutDraft(widget.name, widget.details.phone);
      _selectedProduct = null;
      _isCheckingOut = true;
    });
  }

  Future<void> _placeOrder(
    List<CartLine> lines,
    String address,
    DateTime deliveryAt,
    PaymentMethod paymentMethod,
  ) async {
    if (_placing) return;
    setState(() => _placing = true);
    try {
      await widget.onPlaceOrder(lines, address, deliveryAt, paymentMethod);
    } finally {
      if (mounted) setState(() => _placing = false);
    }
    if (!mounted) return;
    setState(() {
      _checkoutLines = const [];
      _draft = null;
      _isCheckingOut = false;
      _selectedProduct = null;
      _tab = 3;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order placed. Track your delivery here.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.quantities.values.fold<int>(0, (a, b) => a + b);
    final selected = widget.products
        .where((p) => p.id == _selectedProduct?.id)
        .firstOrNull;
    final pages = [
      Builder(builder: _shopPage),
      _CustomizePage(
        onAddCustomBouquet: (options) {
          widget.onAddCustomBouquet(options);
          _selectTab(2);
        },
      ),
      CartPage(
        products: widget.cartProducts,
        quantities: widget.quantities,
        onQuantityChanged: widget.onCartQuantityChanged,
        onCheckout: _startCheckout,
        onBrowse: () => _selectTab(0),
      ),
      _CustomerOrdersPage(orders: widget.orders, onReview: widget.onReview),
    ];
    final detail = selected != null && !_isCheckingOut;
    final content = _isCheckingOut
        ? _CheckoutPage(
            key: const ValueKey('checkout'),
            lines: _checkoutLines,
            draft: _draft!,
            onBack: () => _selectTab(2),
            onPlaceOrder: _placeOrder,
          )
        : detail
        ? _ProductDetailsPage(
            key: ValueKey(selected.id),
            product: selected,
            isFavorite: widget.favorites.contains(selected.id),
            onFavorite: () => widget.onFavorite(selected),
            inCart: widget.quantities[selected.id] ?? 0,
            reviews: widget.reviews(selected.id),
            onAddToCart: () {
              _selectTab(0);
              _add(selected);
            },
            onBack: () => _selectTab(0),
          )
        : pages[_tab];
    return PopScope(
      canPop: !_isCheckingOut && !detail && _tab == 0,
      onPopInvokedWithResult: (popped, result) {
        if (!popped && !_placing) _selectTab(_isCheckingOut ? 2 : 0);
      },
      child: Scaffold(
        body: SafeArea(
          bottom: _isCheckingOut,
          child: ShopFrame(
            maxWidth: _tab == 0 && !detail ? 1120 : 680,
            child: AbsorbPointer(
              absorbing: _placing,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.018, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(detail ? 'detail-${selected.id}' : 'tab-$_tab'),
                  child: content,
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: _isCheckingOut
            ? null
            : NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: _selectTab,
                animationDuration: const Duration(milliseconds: 260),
                destinations: [
                  const NavigationDestination(
                    icon: FloraNavIcon('🏠'),
                    label: 'Home',
                  ),
                  const NavigationDestination(
                    icon: FloraNavIcon('💐'),
                    label: 'Custom',
                  ),
                  NavigationDestination(
                    key: const ValueKey('customer-nav-cart'),
                    icon: Badge.count(
                      count: count,
                      isLabelVisible: count > 0,
                      backgroundColor: floraRose,
                      textColor: floraPlum,
                      child: const FloraNavIcon('🛒'),
                    ),
                    label: 'Cart',
                  ),
                  const NavigationDestination(
                    icon: FloraNavIcon('📦'),
                    label: 'Orders',
                  ),
                ],
              ),
      ),
    );
  }

  void _toggleSaved() => setState(() {
    _saved = !_saved;
    _category = 'All';
    _search.clear();
  });
  void _searchChanged(String value) => setState(() {});
  void _filter(String value) => setState(() => _category = value);
  void _resetFilters() => setState(() {
    _saved = false;
    _category = 'All';
    _search.clear();
  });

  void _selectTab(int index) {
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      _tab = index;
      _selectedProduct = null;
      _isCheckingOut = false;
    });
  }

  Widget _shopPage(BuildContext context) {
    final data = widget;
    final search = _search;
    final query = search.text.trim().toLowerCase();
    final categories = {'All', for (final p in data.products) p.category};
    final category = categories.contains(_category) ? _category : 'All';
    final products = data.products
        .where(
          (p) =>
              (!_saved || data.favorites.contains(p.id)) &&
              (category == 'All' || p.category == category) &&
              '${p.name} ${p.category} ${p.description}'.toLowerCase().contains(
                query,
              ),
        )
        .toList();
    const inset = EdgeInsets.symmetric(horizontal: 18);
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Opacity(
            opacity: .055,
            child: Image.asset(
              'assets/images/custom.jpg',
              cacheWidth: 900,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [floraPlum.withValues(alpha: .92), floraPlum],
              ),
            ),
          ),
        ),
        CustomScrollView(
          key: const PageStorageKey('catalog'),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: inset,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Spacer(),
                        IconButton(
                          tooltip: 'Favorites',
                          isSelected: _saved,
                          onPressed: _toggleSaved,
                          icon: Icon(
                            _saved ? Icons.favorite : Icons.favorite_border,
                            color: floraRose,
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'My Profile',
                          position: PopupMenuPosition.under,
                          color: floraPlumLight,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          elevation: 12,
                          onSelected: (value) {
                            if (value == 'logout') {
                              confirmSignOut(context, data.onSignOut);
                            } else if (value == 'profile') {
                              showDialog<void>(
                                context: context,
                                builder: (_) => ProfileDialog(
                                  name: data.name,
                                  email: data.email,
                                  details: data.details,
                                  onSave: data.onSave,
                                ),
                              );
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'profile',
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person_outline,
                                    color: floraRose,
                                    size: 20,
                                  ),
                                  SizedBox(width: 10),
                                  Text('My Profile'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'logout',
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.logout,
                                    color: Color(0xFFFFC58F),
                                    size: 20,
                                  ),
                                  SizedBox(width: 10),
                                  Text('Log out'),
                                ],
                              ),
                            ),
                          ],
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: floraRosePale,
                                  child: Icon(
                                    Icons.person_outline,
                                    size: 21,
                                    color: floraRose,
                                  ),
                                ),
                                SizedBox(width: 4),
                                Icon(
                                  Icons.keyboard_arrow_down,
                                  size: 18,
                                  color: floraMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: search,
                      onChanged: _searchChanged,
                      textInputAction: TextInputAction.search,
                      decoration:
                          const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Search flowers or bouquets',
                          ).copyWith(
                            suffixIcon: search.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () {
                                      search.clear();
                                      _searchChanged('');
                                    },
                                    icon: const Icon(Icons.close),
                                  ),
                          ),
                    ),
                    if (query.isEmpty && !_saved) ...[
                      const SizedBox(height: 18),
                      Material(
                        clipBehavior: Clip.antiAlias,
                        color: floraRosePale,
                        borderRadius: BorderRadius.circular(22),
                        child: InkWell(
                          onTap: () => _selectTab(1),
                          child: Stack(
                            fit: StackFit.passthrough,
                            children: [
                              Positioned.fill(
                                child: Image.asset(
                                  'assets/images/cover.jpg',
                                  cacheWidth: 900,
                                  fit: BoxFit.cover,
                                  alignment: const Alignment(.5, -.48),
                                ),
                              ),
                              const Positioned.fill(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Color(0xFF4B2434),
                                        Color(0xE9431E2E),
                                        Color(0x00351A27),
                                      ],
                                      stops: [0, .36, .88],
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'BOUQUET STUDIO',
                                      style: TextStyle(
                                        color: floraRose,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 10,
                                        letterSpacing: 1.8,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Build your own\nbouquet',
                                      style: displayStyle.copyWith(
                                        fontSize: 27,
                                        height: 1.04,
                                      ),
                                    ),
                                    const SizedBox(height: 15),
                                    const Row(
                                      children: [
                                        Text(
                                          'Start designing',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        SizedBox(width: 8),
                                        Icon(Icons.arrow_forward, size: 18),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _saved
                                ? 'Favorites'
                                : query.isEmpty
                                ? 'Shop bouquets'
                                : 'Search results',
                            style: displayStyle.copyWith(fontSize: 25),
                          ),
                        ),
                        Text(
                          '${products.length} ${products.length == 1 ? 'item' : 'items'}',
                          style: const TextStyle(color: floraMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final value in categories)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(value),
                                selected: value == category,
                                showCheckmark: false,
                                shape: const StadiumBorder(),
                                labelStyle: TextStyle(
                                  color: value == category
                                      ? floraPlum
                                      : floraInk,
                                  fontWeight: FontWeight.w600,
                                ),
                                selectedColor: floraRose,
                                backgroundColor: floraPlumLight,
                                side: BorderSide.none,
                                onSelected: (_) => _filter(value),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
            if (products.isEmpty)
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: _saved
                      ? Icons.favorite_border
                      : Icons.local_florist_outlined,
                  title: data.products.isEmpty
                      ? 'No bouquets yet'
                      : _saved && data.favorites.isEmpty
                      ? 'No favorites yet'
                      : 'No flowers found',
                  message: data.products.isEmpty
                      ? 'New bouquets will appear here when the florist adds them.'
                      : _saved && data.favorites.isEmpty
                      ? 'Tap a heart to save a bouquet.'
                      : 'Try another category or search term.',
                  action: data.products.isEmpty
                      ? null
                      : OutlinedButton(
                          onPressed: _resetFilters,
                          child: const Text('Show all bouquets'),
                        ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                sliver: SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final columns = (constraints.crossAxisExtent / 190)
                        .ceil()
                        .clamp(2, 5);
                    final width =
                        (constraints.crossAxisExtent - (columns - 1) * 14) /
                        columns;
                    return SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 14,
                        mainAxisExtent:
                            width * .94 +
                            68 +
                            MediaQuery.textScalerOf(context).scale(36),
                      ),
                      itemCount: products.length,
                      itemBuilder: (context, i) {
                        final p = products[i];
                        return _ProductCard(
                          product: p,
                          saved: data.favorites.contains(p.id),
                          onTap: () => _openProduct(p),
                          onFavorite: () => data.onFavorite(p),
                          onAdd: (data.quantities[p.id] ?? 0) < p.cartLimit
                              ? () => _add(p)
                              : null,
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ProductCard extends StatefulWidget {
  const _ProductCard({
    required this.product,
    required this.onTap,
    required this.saved,
    required this.onFavorite,
    required this.onAdd,
  });
  final FlowerProduct product;
  final bool saved;
  final VoidCallback onTap, onFavorite;
  final VoidCallback? onAdd;

  @override
  State<_ProductCard> createState() => _ProductCardState();
}

class _ProductCardState extends State<_ProductCard> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: AnimatedScale(
      scale: _pressed
          ? .975
          : _hovered
          ? 1.018
          : 1,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (value) => setState(() => _pressed = value),
          onTap: widget.onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    BouquetImage(widget.product),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: IconButton.filled(
                        tooltip: widget.saved
                            ? 'Remove from favorites'
                            : 'Save ${widget.product.name}',
                        style: IconButton.styleFrom(
                          backgroundColor: floraPlum.withValues(alpha: .8),
                          foregroundColor: widget.saved ? floraRose : floraInk,
                        ),
                        onPressed: widget.onFavorite,
                        icon: Icon(
                          widget.saved ? Icons.favorite : Icons.favorite_border,
                          size: 19,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 0),
                child: Text(
                  widget.product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    height: 1.2,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 3, 5, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.product.available == 0
                            ? 'Sold out'
                            : formatMoney(widget.product.price),
                        style: const TextStyle(
                          color: floraRose,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    IconButton.filled(
                      tooltip: 'Add ${widget.product.name} to cart',
                      onPressed: widget.onAdd,
                      icon: const Icon(Icons.add, size: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ProductDetailsPage extends StatelessWidget {
  const _ProductDetailsPage({
    super.key,
    required this.product,
    required this.isFavorite,
    required this.onFavorite,
    required this.onAddToCart,
    required this.onBack,
    required this.inCart,
    required this.reviews,
  });
  final FlowerProduct product;
  final bool isFavorite;
  final int inCart;
  final VoidCallback onFavorite, onAddToCart, onBack;
  final Stream<List<ProductReview>> reviews;

  @override
  Widget build(BuildContext context) {
    final full = inCart >= product.cartLimit;
    return Column(
      children: [
        Row(
          children: [
            BackButton(onPressed: onBack),
            Expanded(
              child: Text(
                product.category,
                style: const TextStyle(color: floraMuted),
              ),
            ),
            IconButton(
              tooltip: 'Favorite',
              onPressed: onFavorite,
              icon: Icon(
                isFavorite ? Icons.favorite : Icons.favorite_border,
                color: floraRose,
              ),
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: SizedBox(
                  height:
                      MediaQuery.sizeOf(context).height.clamp(450, 900) * .37,
                  child: BouquetImage(product),
                ),
              ),
              const SizedBox(height: 18),
              Text(product.name, style: displayStyle.copyWith(fontSize: 29)),
              const SizedBox(height: 8),
              Text(
                '${formatMoney(product.price)}   ·   ${product.available} in stock',
                style: const TextStyle(
                  color: floraRose,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                product.description.isEmpty
                    ? 'A hand-tied arrangement prepared by your florist.'
                    : product.description,
                style: const TextStyle(
                  height: 1.55,
                  color: floraMuted,
                  fontSize: 15,
                ),
              ),
              const Divider(height: 34),
              Text(
                'Customer reviews',
                style: displayStyle.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 8),
              StreamBuilder<List<ProductReview>>(
                stream: reviews,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Unable to load reviews.');
                  }
                  final items = snapshot.data ?? [];
                  if (items.isEmpty) {
                    return const Text(
                      'No reviews yet. Review your flowers after delivery.',
                      style: TextStyle(color: floraMuted),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final review in items)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '★' * review.rating,
                            style: const TextStyle(color: floraRose),
                          ),
                          subtitle: Text(review.comment),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
          child: FloraActionButton(
            label: product.available == 0
                ? 'Sold out'
                : full
                ? 'Cart limit reached'
                : 'Add to Cart',
            onPressed: full ? null : onAddToCart,
          ),
        ),
      ],
    );
  }
}

class _CustomizePage extends StatefulWidget {
  const _CustomizePage({required this.onAddCustomBouquet});

  final ValueChanged<CustomBouquetOptions> onAddCustomBouquet;

  @override
  State<_CustomizePage> createState() => _CustomizePageState();
}

class _CustomizePageState extends State<_CustomizePage> {
  final Map<String, int> _quantities = {'Rose': 0, 'Tulip': 0, 'Lily': 0};
  final _message = TextEditingController();
  String _wrapper = 'Kraft';
  String _ribbon = 'Pink Ribbon';
  String _size = 'Medium';

  CustomBouquetOptions get _options => CustomBouquetOptions(
    flowers: Map.unmodifiable(_quantities),
    wrapper: _wrapper,
    ribbon: _ribbon,
    size: _size,
    message: _message.text.trim(),
  );

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  double get _total => _options.displayPrice;

  @override
  Widget build(BuildContext context) {
    final flowerCount = _quantities.values.fold<int>(0, (a, b) => a + b);
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            children: [
              const Text(
                'Custom Bouquet',
                style: TextStyle(
                  color: floraInk,
                  fontFamily: 'DMSerif',
                  fontSize: 27,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Image.asset(
                  'assets/images/cover.jpg',
                  cacheWidth: 900,
                  height: 124,
                  fit: BoxFit.cover,
                  alignment: const Alignment(0, -.45),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '$flowerCount of 30 stems · Up to 20 of each flower',
                style: const TextStyle(color: floraMuted),
              ),
              const SizedBox(height: 8),
              const Text(
                'Flowers',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ..._quantities.keys.map(
                (flower) => _FlowerQuantityRow(
                  name: flower,
                  price: CustomBouquetOptions.priceForFlower(flower),
                  quantity: _quantities[flower]!,
                  canIncrement:
                      _quantities[flower]! < 20 &&
                      _quantities.values.fold<int>(
                            0,
                            (sum, value) => sum + value,
                          ) <
                          30,
                  onChange: (value) =>
                      setState(() => _quantities[flower] = value),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Wrapper',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              _OptionDropdown<String>(
                value: _wrapper,
                fees: const {'Cellophane': 30},
                options: const ['Kraft', 'Cellophane'],
                onChanged: (value) => setState(() => _wrapper = value!),
              ),
              const SizedBox(height: 13),
              const Text(
                'Ribbon & Size',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              _OptionDropdown<String>(
                value: _ribbon,
                options: const ['Pink Ribbon', 'White Ribbon', 'No Ribbon'],
                onChanged: (value) => setState(() => _ribbon = value!),
              ),
              const SizedBox(height: 9),
              _OptionDropdown<String>(
                value: _size,
                fees: const {'Medium': 50, 'Large': 100},
                options: const ['Small', 'Medium', 'Large'],
                onChanged: (value) => setState(() => _size = value!),
              ),
              const SizedBox(height: 13),
              const Text(
                'Message Card',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              FloraInputField(
                controller: _message,
                maxLength: 160,
                label: 'Write a message (optional)',
                icon: Icons.mail_outline,
                maxLines: 2,
                textAlign: TextAlign.center,
                suffix: const SizedBox(width: 42),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: FloraActionButton(
            label: flowerCount == 0
                ? 'Add flowers to your bouquet'
                : 'Add Custom Bouquet - ${formatMoney(_total)}',
            onPressed: flowerCount == 0
                ? null
                : () {
                    if (_options.message.length > 160) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Shorten the message to 160 characters.',
                          ),
                        ),
                      );
                      return;
                    }
                    widget.onAddCustomBouquet(_options);
                  },
          ),
        ),
      ],
    );
  }
}

class _FlowerQuantityRow extends StatelessWidget {
  const _FlowerQuantityRow({
    required this.name,
    required this.price,
    required this.quantity,
    required this.canIncrement,
    required this.onChange,
  });

  final String name;
  final double price;
  final int quantity;
  final bool canIncrement;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 7),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: floraPlumLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: floraBorder),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/images/${switch (name) {
                'Rose' => 'blush',
                'Lily' => 'lilies',
                _ => 'tulips',
              }}.jpg',
              width: 42,
              height: 42,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$name\n${formatMoney(price)} / stem',
              style: const TextStyle(
                color: floraInk,
                fontSize: 14,
                height: 1.35,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: quantity == 0 ? null : () => onChange(quantity - 1),
            tooltip: 'Remove $name',
            color: floraRose,
            icon: const Icon(Icons.remove_circle),
          ),
          Text('$quantity'),
          IconButton(
            tooltip: 'Add $name',
            visualDensity: VisualDensity.compact,
            onPressed: canIncrement ? () => onChange(quantity + 1) : null,
            color: floraRose,
            icon: const Icon(Icons.add_circle),
          ),
        ],
      ),
    );
  }
}

class CartPage extends StatelessWidget {
  const CartPage({
    required this.products,
    required this.quantities,
    required this.onQuantityChanged,
    required this.onCheckout,
    required this.onBrowse,
    super.key,
  });

  final List<FlowerProduct> products;
  final Map<String, int> quantities;
  final void Function(String productId, int quantity) onQuantityChanged;
  final ValueChanged<List<CartLine>> onCheckout;
  final VoidCallback onBrowse;

  List<CartLine> get _lines => products
      .where((product) => (quantities[product.id] ?? 0) > 0)
      .map(
        (product) =>
            CartLine(product: product, quantity: quantities[product.id]!),
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    final lines = _lines;
    final missing = quantities.keys.where(
      (id) => !products.any((p) => p.id == id),
    );
    final blocked =
        missing.isNotEmpty ||
        lines.length > maxCheckoutLines ||
        lines.any((l) => l.quantity > l.product.stock || l.quantity > 99);
    final subtotal = lines.fold<double>(0, (sum, line) => sum + line.total);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Text(
            'My Cart (${quantities.values.fold<int>(0, (a, b) => a + b)})',
            style: const TextStyle(
              color: floraInk,
              fontFamily: 'DMSerif',
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: quantities.isEmpty
              ? EmptyState(
                  icon: Icons.shopping_bag_outlined,
                  title: 'Your cart is empty.',
                  message: 'Pick flowers for someone special.',
                  action: FilledButton(
                    onPressed: onBrowse,
                    child: const Text('Browse bouquets'),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  children: [
                    if (blocked)
                      Text(
                        lines.length > maxCheckoutLines
                            ? 'Choose up to $maxCheckoutLines different items per order. You can still order multiple units of each product.'
                            : 'Remove unavailable items or reduce quantities before checkout.',
                        style: const TextStyle(color: floraRose),
                      ),
                    for (final id in missing)
                      ListTile(
                        title: const Text('Unavailable product'),
                        trailing: IconButton(
                          tooltip: 'Remove',
                          onPressed: () => onQuantityChanged(id, 0),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                    ...lines.map(
                      (line) => _CartLineCard(
                        line: line,
                        onDecrease: () => onQuantityChanged(
                          line.product.id,
                          line.quantity - 1,
                        ),
                        onIncrease: () => onQuantityChanged(
                          line.product.id,
                          line.quantity + 1,
                        ),
                        onRemove: () => onQuantityChanged(line.product.id, 0),
                      ),
                    ),
                    const Divider(height: 24),
                    TotalRow(label: 'Subtotal', amount: subtotal),
                    const TotalRow(label: 'Delivery', amount: deliveryFee),
                    TotalRow(
                      label: 'Total',
                      amount: subtotal + deliveryFee,
                      bold: true,
                    ),
                  ],
                ),
        ),
        if (lines.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
            child: FloraActionButton(
              label: 'Proceed to Checkout',
              onPressed: blocked ? null : () => onCheckout(lines),
            ),
          ),
      ],
    );
  }
}

class _CartLineCard extends StatelessWidget {
  const _CartLineCard({
    required this.line,
    required this.onDecrease,
    required this.onIncrease,
    required this.onRemove,
  });

  final CartLine line;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: floraPlumLight,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: floraBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: 66,
                  child: BouquetImage(line.product),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line.product.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      formatMoney(line.total),
                      style: const TextStyle(
                        color: floraRose,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove ${line.product.name}',
                onPressed: onRemove,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          if (line.product.id.startsWith('custom_'))
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(line.product.description),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${line.product.available} available',
                    style: const TextStyle(color: floraMuted),
                  ),
                ),
                IconButton(
                  tooltip: 'Decrease quantity',
                  onPressed: line.quantity == 1 ? null : onDecrease,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('${line.quantity}'),
                IconButton(
                  tooltip: 'Increase quantity',
                  onPressed: line.quantity < line.product.cartLimit
                      ? onIncrease
                      : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

// The customer shell keeps the draft while the cart is being edited.
class _CheckoutDraft {
  _CheckoutDraft(this.recipient, this.phone);
  String recipient, phone;
  String street = '';
  String barangay = 'Poblacion';
  DateTime? date;
  TimeOfDay? time;
  PaymentMethod payment = PaymentMethod.cod;
}

class _CheckoutPage extends StatefulWidget {
  final _CheckoutDraft draft;
  const _CheckoutPage({
    required this.draft,
    required this.lines,
    required this.onBack,
    required this.onPlaceOrder,
    super.key,
  });

  final List<CartLine> lines;
  final VoidCallback onBack;
  final Future<void> Function(
    List<CartLine> lines,
    String address,
    DateTime deliveryAt,
    PaymentMethod paymentMethod,
  )
  onPlaceOrder;

  @override
  State<_CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<_CheckoutPage> {
  static const _barangays = ['Poblacion', 'Buhangin', 'Matina'];

  _CheckoutDraft get draft => widget.draft;
  late final _street = TextEditingController(text: draft.street);
  late final _recipient = TextEditingController(text: draft.recipient);
  late final _phone = TextEditingController(text: draft.phone);
  bool _isSubmitting = false;

  double get _subtotal => widget.lines.fold(0, (sum, line) => sum + line.total);
  double get _total => _subtotal + deliveryFee;

  @override
  void dispose() {
    _street.dispose();
    _recipient.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            children: [
              TextButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back, size: 16),
                label: const Text('Back'),
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  foregroundColor: floraRose,
                  padding: EdgeInsets.zero,
                ),
              ),
              const Text(
                'Checkout',
                style: TextStyle(
                  color: floraInk,
                  fontFamily: 'DMSerif',
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Recipient',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              FloraInputField(
                controller: _recipient,
                onChanged: (value) => draft.recipient = value,
                label: 'Recipient name',
                icon: Icons.person_outline,
              ),
              const SizedBox(height: 10),
              FloraInputField(
                controller: _phone,
                onChanged: (value) => draft.phone = value,
                label: 'Mobile number',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 18),
              const Text(
                'Delivery address · Davao City',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              _OptionDropdown<String>(
                value: draft.barangay,
                options: _barangays,
                onChanged: (value) => setState(() => draft.barangay = value!),
              ),
              const SizedBox(height: 7),
              FloraInputField(
                controller: _street,
                onChanged: (value) => draft.street = value,
                label: 'Street, building, details',
                icon: Icons.location_on_outlined,
              ),
              const SizedBox(height: 15),
              const Text(
                'Delivery Date & Time',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              _PickerField(
                icon: Icons.calendar_month_outlined,
                label: draft.date == null
                    ? 'mm/dd/yyyy'
                    : '${draft.date!.month}/${draft.date!.day}/${draft.date!.year}',
                onTap: _selectDate,
              ),
              const SizedBox(height: 7),
              _PickerField(
                icon: Icons.access_time,
                label: draft.time?.format(context) ?? '--:-- --',
                onTap: _selectTime,
              ),
              const SizedBox(height: 15),
              const Text(
                'Order summary',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (final line in widget.lines)
                TotalRow(
                  label: '${line.quantity} × ${line.product.name}',
                  amount: line.total,
                ),
              const TotalRow(label: 'Delivery', amount: deliveryFee),
              const Divider(),
              DropdownButtonFormField<PaymentMethod>(
                initialValue: draft.payment,
                decoration: fieldDecoration(
                  'Payment method',
                  Icons.wallet_outlined,
                ),
                items: [
                  for (final method in PaymentMethod.values)
                    DropdownMenuItem(value: method, child: Text(method.label)),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (method) => setState(() => draft.payment = method!),
              ),
              const SizedBox(height: 12),
              TotalRow(label: 'Total', amount: _total, bold: true),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: FloraActionButton(
            label: _isSubmitting
                ? 'Placing order...'
                : 'Place Order · ${formatMoney(_total)}',
            onPressed: _isSubmitting ? null : _placeOrder,
          ),
        ),
      ],
    );
  }

  Future<void> _selectDate() async {
    final today = DateTime.now();
    final selected = await showDatePicker(
      context: context,
      initialDate:
          draft.date != null &&
              !DateUtils.dateOnly(draft.date!)
                  .isBefore(DateUtils.dateOnly(today))
          ? draft.date
          : today.add(const Duration(days: 1)),
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (mounted && selected != null) setState(() => draft.date = selected);
  }

  Future<void> _selectTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: draft.time ?? const TimeOfDay(hour: 10, minute: 0),
    );
    if (mounted && selected != null) setState(() => draft.time = selected);
  }

  Future<void> _placeOrder() async {
    if (_isSubmitting) return;
    final phone = normalizePhone(_phone.text);
    if (_recipient.text.trim().isEmpty || !validMobile(phone)) {
      await showFloraError(
        context,
        'Enter the recipient name and a Philippine mobile number.',
      );
      return;
    }
    if (_street.text.trim().isEmpty ||
        draft.date == null ||
        draft.time == null) {
      await showFloraError(
        context,
        'Enter delivery details and choose a date and time.',
      );
      return;
    }
    final deliveryAt = DateTime(
      draft.date!.year,
      draft.date!.month,
      draft.date!.day,
      draft.time!.hour,
      draft.time!.minute,
    );
    final now = DateTime.now();
    if (!deliveryAt.isAfter(now) ||
        deliveryAt.isAfter(now.add(const Duration(days: 365)))) {
      await showFloraError(
        context,
        'Choose a future delivery time within the next 365 days.',
      );
      return;
    }
    final address =
        '${_recipient.text.trim()} · $phone\n${_street.text.trim()}, ${draft.barangay}, Davao City, Davao del Sur';
    if (address.length > 300) {
      await showFloraError(context, 'Shorten the name or delivery address.');
      return;
    }
    setState(() {
      _isSubmitting = true;
    });
    try {
      await widget.onPlaceOrder(
        widget.lines,
        address,
        deliveryAt,
        draft.payment,
      );
    } on FirebaseException catch (error) {
      if (mounted) {
        await showFloraError(context, checkoutErrorMessage(error));
      }
    } on FirebaseDataException catch (error) {
      if (mounted) await showFloraError(context, error.message);
    } catch (_) {
      if (mounted) {
        await showFloraError(
          context,
          'Could not confirm your order. Check Orders before trying again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}

String checkoutErrorMessage(FirebaseException error) => switch (error.code
    .toLowerCase()
    .replaceAll('_', '-')) {
  'not-found' => 'A cart item or account record is missing. Return to your cart and check the items.',
  'unauthenticated' => 'Your session expired. Sign in again to place an order.',
  'permission-denied' => 'Your order could not be validated. Check the cart and delivery time, then try again.',
  'aborted' || 'failed-precondition' =>
    'Your cart or stock changed. Go back and review your items.',
  'unavailable' || 'deadline-exceeded' =>
    'Check your connection and look in Orders before trying again.',
  _ => 'Could not confirm your order. Check Orders before trying again.',
};

class _PickerField extends StatelessWidget {
  const _PickerField({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FloraPressScale(
      child: Material(
        color: floraPlumLight,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: floraBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: label.startsWith('--') || label.startsWith('mm/')
                          ? floraMuted
                          : floraInk,
                      fontSize: 13,
                    ),
                  ),
                ),
                Icon(icon, size: 18, color: floraMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionDropdown<T> extends StatelessWidget {
  const _OptionDropdown({
    this.fees = const {},
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<T> options;
  final Map<String, double> fees;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      isExpanded: true,
      dropdownColor: floraPlumLight,
      iconEnabledColor: floraInk,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: const InputDecoration(
        contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      items: options
          .map(
            (option) => DropdownMenuItem(
              value: option,
              child: Text(
                fees.containsKey(option)
                    ? '$option   +${formatMoney(fees[option]!)}'
                    : '$option',
              ),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}

class _CustomerOrdersPage extends StatelessWidget {
  const _CustomerOrdersPage({required this.orders, required this.onReview});
  final List<FloraOrder> orders;
  final ReviewSubmit onReview;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Orders')),
    body: orders.isEmpty
        ? const EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'No orders yet',
            message: 'Track scheduled deliveries and past orders here.',
          )
        : ListView.separated(
            padding: const EdgeInsets.all(18),
            itemCount: orders.length,
            separatorBuilder: (_, _) => const SizedBox(height: 14),
            itemBuilder: (context, i) {
              final order = orders[i];
              return OrderCard(
                order: order,
                action: order.status != OrderStatus.delivered
                    ? null
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (index, line) in order.lines.indexed)
                            TextButton.icon(
                              icon: const Icon(Icons.star_outline),
                              label: Text('Review ${line.product.name}'),
                              onPressed: () => showDialog<void>(
                                context: context,
                                builder: (_) => _ReviewDialog(
                                  product: line.product,
                                  onSave: (r) => onReview(order, index, r),
                                ),
                              ),
                            ),
                        ],
                      ),
              );
            },
          ),
  );
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.product, required this.onSave});
  final FlowerProduct product;
  final Future<void> Function(ProductReview) onSave;
  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  int rating = 0;
  String comment = '';
  bool busy = false;
  String? error;
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.product.name),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          children: [
            for (int i = 1; i <= 5; i++)
              IconButton(
                tooltip: '$i stars',
                visualDensity: VisualDensity.compact,
                onPressed: busy ? null : () => setState(() => rating = i),
                icon: Icon(
                  i <= rating ? Icons.star : Icons.star_outline,
                  color: floraRose,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        FloraInputField(
          label: 'Write your feedback',
          icon: Icons.rate_review_outlined,
          maxLines: 3,
          maxLength: 500,
          onChanged: (v) => setState(() => comment = v.trim()),
        ),
        if (error != null) Text(error!),
      ],
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy || rating == 0 || comment.isEmpty
            ? null
            : () async {
                setState(() => busy = true);
                try {
                  await widget.onSave(
                    ProductReview(widget.product.id, rating, comment),
                  );
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Review saved')),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    setState(() {
                      busy = false;
                      error = 'Could not save this review. Try again.';
                    });
                  }
                }
              },
        child: const Text('Save review'),
      ),
    ],
  );
}

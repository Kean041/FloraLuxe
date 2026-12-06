import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../services/firebase_flora_repository.dart';
import '../widgets/common_widgets.dart';

class CustomerShell extends StatefulWidget {
  const CustomerShell({
    required this.name,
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

  final String name;
  final List<FlowerProduct> products;
  final List<FlowerProduct> cartProducts;
  final Map<String, int> quantities;
  final List<FloraOrder> orders;
  final Set<String> favorites;
  final ValueChanged<FlowerProduct> onFavorite;
  final ValueChanged<FlowerProduct> onAddToCart;
  final void Function(String productId, int quantity) onCartQuantityChanged;
  final void Function(String description, double price) onAddCustomBouquet;
  final Future<void> Function(
    List<CartLine> lines,
    String address,
    DateTime deliveryAt,
  )
  onPlaceOrder;
  final VoidCallback onSignOut;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _tab = 0;
  FlowerProduct? _selectedProduct;
  List<CartLine> _checkoutLines = const [];
  bool _isCheckingOut = false;

  void _openProduct(FlowerProduct product) {
    setState(() {
      _tab = 0;
      _selectedProduct = product;
    });
  }

  void _startCheckout(List<CartLine> lines) {
    setState(() {
      _checkoutLines = List.unmodifiable(lines);
      _selectedProduct = null;
      _isCheckingOut = true;
    });
  }

  Future<void> _placeOrder(
    List<CartLine> lines,
    String address,
    DateTime deliveryAt,
  ) async {
    await widget.onPlaceOrder(lines, address, deliveryAt);
    if (!mounted) return;
    setState(() {
      _checkoutLines = const [];
      _isCheckingOut = false;
      _selectedProduct = null;
      _tab = 3;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _ShopPage(
        products: widget.products,
        name: widget.name,
        onSignOut: widget.onSignOut,
        onProductSelected: _openProduct,
        onCustomize: () => setState(() {
          _selectedProduct = null;
          _isCheckingOut = false;
          _tab = 1;
        }),
      ),
      _CustomizePage(onAddCustomBouquet: widget.onAddCustomBouquet),
      CartPage(
        products: widget.cartProducts,
        quantities: widget.quantities,
        onQuantityChanged: widget.onCartQuantityChanged,
        onCheckout: _startCheckout,
      ),
      _CustomerOrdersPage(orders: widget.orders),
    ];

    Widget content;
    if (_isCheckingOut) {
      content = CheckoutPage(
        key: const ValueKey('checkout'),
        lines: _checkoutLines,
        onBack: () => setState(() => _isCheckingOut = false),
        onPlaceOrder: _placeOrder,
      );
    } else if (_selectedProduct != null) {
      content = _ProductDetailsPage(
        key: ValueKey(_selectedProduct!.id),
        product: _selectedProduct!,
        isFavorite: widget.favorites.contains(_selectedProduct!.id),
        onFavorite: () => widget.onFavorite(_selectedProduct!),
        onAddToCart: () {
          widget.onAddToCart(_selectedProduct!);
          setState(() => _selectedProduct = null);
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Added to your cart')));
        },
        onBack: () => setState(() => _selectedProduct = null),
      );
    } else {
      content = pages[_tab];
    }

    return Scaffold(
      backgroundColor: floraCream,
      body: SafeArea(
        bottom: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: content,
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 60,
          decoration: const BoxDecoration(
            color: floraRosePale,
            border: Border(top: BorderSide(color: floraBorder)),
          ),
          child: Row(
            children: [
              _CustomerNavItem(
                tab: 'home',
                emoji: '🏠',
                label: 'Home',
                selected: _tab == 0,
                onTap: () => _selectTab(0),
              ),
              _CustomerNavItem(
                tab: 'custom',
                emoji: '💐',
                label: 'Custom',
                selected: _tab == 1,
                onTap: () => _selectTab(1),
              ),
              _CustomerNavItem(
                tab: 'cart',
                emoji: '🛒',
                label: 'Cart',
                selected: _tab == 2,
                onTap: () => _selectTab(2),
              ),
              _CustomerNavItem(
                tab: 'orders',
                emoji: '📦',
                label: 'Orders',
                selected: _tab == 3,
                onTap: () => _selectTab(3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _selectTab(int index) {
    setState(() {
      _tab = index;
      _selectedProduct = null;
      _isCheckingOut = false;
    });
  }
}

class _CustomerNavItem extends StatelessWidget {
  const _CustomerNavItem({
    required this.tab,
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String tab;
  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('customer-nav-$tab'),
          onTap: onTap,
          child: SizedBox(
            height: 60,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: selected ? 1.12 : 1,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  child: Text(emoji, style: const TextStyle(fontSize: 18)),
                ),
                const SizedBox(height: 2),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: TextStyle(
                    color: selected
                        ? floraRose
                        : floraInk.withValues(alpha: .8),
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShopPage extends StatefulWidget {
  const _ShopPage({
    required this.products,
    required this.name,
    required this.onSignOut,
    required this.onProductSelected,
    required this.onCustomize,
  });

  final List<FlowerProduct> products;
  final String name;
  final VoidCallback onSignOut;
  final ValueChanged<FlowerProduct> onProductSelected;
  final VoidCallback onCustomize;

  @override
  State<_ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<_ShopPage> {
  final _search = TextEditingController();
  String _occasion = 'All';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.products
        .where(
          (product) =>
              product.name.toLowerCase().contains(_search.text.toLowerCase()),
        )
        .toList();
    const occasions = ['All', 'Birthday', 'Anniversary', 'Wedding'];
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton.icon(
                            onPressed: () => _showProfile(context),
                            icon: const Icon(Icons.person_outline, size: 18),
                            label: const Text('My Profile'),
                            style: TextButton.styleFrom(
                              foregroundColor: floraInk,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Settings',
                            onSelected: (value) {
                              if (value == 'logout') {
                                confirmSignOut(context, widget.onSignOut);
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'logout',
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.logout,
                                      color: floraRose,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Log out',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.settings_outlined,
                                    color: floraInk,
                                    size: 18,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Settings',
                                    style: TextStyle(color: floraInk),
                                  ),
                                  Icon(
                                    Icons.arrow_drop_down,
                                    color: floraInk,
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      FloraInputField(
                        controller: _search,
                        label: 'Search flowers or bouquets',
                        icon: Icons.search,
                        prefix: const Text(
                          '🔍',
                          style: TextStyle(fontSize: 19),
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: occasions.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, index) {
                            final value = occasions[index];
                            final selected = value == _occasion;
                            return ChoiceChip(
                              label: Text(value),
                              selected: selected,
                              onSelected: (_) =>
                                  setState(() => _occasion = value),
                              selectedColor: floraRose,
                              backgroundColor: floraPlumLight,
                              side: BorderSide.none,
                              labelStyle: TextStyle(
                                color: selected ? floraPlum : floraInk,
                                fontSize: 12,
                              ),
                              showCheckmark: false,
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 15),
                      const Text(
                        'Popular Bouquets',
                        style: TextStyle(
                          color: floraInk,
                          fontFamily: 'Georgia',
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
              if (products.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.local_florist_outlined,
                    title: widget.products.isEmpty
                        ? 'No bouquets yet'
                        : 'No flowers found',
                    message: widget.products.isEmpty
                        ? 'New bouquets will appear here when the florist adds them.'
                        : 'Try another search to find a bouquet.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  sliver: SliverGrid(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      final product = products[index];
                      return _ProductCard(
                        product: product,
                        onTap: () => widget.onProductSelected(product),
                      );
                    }, childCount: products.length),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: .82,
                        ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                sliver: SliverToBoxAdapter(
                  child: FloraActionButton(
                    label: 'Build Your Own Bouquet',
                    onPressed: widget.onCustomize,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showProfile(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: floraPlumLight,
        title: const Text('My Profile'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 32,
              backgroundColor: floraRosePale,
              child: Icon(Icons.person, color: floraRose, size: 34),
            ),
            const SizedBox(height: 12),
            Text(
              widget.name,
              style: const TextStyle(
                color: floraInk,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Text('Customer account', style: TextStyle(color: floraMuted)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final FlowerProduct product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: floraRosePale,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: floraPlumLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    _productImageAsset(product),
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const Center(
                      child: Icon(
                        Icons.local_florist,
                        color: floraRose,
                        size: 48,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                product.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: floraInk, fontSize: 12),
              ),
              Text(
                formatMoney(product.price),
                style: const TextStyle(
                  color: floraRose,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductDetailsPage extends StatefulWidget {
  const _ProductDetailsPage({
    required this.product,
    required this.isFavorite,
    required this.onFavorite,
    required this.onAddToCart,
    required this.onBack,
    super.key,
  });

  final FlowerProduct product;
  final bool isFavorite;
  final VoidCallback onFavorite;
  final VoidCallback onAddToCart;
  final VoidCallback onBack;

  @override
  State<_ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<_ProductDetailsPage> {
  int _rating = 0;
  final _feedback = TextEditingController();

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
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
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 150,
            child: Image.asset(
              _productImageAsset(product),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const FlowerArt(),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                product.name,
                style: const TextStyle(
                  color: floraInk,
                  fontFamily: 'Georgia',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              onPressed: widget.onFavorite,
              icon: Icon(
                widget.isFavorite ? Icons.favorite : Icons.favorite_border,
                color: floraRose,
              ),
            ),
          ],
        ),
        Text(
          formatMoney(product.price),
          style: const TextStyle(color: floraRose, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text('No ratings yet', style: TextStyle(color: floraMuted)),
        const SizedBox(height: 11),
        Text(
          product.description.isEmpty
              ? 'A thoughtful flower arrangement, made with care.'
              : product.description,
          style: const TextStyle(color: floraInk, height: 1.4),
        ),
        const SizedBox(height: 13),
        const Text('Size', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 7),
        const _SizeSelector(),
        const SizedBox(height: 10),
        FloraActionButton(
          label: 'Add to Cart',
          onPressed: product.stock > 0 ? widget.onAddToCart : null,
        ),
        const SizedBox(height: 17),
        const Text(
          'Customer Feedback',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 7),
        const _FeedbackEmptyCard(),
        const SizedBox(height: 14),
        const Text(
          'Rate this product',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        Row(
          children: List.generate(
            5,
            (index) => IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: () => setState(() => _rating = index + 1),
              icon: Icon(
                index < _rating ? Icons.star : Icons.star_border,
                color: floraRose,
              ),
            ),
          ),
        ),
        FloraInputField(
          controller: _feedback,
          label: 'Write your feedback',
          icon: Icons.rate_review_outlined,
          maxLines: 2,
        ),
        const SizedBox(height: 9),
        OutlinedButton(
          onPressed: _rating == 0 || _feedback.text.trim().isEmpty
              ? null
              : () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Thanks! Feedback is saved for this preview.',
                    ),
                  ),
                ),
          child: const Text('Submit feedback'),
        ),
      ],
    );
  }
}

class _SizeSelector extends StatefulWidget {
  const _SizeSelector();

  @override
  State<_SizeSelector> createState() => _SizeSelectorState();
}

class _SizeSelectorState extends State<_SizeSelector> {
  String _size = 'Medium';

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      children: ['Small', 'Medium', 'Large'].map((size) {
        final selected = _size == size;
        return ChoiceChip(
          label: Text(size),
          selected: selected,
          onSelected: (_) => setState(() => _size = size),
          selectedColor: floraRose,
          backgroundColor: floraRosePale,
          side: BorderSide.none,
          labelStyle: TextStyle(color: selected ? floraPlum : floraInk),
          showCheckmark: false,
        );
      }).toList(),
    );
  }
}

class _FeedbackEmptyCard extends StatelessWidget {
  const _FeedbackEmptyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: floraPlumLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: floraBorder),
      ),
      child: const Text(
        'No customer feedback yet. Be the first to share yours.',
        style: TextStyle(color: floraMuted),
      ),
    );
  }
}

class _CustomizePage extends StatefulWidget {
  const _CustomizePage({required this.onAddCustomBouquet});

  final void Function(String description, double price) onAddCustomBouquet;

  @override
  State<_CustomizePage> createState() => _CustomizePageState();
}

class _CustomizePageState extends State<_CustomizePage> {
  final Map<String, int> _quantities = {'Rose': 0, 'Tulip': 0, 'Lily': 0};
  final Map<String, double> _prices = {'Rose': 60, 'Tulip': 45, 'Lily': 70};
  final _message = TextEditingController();
  String _wrapper = 'Kraft';
  String _ribbon = 'Pink Ribbon';
  String _size = 'Medium';

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  double get _total {
    final flowerTotal = _quantities.entries.fold<double>(
      0,
      (sum, entry) => sum + (_prices[entry.key]! * entry.value),
    );
    final sizePrice = switch (_size) {
      'Small' => 0.0,
      'Large' => 100.0,
      _ => 50.0,
    };
    final wrapperPrice = _wrapper == 'Cellophane' ? 30.0 : 0.0;
    return flowerTotal + sizePrice + wrapperPrice;
  }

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
                  fontFamily: 'Georgia',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 90,
                decoration: BoxDecoration(
                  color: floraRosePale,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Text('💐', style: TextStyle(fontSize: 42)),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Flowers',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              ..._quantities.keys.map(
                (flower) => _FlowerQuantityRow(
                  name: flower,
                  price: _prices[flower]!,
                  quantity: _quantities[flower]!,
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
              _DarkDropdown<String>(
                value: _wrapper,
                options: const ['Kraft', 'Cellophane'],
                onChanged: (value) => setState(() => _wrapper = value!),
              ),
              const SizedBox(height: 13),
              const Text(
                'Ribbon & Size',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              _DarkDropdown<String>(
                value: _ribbon,
                options: const ['Pink Ribbon', 'White Ribbon', 'No Ribbon'],
                onChanged: (value) => setState(() => _ribbon = value!),
              ),
              const SizedBox(height: 9),
              _DarkDropdown<String>(
                value: _size,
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
                label: 'Write a message',
                icon: Icons.mail_outline,
                maxLines: 2,
                textAlign: TextAlign.start,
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
                    final selection = _quantities.entries
                        .where((entry) => entry.value > 0)
                        .map((entry) => '${entry.key} x ${entry.value}')
                        .join(', ');
                    final description =
                        '$selection, $_wrapper wrapper, $_ribbon, $_size size'
                        '${_message.text.trim().isEmpty ? '' : ', message: ${_message.text.trim()}'}';
                    widget.onAddCustomBouquet(description, _total);
                    setState(() {
                      for (final flower in _quantities.keys) {
                        _quantities[flower] = 0;
                      }
                      _message.clear();
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Custom bouquet added to your cart'),
                      ),
                    );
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
    required this.onChange,
  });

  final String name;
  final double price;
  final int quantity;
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
          Expanded(
            child: Text(
              '$name ${formatMoney(price)}',
              style: const TextStyle(color: floraInk, fontSize: 12),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: quantity == 0 ? null : () => onChange(quantity - 1),
            icon: const Icon(Icons.remove_circle, color: floraRose),
          ),
          Text('$quantity'),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: () => onChange(quantity + 1),
            icon: const Icon(Icons.add_circle, color: floraRose),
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
    super.key,
  });

  final List<FlowerProduct> products;
  final Map<String, int> quantities;
  final void Function(String productId, int quantity) onQuantityChanged;
  final ValueChanged<List<CartLine>> onCheckout;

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
              fontFamily: 'Georgia',
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: lines.isEmpty
              ? const Center(
                  child: Text(
                    'Your cart is empty.',
                    style: TextStyle(color: floraMuted),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  children: [
                    ...lines.map(
                      (line) => _DarkCartLine(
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
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: floraPlumLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: floraBorder),
                      ),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Subtotal',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            formatMoney(subtotal),
                            style: const TextStyle(
                              color: floraRose,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Center(
                      child: Text(
                        'Your cart is empty.',
                        style: TextStyle(color: floraMuted, fontSize: 11),
                      ),
                    ),
                  ],
                ),
        ),
        if (lines.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
            child: FloraActionButton(
              label: 'Proceed to Checkout',
              onPressed: () => onCheckout(lines),
            ),
          ),
      ],
    );
  }
}

class _DarkCartLine extends StatelessWidget {
  const _DarkCartLine({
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
        color: floraRosePale,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: floraBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: floraPlumLight,
              borderRadius: BorderRadius.circular(10),
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.asset(
              _productImageAsset(line.product),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.local_florist, color: floraRose),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.product.name,
                  style: const TextStyle(color: floraInk, fontSize: 12),
                ),
                Text(
                  formatMoney(line.total),
                  style: const TextStyle(
                    color: floraRose,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (line.product.category == 'Custom')
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
              icon: const Icon(
                Icons.delete_outline,
                color: floraMuted,
                size: 18,
              ),
            )
          else ...[
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onDecrease,
              icon: const Icon(Icons.remove_circle, color: floraRose),
            ),
            Text('${line.quantity}'),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: line.quantity < line.product.stock ? onIncrease : null,
              icon: const Icon(Icons.add_circle, color: floraRose),
            ),
          ],
        ],
      ),
    );
  }
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({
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
  )
  onPlaceOrder;

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  static const _deliveryFee = 80.0;
  static const _regions = ['Region XI'];
  static const _provinces = ['Davao del Sur'];
  static const _cities = ['Davao City'];
  static const _barangays = ['Poblacion', 'Buhangin', 'Matina'];

  final _street = TextEditingController();
  String _region = _regions.first;
  String _province = _provinces.first;
  String _city = _cities.first;
  String _barangay = _barangays.first;
  String _payment = 'Cash on Delivery';
  DateTime? _date;
  TimeOfDay? _time;
  String? _error;
  bool _isSubmitting = false;

  double get _subtotal => widget.lines.fold(0, (sum, line) => sum + line.total);
  double get _total => _subtotal + _deliveryFee;

  @override
  void dispose() {
    _street.dispose();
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
                  fontFamily: 'Georgia',
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Delivery Address (PSGC)',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              _DarkDropdown<String>(
                value: _region,
                options: _regions,
                onChanged: (value) => setState(() => _region = value!),
              ),
              const SizedBox(height: 7),
              _DarkDropdown<String>(
                value: _province,
                options: _provinces,
                onChanged: (value) => setState(() => _province = value!),
              ),
              const SizedBox(height: 7),
              _DarkDropdown<String>(
                value: _city,
                options: _cities,
                onChanged: (value) => setState(() => _city = value!),
              ),
              const SizedBox(height: 7),
              _DarkDropdown<String>(
                value: _barangay,
                options: _barangays,
                onChanged: (value) => setState(() => _barangay = value!),
              ),
              const SizedBox(height: 7),
              FloraInputField(
                controller: _street,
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
                label: _date == null
                    ? 'mm/dd/yyyy'
                    : '${_date!.month}/${_date!.day}/${_date!.year}',
                onTap: _selectDate,
              ),
              const SizedBox(height: 7),
              _PickerField(
                icon: Icons.access_time,
                label: _time?.format(context) ?? '--:-- --',
                onTap: _selectTime,
              ),
              const SizedBox(height: 15),
              const Text(
                'Payment',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              _DarkDropdown<String>(
                value: _payment,
                options: const ['Cash on Delivery', 'Pay on Pickup'],
                onChanged: (value) => setState(() => _payment = value!),
              ),
              const SizedBox(height: 9),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: floraPlumLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: floraBorder),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Total (incl. ₱80 delivery)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      formatMoney(_total),
                      style: const TextStyle(
                        color: floraRose,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: const TextStyle(color: floraRose)),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
          child: FloraActionButton(
            label: _isSubmitting ? 'Placing order...' : 'Place Order',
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
      initialDate: _date ?? today,
      firstDate: today,
      lastDate: DateTime(today.year + 2),
    );
    if (selected != null) setState(() => _date = selected);
  }

  Future<void> _selectTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (selected != null) setState(() => _time = selected);
  }

  Future<void> _placeOrder() async {
    if (_street.text.trim().isEmpty || _date == null || _time == null) {
      setState(
        () => _error = 'Enter delivery details and choose a date and time.',
      );
      return;
    }
    final deliveryAt = DateTime(
      _date!.year,
      _date!.month,
      _date!.day,
      _time!.hour,
      _time!.minute,
    );
    final address =
        '$_region, $_province, $_city, $_barangay, ${_street.text.trim()}';
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await widget.onPlaceOrder(widget.lines, address, deliveryAt);
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(
          () => _error =
              error.message ?? 'Firebase request failed (${error.code}).',
        );
      }
    } on FirebaseDataException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}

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
    return Material(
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
    );
  }
}

class _DarkDropdown<T> extends StatelessWidget {
  const _DarkDropdown({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<T> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      dropdownColor: floraPlumLight,
      iconEnabledColor: floraInk,
      style: const TextStyle(color: floraInk, fontSize: 13),
      decoration: const InputDecoration(
        contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      items: options
          .map(
            (option) => DropdownMenuItem(value: option, child: Text('$option')),
          )
          .toList(),
      onChanged: onChanged,
    );
  }
}

class _CustomerOrdersPage extends StatelessWidget {
  const _CustomerOrdersPage({required this.orders});

  final List<FloraOrder> orders;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Text(
            'My Orders',
            style: TextStyle(
              color: floraInk,
              fontFamily: 'Georgia',
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: orders.isEmpty
              ? const Center(
                  child: Text(
                    'Your orders will appear here.',
                    style: TextStyle(color: floraMuted),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: orders.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 9),
                  itemBuilder: (context, index) =>
                      _CustomerOrderCard(order: orders[index]),
                ),
        ),
      ],
    );
  }
}

class _CustomerOrderCard extends StatelessWidget {
  const _CustomerOrderCard({required this.order});

  final FloraOrder order;

  @override
  Widget build(BuildContext context) {
    final order = this.order;
    final statusLabel = switch (order.status) {
      OrderStatus.placed => 'Pending',
      OrderStatus.preparing => 'Preparing',
      OrderStatus.ready => 'Pickup',
      OrderStatus.pickedUp => 'Shipped',
      OrderStatus.delivered => 'Delivered',
    };
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: floraPlumLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: floraBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${order.id}',
                  style: const TextStyle(
                    color: floraInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusBadge(label: statusLabel),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${order.lines.map((line) => line.product.name).join(', ')} - ${formatMoney(order.total)}',
            style: const TextStyle(color: floraMuted, fontSize: 12),
          ),
          const SizedBox(height: 9),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final label in [
                'Pending',
                'Preparing',
                'Pickup',
                'Shipped',
                'Delivered',
              ])
                Text(
                  label,
                  style: TextStyle(
                    color: label == statusLabel ? floraRose : floraMuted,
                    fontSize: 9,
                    fontWeight: label == statusLabel
                        ? FontWeight.w700
                        : FontWeight.w400,
                  ),
                ),
            ],
          ),
          if (order.status == OrderStatus.delivered) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Review form will be available soon.'),
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: floraRosePale,
                  foregroundColor: floraInk,
                ),
                child: const Text('Rate & Review'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: floraRosePale,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          label,
          style: const TextStyle(
            color: floraRose,
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

String _productImageAsset(FlowerProduct product) {
  return switch (product.category.toLowerCase()) {
    'roses' => 'assets/images/rose_arrangement.jpg',
    'tulips' => 'assets/images/tulip_arrangement.jpg',
    _ => 'assets/images/bouquet.jpg',
  };
}

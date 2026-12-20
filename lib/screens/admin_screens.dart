import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/sales_report.dart';
import 'admin_dashboard.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../widgets/common_widgets.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({
    required this.products,
    required this.orders,
    required this.onAddProduct,
    required this.onEditProduct,
    required this.onDeleteProduct,
    required this.onAdjustStock,
    required this.onAdvanceOrder,
    required this.onManageRiders,
    required this.name,
    required this.email,
    required this.onRename,
    required this.accountId,
    required this.onSignOut,
    super.key,
  });

  final List<FlowerProduct> products;
  final List<FloraOrder> orders;
  final void Function(BuildContext context) onAddProduct;
  final void Function(BuildContext context, FlowerProduct product)
  onEditProduct;
  final ValueChanged<FlowerProduct> onDeleteProduct;
  final void Function(FlowerProduct product, int change) onAdjustStock;
  final void Function(BuildContext, FloraOrder) onAdvanceOrder;
  final ValueChanged<BuildContext> onManageRiders;
  final String name, email, accountId;
  final Future<void> Function(String name) onRename;
  final VoidCallback onSignOut;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tab = 0;
  OrderFilter _orders = OrderFilter.all;
  bool _lowOnly = false;
  int _threshold = 5;
  SalesPeriod _period = SalesPeriod.week;
  DateTime? _reportStart;
  DateTime? _reportEnd;
  SharedPreferences? _prefs;
  String get _key => 'florist.${widget.accountId}';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _threshold = prefs.getInt('$_key.minimum') ?? 5;
      _period =
          SalesPeriod.values
              .where((p) => p.name == prefs.getString('$_key.period'))
              .firstOrNull ??
          SalesPeriod.week;
    });
  }

  void _navigate(
    int tab, {
    OrderFilter orders = OrderFilter.all,
    bool lowOnly = false,
  }) {
    setState(() {
      _tab = tab;
      _orders = orders;
      _lowOnly = lowOnly;
    });
  }

  Future<void> _setPeriod(SalesPeriod period) async {
    setState(() {
      _period = period;
      if (period != SalesPeriod.custom) {
        _reportStart = null;
        _reportEnd = null;
      }
    });
    await _prefs?.setString('$_key.period', period.name);
  }

  void _setReportRange(DateTimeRange range) {
    setState(() {
      _period = SalesPeriod.custom;
      _reportStart = range.start;
      _reportEnd = range.end;
    });
  }

  @override
  Widget build(BuildContext context) {
    final low = widget.products.where((p) => p.stock < _threshold).toList();
    final pages = [
      AdminDashboard(
        products: widget.products,
        orders: widget.orders,
        period: _period,
        onPeriod: _setPeriod,
        reportStart: _reportStart,
        reportEnd: _reportEnd,
        onReportRange: _setReportRange,
        lowCount: low.length,
        threshold: _threshold,
        onProducts: () => _navigate(1),
        onOrders: (filter) => _navigate(2, orders: filter),
        onLowStock: () => _navigate(3, lowOnly: true),
      ),
      _AdminProductsPage(
        products: widget.products,
        onAdd: widget.onAddProduct,
        onEdit: widget.onEditProduct,
        onDelete: widget.onDeleteProduct,
      ),
      _AdminOrdersPage(
        orders: widget.orders.where(_orders.matches).toList(),
        onAdvance: widget.onAdvanceOrder,
      ),
      _InventoryPage(
        products: _lowOnly ? low : widget.products,
        onAdjust: widget.onAdjustStock,
      ),
    ];
    final filtered =
        _tab == 2 && _orders != OrderFilter.all || _tab == 3 && _lowOnly;
    return Scaffold(
      body: SafeArea(
        child: ShopFrame(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        ['Dashboard', 'Products', 'Orders', 'Stock'][_tab],
                        style: displayStyle.copyWith(fontSize: 28),
                      ),
                    ),
                    if (_tab == 0)
                      IconButton.outlined(
                        tooltip: 'Manage Riders',
                        onPressed: () => widget.onManageRiders(context),
                        icon: const Icon(
                          Icons.delivery_dining,
                          color: floraRose,
                        ),
                      ),
                    if (_tab == 1)
                      IconButton.filled(
                        tooltip: 'Add product',
                        onPressed: () => widget.onAddProduct(context),
                        icon: const Icon(Icons.add),
                      ),
                    AdminMenu(
                      onManageRiders: () => widget.onManageRiders(context),
                      name: widget.name,
                      email: widget.email,
                      onRename: widget.onRename,
                      onSignOut: widget.onSignOut,
                    ),
                  ],
                ),
              ),
              if (filtered)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 18),
                    child: InputChip(
                      label: Text(
                        _tab == 2
                            ? _orders.label
                            : 'Below $_threshold in stock',
                      ),
                      onDeleted: () => _navigate(_tab),
                      deleteButtonTooltipMessage: 'Clear filter',
                    ),
                  ),
                ),
              Expanded(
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
                  child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]),
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _navigate,
        animationDuration: const Duration(milliseconds: 260),
        destinations: const [
          NavigationDestination(icon: FloraNavIcon('📊'), label: 'Dashboard'),
          NavigationDestination(icon: FloraNavIcon('🌺'), label: 'Products'),
          NavigationDestination(icon: FloraNavIcon('🧾'), label: 'Orders'),
          NavigationDestination(icon: FloraNavIcon('📋'), label: 'Stock'),
        ],
      ),
    );
  }
}

class _AdminProductsPage extends StatelessWidget {
  const _AdminProductsPage({
    required this.products,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  final List<FlowerProduct> products;
  final void Function(BuildContext context) onAdd;
  final void Function(BuildContext context, FlowerProduct product) onEdit;
  final ValueChanged<FlowerProduct> onDelete;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: products.isEmpty
          ? EmptyState(
              icon: Icons.spa_outlined,
              title: 'Your catalog starts here',
              message: 'Add your first arrangement with a photo, price and available stock.',
              action: FloraActionButton(
                label: 'Add your first product',
                onPressed: () => onAdd(context),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final product = products[index];
                return Card(
                  color: floraPlumLight,
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onEdit(context, product),
                    child: Column(
                      children: [
                        ListTile(
                          leading: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox.square(
                              dimension: 52,
                              child: BouquetImage(product),
                            ),
                          ),
                          title: Text(
                            product.name,
                            style: const TextStyle(
                              color: floraInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            product.category,
                            style: const TextStyle(color: floraMuted),
                          ),
                          trailing: IconTheme(
                            data: const IconThemeData(color: floraMuted),
                            child: PopupMenuButton<String>(
                              onSelected: (action) async {
                                if (action == 'Edit') onEdit(context, product);
                                if (action == 'Delete') {
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: const Text('Delete product?'),
                                      content: Text(
                                        'Remove ${product.name} from the shop?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(context, true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed == true && context.mounted) {
                                    onDelete(product);
                                  }
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'Edit',
                                  child: Text('Edit'),
                                ),
                                PopupMenuItem(
                                  value: 'Delete',
                                  child: Text('Delete'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(
                          indent: 16,
                          endIndent: 16,
                          color: floraBorder,
                          height: 1,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              _ProductValue(
                                Icons.sell_outlined,
                                formatMoney(product.price),
                              ),
                              const SizedBox(width: 24),
                              _ProductValue(
                                Icons.inventory_2_outlined,
                                '${product.stock} in stock',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _ProductValue extends StatelessWidget {
  const _ProductValue(this.icon, this.value);

  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Row(
      children: [
        Icon(icon, size: 18, color: floraRose),
        const SizedBox(width: 6),
        Expanded(
          child: FittedBox(
            alignment: Alignment.centerRight,
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: floraMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _InventoryPage extends StatelessWidget {
  const _InventoryPage({required this.products, required this.onAdjust});

  final List<FlowerProduct> products;
  final void Function(FlowerProduct product, int change) onAdjust;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: products.isEmpty
          ? const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'No products here',
              message: 'No inventory matches the current view.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, index) {
                final product = products[index];
                return Card(
                  color: floraPlumLight,
                  child: ListTile(
                    title: Text(
                      product.name,
                      style: const TextStyle(
                        color: floraInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Row(
                      children: [
                        IconButton(
                          tooltip: 'Decrease stock',
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            foregroundColor: floraRose,
                            disabledForegroundColor: floraBorder,
                          ),
                          onPressed: product.stock > 0
                              ? () => onAdjust(product, -1)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        IconButton(
                          tooltip: 'Increase stock',
                          visualDensity: VisualDensity.compact,
                          style: IconButton.styleFrom(
                            foregroundColor: floraRose,
                            disabledForegroundColor: floraBorder,
                          ),
                          onPressed: product.stock >= 9999
                              ? null
                              : () => onAdjust(product, 1),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                        Expanded(
                          child: Text(
                            product.stock == 0
                                ? 'Out of stock'
                                : '${product.stock} available',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              color: floraMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _AdminOrdersPage extends StatelessWidget {
  const _AdminOrdersPage({required this.orders, required this.onAdvance});

  final List<FloraOrder> orders;
  final void Function(BuildContext, FloraOrder) onAdvance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: orders.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'No orders match the current view.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => OrderCard(
                order: orders[index],
                action:
                    orders[index].status == OrderStatus.placed ||
                        orders[index].needsAssignment
                    ? OutlinedButton(
                        onPressed: () => onAdvance(context, orders[index]),
                        child: Text(
                          orders[index].status == OrderStatus.placed
                              ? 'Start preparing'
                              : 'Assign rider',
                        ),
                      )
                    : null,
              ),
            ),
    );
  }
}

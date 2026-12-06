import 'package:flutter/material.dart';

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
    required this.onSeedCatalog,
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
  final ValueChanged<FloraOrder> onAdvanceOrder;
  final ValueChanged<BuildContext> onSeedCatalog;
  final VoidCallback onSignOut;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      _AdminOverviewPage(
        products: widget.products,
        orders: widget.orders,
        onNavigate: (index) => setState(() => _tab = index),
        onSignOut: widget.onSignOut,
      ),
      _AdminProductsPage(
        products: widget.products,
        onAdd: widget.onAddProduct,
        onEdit: widget.onEditProduct,
        onDelete: widget.onDeleteProduct,
        onSeedCatalog: widget.onSeedCatalog,
      ),
      _AdminOrdersPage(orders: widget.orders, onAdvance: widget.onAdvanceOrder),
      _InventoryPage(products: widget.products, onAdjust: widget.onAdjustStock),
    ];
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(index: _tab, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Text('🏠', style: TextStyle(fontSize: 18)),
            selectedIcon: Text('🏠', style: TextStyle(fontSize: 18)),
            label: 'Overview',
          ),
          NavigationDestination(
            icon: Text('💐', style: TextStyle(fontSize: 18)),
            selectedIcon: Text('💐', style: TextStyle(fontSize: 18)),
            label: 'Products',
          ),
          NavigationDestination(
            icon: Text('📦', style: TextStyle(fontSize: 18)),
            selectedIcon: Text('📦', style: TextStyle(fontSize: 18)),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Text('🛒', style: TextStyle(fontSize: 18)),
            selectedIcon: Text('🛒', style: TextStyle(fontSize: 18)),
            label: 'Inventory',
          ),
        ],
      ),
    );
  }
}

class _AdminOverviewPage extends StatelessWidget {
  const _AdminOverviewPage({
    required this.products,
    required this.orders,
    required this.onNavigate,
    required this.onSignOut,
  });

  final List<FlowerProduct> products;
  final List<FloraOrder> orders;
  final ValueChanged<int> onNavigate;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final revenue = orders.fold<double>(0, (sum, order) => sum + order.total);
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
      children: [
        Row(
          children: [
            const Expanded(child: RoleHeader(title: 'Dashboard')),
            IconButton(
              tooltip: 'Sign out',
              onPressed: () => confirmSignOut(context, onSignOut),
              icon: const Icon(Icons.logout),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                label: 'Products',
                value: '${products.length}',
                icon: Icons.local_florist_outlined,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: MetricCard(
                label: 'Orders',
                value: '${orders.length}',
                icon: Icons.receipt_long_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                label: 'To prepare',
                value:
                    '${orders.where((order) => order.status == OrderStatus.placed || order.status == OrderStatus.preparing).length}',
                icon: Icons.pending_actions,
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: MetricCard(
                label: 'Sales (demo)',
                value: formatMoney(revenue),
                icon: Icons.trending_up,
              ),
            ),
          ],
        ),
        const SizedBox(height: 23),
        Text('Quick actions', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        QuickActionTile(
          icon: Icons.add_circle_outline,
          title: 'Add a product',
          subtitle: 'Create a new flower listing',
          onTap: () => onNavigate(1),
        ),
        QuickActionTile(
          icon: Icons.receipt_long_outlined,
          title: 'Manage orders',
          subtitle: 'Review and prepare customer orders',
          onTap: () => onNavigate(2),
        ),
        QuickActionTile(
          icon: Icons.inventory_2_outlined,
          title: 'Check inventory',
          subtitle: 'Update flower stock quantities',
          onTap: () => onNavigate(3),
        ),
      ],
    );
  }
}

class _AdminProductsPage extends StatelessWidget {
  const _AdminProductsPage({
    required this.products,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onSeedCatalog,
  });

  final List<FlowerProduct> products;
  final void Function(BuildContext context) onAdd;
  final void Function(BuildContext context, FlowerProduct product) onEdit;
  final ValueChanged<FlowerProduct> onDelete;
  final ValueChanged<BuildContext> onSeedCatalog;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Products'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: () => onAdd(context),
              icon: const Icon(Icons.add, size: 19),
              label: const Text('Add product'),
            ),
          ),
        ],
      ),
      body: products.isEmpty
          ? EmptyState(
              icon: Icons.spa_outlined,
              title: 'Your catalog starts here',
              message: 'Add your own listings or load a starter catalog with example prices and stock.',
              action: Column(
                children: [
                  FloraActionButton(
                    label: 'Add your first product',
                    onPressed: () => onAdd(context),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => onSeedCatalog(context),
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Load starter catalog'),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final product = products[index];
                return Card(
                  color: Colors.white,
                  child: ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: floraRosePale,
                      child: Icon(Icons.local_florist, color: floraRose),
                    ),
                    title: Text(
                      product.name,
                      style: const TextStyle(
                        color: floraPlum,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${product.category} - ${formatMoney(product.price)} - ${product.stock} in stock',
                      style: const TextStyle(color: floraBorder),
                    ),
                    trailing: IconTheme(
                      data: const IconThemeData(color: floraPlumLight),
                      child: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'Edit') onEdit(context, product);
                          if (action == 'Delete') onDelete(product);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'Edit', child: Text('Edit')),
                          PopupMenuItem(value: 'Delete', child: Text('Delete')),
                        ],
                      ),
                    ),
                    onTap: () => onEdit(context, product),
                  ),
                );
              },
            ),
    );
  }
}

class _InventoryPage extends StatelessWidget {
  const _InventoryPage({required this.products, required this.onAdjust});

  final List<FlowerProduct> products;
  final void Function(FlowerProduct product, int change) onAdjust;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Inventory')),
      body: products.isEmpty
          ? const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: 'No inventory to track',
              message: 'Products you add will appear here for stock updates.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: products.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, index) {
                final product = products[index];
                return Card(
                  color: Colors.white,
                  child: ListTile(
                    title: Text(
                      product.name,
                      style: const TextStyle(
                        color: floraPlum,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      product.stock == 0
                          ? 'Out of stock'
                          : '${product.stock} available',
                      style: const TextStyle(color: floraBorder),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Decrease stock',
                          style: IconButton.styleFrom(
                            foregroundColor: floraPlumLight,
                            disabledForegroundColor: floraBorder,
                          ),
                          onPressed: product.stock > 0
                              ? () => onAdjust(product, -1)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          '${product.stock}',
                          style: const TextStyle(
                            color: floraPlum,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Increase stock',
                          style: IconButton.styleFrom(
                            foregroundColor: floraPlumLight,
                            disabledForegroundColor: floraBorder,
                          ),
                          onPressed: () => onAdjust(product, 1),
                          icon: const Icon(Icons.add_circle_outline),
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
  final ValueChanged<FloraOrder> onAdvance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: orders.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'Customer orders will show here when they are placed.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => OrderCard(
                order: orders[index],
                action:
                    orders[index].status == OrderStatus.placed ||
                        orders[index].status == OrderStatus.preparing
                    ? OutlinedButton(
                        onPressed: () => onAdvance(orders[index]),
                        child: Text(
                          orders[index].status == OrderStatus.placed
                              ? 'Start preparing'
                              : 'Ready for pickup',
                        ),
                      )
                    : null,
              ),
            ),
    );
  }
}

class ProductEditorSheet extends StatefulWidget {
  const ProductEditorSheet({
    required this.product,
    required this.onSave,
    super.key,
  });

  final FlowerProduct? product;
  final void Function(
    String name,
    String category,
    String description,
    double price,
    int stock,
  )
  onSave;

  @override
  State<ProductEditorSheet> createState() => _ProductEditorSheetState();
}

class _ProductEditorSheetState extends State<ProductEditorSheet> {
  late final _name = TextEditingController(text: widget.product?.name);
  late final _description = TextEditingController(
    text: widget.product?.description,
  );
  late final _price = TextEditingController(
    text: widget.product?.price.toString(),
  );
  late final _stock = TextEditingController(
    text: widget.product?.stock.toString(),
  );
  String _category = 'Roses';
  String? _error;

  @override
  void initState() {
    super.initState();
    _category = widget.product?.category ?? 'Roses';
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final price = double.tryParse(_price.text.trim());
    final stock = int.tryParse(_stock.text.trim());
    if (name.isEmpty ||
        price == null ||
        price <= 0 ||
        stock == null ||
        stock < 0) {
      setState(
        () => _error = 'Enter a name, a price above zero, and valid stock.',
      );
      return;
    }
    widget.onSave(name, _category, _description.text.trim(), price, stock);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          18,
          22,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.product == null ? 'Add a product' : 'Edit product',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FloraInputField(
                controller: _name,
                label: 'Product name',
                icon: Icons.local_florist_outlined,
              ),
              const SizedBox(height: 11),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: fieldDecoration(
                  'Category',
                  Icons.category_outlined,
                ),
                items: const ['Roses', 'Tulips', 'Mixed', 'Other']
                    .map(
                      (category) => DropdownMenuItem(
                        value: category,
                        child: Text(category),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => _category = value ?? 'Roses'),
              ),
              const SizedBox(height: 11),
              FloraInputField(
                controller: _description,
                label: 'Description',
                icon: Icons.notes_outlined,
                maxLines: 2,
              ),
              const SizedBox(height: 11),
              Row(
                children: [
                  Expanded(
                    child: FloraInputField(
                      controller: _price,
                      label: 'Price',
                      icon: Icons.payments_outlined,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: FloraInputField(
                      controller: _stock,
                      label: 'Stock',
                      icon: Icons.inventory_2_outlined,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 18),
              FloraActionButton(
                label: widget.product == null ? 'Save product' : 'Save changes',
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

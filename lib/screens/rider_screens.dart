import 'package:flutter/material.dart';

import '../models/flora_models.dart';
import '../widgets/common_widgets.dart';

class RiderShell extends StatefulWidget {
  const RiderShell({
    required this.name,
    required this.email,
    required this.details,
    required this.onSave,
    required this.orders,
    required this.onAdvanceOrder,
    required this.onSignOut,
    super.key,
  });

  final String name;
  final String email;
  final ProfileDetails details;
  final SaveProfile onSave;
  final List<FloraOrder> orders;
  final void Function(BuildContext, FloraOrder) onAdvanceOrder;
  final VoidCallback onSignOut;

  @override
  State<RiderShell> createState() => _RiderShellState();
}

class _RiderShellState extends State<RiderShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final active =
        widget.orders
            .where(
              (order) =>
                  order.status == OrderStatus.ready ||
                  order.status == OrderStatus.accepted ||
                  order.status == OrderStatus.pickedUp,
            )
            .toList()
          ..sort((a, b) => a.deliveryAt.compareTo(b.deliveryAt));
    final pages = [
      _RiderOverviewPage(
        name: widget.name,
        orders: active,
        onAdvance: widget.onAdvanceOrder,
      ),
      _RiderHistoryPage(orders: widget.orders),
      ProfilePage(
        name: widget.name,
        email: widget.email,
        details: widget.details,
        onSave: widget.onSave,
        onSignOut: widget.onSignOut,
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: ShopFrame(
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
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        animationDuration: const Duration(milliseconds: 260),
        destinations: const [
          NavigationDestination(icon: FloraNavIcon('🛵'), label: 'Deliveries'),
          NavigationDestination(icon: FloraNavIcon('📍'), label: 'History'),
          NavigationDestination(icon: FloraNavIcon('👤'), label: 'Profile'),
        ],
      ),
    );
  }
}

class _RiderOverviewPage extends StatelessWidget {
  const _RiderOverviewPage({
    required this.name,
    required this.orders,
    required this.onAdvance,
  });

  final String name;
  final List<FloraOrder> orders;
  final void Function(BuildContext, FloraOrder) onAdvance;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rider deliveries')),
      body: orders.isEmpty
          ? EmptyState(
              icon: Icons.delivery_dining_outlined,
              title: 'All caught up, $name',
              message: 'Assigned deliveries will appear here when the florist marks an order ready.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: orders.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) {
                final order = orders[index];
                return OrderCard(
                  order: order,
                  action: FilledButton.icon(
                    onPressed: () => onAdvance(context, order),
                    icon: Icon(switch (order.status) {
                      OrderStatus.ready => Icons.local_shipping_outlined,
                      OrderStatus.pickedUp => Icons.add_a_photo_outlined,
                      _ => Icons.check,
                    }),
                    label: Text(
                      order.status == OrderStatus.ready
                          ? 'Accept delivery'
                          : order.status == OrderStatus.accepted
                          ? 'Pick up order'
                          : 'Mark delivered',
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _RiderHistoryPage extends StatelessWidget {
  const _RiderHistoryPage({required this.orders});

  final List<FloraOrder> orders;

  @override
  Widget build(BuildContext context) {
    final completed = orders
        .where((order) => order.status == OrderStatus.delivered)
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Delivery history')),
      body: completed.isEmpty
          ? const EmptyState(
              icon: Icons.history,
              title: 'No completed deliveries',
              message: 'Your completed drop-offs will be listed here.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: completed.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => OrderCard(order: completed[index]),
            ),
    );
  }
}

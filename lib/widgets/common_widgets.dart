import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';

class OrderCard extends StatelessWidget {
  const OrderCard({required this.order, this.action, super.key});

  final FloraOrder order;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final statusColor = order.status == OrderStatus.delivered
        ? const Color(0xFF468568)
        : floraRose;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: floraPlumLight,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: floraBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.id,
                  style: const TextStyle(
                    color: floraInk,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: floraRosePale,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  order.status.label,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            order.lines
                .map((line) => '${line.product.name} x ${line.quantity}')
                .join(', '),
            style: const TextStyle(color: floraMuted),
          ),
          const SizedBox(height: 5),
          Text(
            order.address,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: floraMuted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Customer: ${order.customer}',
                  style: const TextStyle(fontSize: 12, color: floraMuted),
                ),
              ),
              Text(
                formatMoney(order.total),
                style: const TextStyle(
                  color: floraRose,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (action != null) ...[
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ],
      ),
    );
  }
}

class CartItem extends StatelessWidget {
  const CartItem({
    required this.line,
    required this.onDecrease,
    required this.onIncrease,
    super.key,
  });

  final CartLine line;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Row(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: floraRosePale,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.local_florist, color: floraRose),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.product.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 5),
                Text(
                  formatMoney(line.product.price),
                  style: const TextStyle(color: floraMuted),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onDecrease,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          Text(
            '${line.quantity}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          IconButton(
            onPressed: line.quantity < line.product.stock ? onIncrease : null,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}

class TotalRow extends StatelessWidget {
  const TotalRow({
    required this.label,
    required this.amount,
    this.bold = false,
    super.key,
  });

  final String label;
  final double amount;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      color: bold ? floraInk : floraMuted,
      fontSize: bold ? 16 : 14,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(amount == 0 ? 'Free' : formatMoney(amount), style: style),
        ],
      ),
    );
  }
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    super.key,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: floraPlumLight,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: floraBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: floraRose, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: floraRose,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  textAlign: TextAlign.end,
                  style: const TextStyle(color: floraMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RoleHeader extends StatelessWidget {
  const RoleHeader({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) =>
      Text(title, style: Theme.of(context).textTheme.headlineSmall);
}

class QuickActionTile extends StatelessWidget {
  const QuickActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: floraPlumLight,
      margin: const EdgeInsets.only(bottom: 9),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: floraRosePale,
          child: Icon(icon, color: floraRose, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: floraMuted, fontSize: 12),
        ),
        trailing: onTap == null
            ? null
            : const Icon(Icons.chevron_right, color: floraMuted),
        onTap: onTap,
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: floraRosePale,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: floraRose, size: 34),
            ),
            const SizedBox(height: 17),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: floraMuted, height: 1.4),
            ),
            if (action != null) ...[
              const SizedBox(height: 18),
              SizedBox(width: double.infinity, child: action),
            ],
          ],
        ),
      ),
    );
  }
}

class DemoAccountTile extends StatelessWidget {
  const DemoAccountTile({
    required this.account,
    required this.onTap,
    super.key,
  });

  final DemoAccount account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (account.role) {
      AccountRole.admin => Icons.storefront_outlined,
      AccountRole.customer => Icons.person_outline,
      AccountRole.rider => Icons.delivery_dining_outlined,
    };
    return Material(
      color: floraPlumLight,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: floraRosePale,
                child: Icon(icon, color: floraRose, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${account.name} demo',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: floraInk,
                      ),
                    ),
                    Text(
                      account.email,
                      style: const TextStyle(color: floraMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios, size: 14, color: floraMuted),
            ],
          ),
        ),
      ),
    );
  }
}

class FloraInputField extends StatelessWidget {
  const FloraInputField({
    this.controller,
    required this.label,
    required this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.maxLines = 1,
    this.onChanged,
    this.prefix,
    this.textAlign = TextAlign.start,
    super.key,
  });

  final TextEditingController? controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final Widget? prefix;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      maxLines: obscureText ? 1 : maxLines,
      textAlign: textAlign,
      textAlignVertical: TextAlignVertical.center,
      onChanged: onChanged,
      decoration: fieldDecoration(label, icon, prefix: prefix),
    );
  }
}

class FloraActionButton extends StatefulWidget {
  const FloraActionButton({
    required this.label,
    required this.onPressed,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  State<FloraActionButton> createState() => FloraActionButtonState();
}

class FloraActionButtonState extends State<FloraActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return AnimatedScale(
      scale: _pressed ? .975 : 1,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Material(
        color: enabled ? floraRose : const Color(0xFF6D555F),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: widget.onPressed,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: Center(
              child: Text(
                widget.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FlowerMark extends StatelessWidget {
  const FlowerMark({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFFF9E8ED), Color(0xFFEBC4D1)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: floraRose.withValues(alpha: .12),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Icon(
        Icons.local_florist_rounded,
        color: floraRose,
        size: size * .58,
      ),
    );
  }
}

class FlowerArt extends StatelessWidget {
  const FlowerArt({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF7E4E8), Color(0xFFE7CBD4), Color(0xFFC9A4B5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(child: FlowerMark(size: 78)),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({required this.name, required this.onSignOut, super.key});

  final String name;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(22),
      children: [
        const SizedBox(height: 14),
        const Center(child: FlowerMark(size: 84)),
        const SizedBox(height: 12),
        Center(
          child: Text(name, style: Theme.of(context).textTheme.headlineSmall),
        ),
        const Center(
          child: Text(
            'FloraLuxe demo account',
            style: TextStyle(color: floraMuted),
          ),
        ),
        const SizedBox(height: 28),
        const QuickActionTile(
          icon: Icons.location_on_outlined,
          title: 'Delivery address',
          subtitle: 'Added during checkout',
        ),
        const QuickActionTile(
          icon: Icons.support_agent_outlined,
          title: 'Help & support',
          subtitle: 'Local demo preview',
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          onPressed: () => confirmSignOut(context, onSignOut),
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
          style: OutlinedButton.styleFrom(
            foregroundColor: floraInk,
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ],
    );
  }
}

InputDecoration fieldDecoration(String label, IconData icon, {Widget? prefix}) {
  return InputDecoration(
    labelText: label,
    prefixIcon: prefix ?? Icon(icon, size: 20, color: floraRose),
    prefixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 48),
    filled: true,
    fillColor: floraPlumLight,
    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: floraBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: floraBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: floraRose, width: 1.5),
    ),
  );
}

Future<void> confirmSignOut(
  BuildContext context,
  VoidCallback onSignOut,
) async {
  final confirm = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Sign out?'),
      content: const Text('You can sign back in to any demo account.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Sign out'),
        ),
      ],
    ),
  );
  if (confirm == true) onSignOut();
}

String formatMoney(double amount) => '₱${amount.toStringAsFixed(0)}';

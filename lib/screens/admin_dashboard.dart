import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../services/sales_report.dart';
import '../widgets/common_widgets.dart';

const _lilac = Color(0xFFC8B4FF);
const _apricot = Color(0xFFFFC58F);
const _sky = Color(0xFF99D5FF);

enum OrderFilter {
  all('All orders'),
  prepare('To prepare'),
  delivered('Delivered');

  const OrderFilter(this.label);
  final String label;
  bool matches(FloraOrder order) => switch (this) {
    all => true,
    prepare => order.toPrepare,
    delivered => order.status == OrderStatus.delivered,
  };
}

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({
    super.key,
    required this.products,
    required this.orders,
    required this.onOrders,
    required this.onProducts,
    required this.onLowStock,
    required this.lowCount,
    required this.threshold,
    required this.period,
    required this.onPeriod,
    this.reportStart,
    this.reportEnd,
    required this.onReportRange,
  });
  final List<FlowerProduct> products;
  final List<FloraOrder> orders;
  final VoidCallback onProducts, onLowStock;
  final ValueChanged<OrderFilter> onOrders;
  final int lowCount, threshold;
  final SalesPeriod period;
  final ValueChanged<SalesPeriod> onPeriod;
  final DateTime? reportStart, reportEnd;
  final ValueChanged<DateTimeRange> onReportRange;
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  bool _exporting = false;
  Future<void> _export(SalesReport report) async {
    setState(() => _exporting = true);
    try {
      final result = await FilePicker.saveFile(
        fileName:
            'FloraLuxe-sales-${report.period.name}-${reportDate(report.asOf)}.pdf',
        dialogTitle: 'Save sales report',
        mimeType: 'application/pdf',
        bytes: await buildSalesPdf(report),
      );
      if (mounted && (result != null || kIsWeb)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              kIsWeb ? 'PDF download started' : 'Sales report saved',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to save the PDF. Try another location.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _chooseReportRange() async {
    final now = DateTime.now();
    final days = widget.period.days ?? 7;
    final initial = widget.reportStart != null && widget.reportEnd != null
        ? DateTimeRange(start: widget.reportStart!, end: widget.reportEnd!)
        : DateTimeRange(
            start: DateTime(now.year, now.month, now.day - days + 1),
            end: now,
          );
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: initial,
      helpText: 'SELECT SALES PERIOD',
      saveText: 'APPLY',
    );
    if (mounted && range != null) widget.onReportRange(range);
  }

  Future<void> _showSalesFilter(SalesReport report) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Filter sales trend and report',
                style: displayStyle.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 6),
              Text(report.label, style: const TextStyle(color: floraMuted)),
              const SizedBox(height: 14),
              for (final period in [
                SalesPeriod.week,
                SalesPeriod.month,
                SalesPeriod.all,
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AnimatedScale(
                    scale: widget.period == period ? 1 : .985,
                    duration: const Duration(milliseconds: 180),
                    child: OutlinedButton.icon(
                      onPressed: () {
                        widget.onPeriod(period);
                        Navigator.pop(sheetContext);
                      },
                      icon: Icon(
                        widget.period == period
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: widget.period == period ? floraRose : floraMuted,
                      ),
                      label: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(period.label),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(sheetContext);
                  await _chooseReportRange();
                },
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Choose custom dates'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orders = widget.orders;
    final report = SalesReport(
      orders,
      widget.period,
      DateTime.now(),
      start: widget.reportStart,
      end: widget.reportEnd,
    );
    final gross = orders
        .where(OrderFilter.delivered.matches)
        .fold<double>(0, (sum, o) => sum + o.total);
    final ranking = report.ranking;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: _Metric(
                label: 'Products',
                value: '${widget.products.length}',
                color: floraRose,
                icon: Icons.local_florist_outlined,
                onTap: widget.onProducts,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Metric(
                label: 'Orders',
                value: '${orders.length}',
                color: _lilac,
                icon: Icons.receipt_long_outlined,
                onTap: () => widget.onOrders(OrderFilter.all),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _Metric(
                label: 'To prepare',
                value: '${orders.where(OrderFilter.prepare.matches).length}',
                color: _apricot,
                icon: Icons.pending_actions_outlined,
                onTap: () => widget.onOrders(OrderFilter.prepare),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Metric(
                label: 'Delivered sales',
                value: formatMoney(gross),
                color: floraSage,
                icon: Icons.trending_up_rounded,
                onTap: () => widget.onOrders(OrderFilter.delivered),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Sales trend',
                        style: displayStyle.copyWith(fontSize: 20),
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: 'Filter sales trend',
                      onPressed: () => _showSalesFilter(report),
                      icon: const Icon(Icons.calendar_month_outlined, size: 20),
                    ),
                  ],
                ),
                Text(
                  report.label,
                  style: const TextStyle(color: floraMuted, fontSize: 13),
                ),
                const SizedBox(height: 12),
                _DailySalesChart(report),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                'Sales report',
                style: displayStyle.copyWith(fontSize: 23),
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: floraBorder),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: () => _showSalesFilter(report),
              icon: const Icon(Icons.filter_alt_outlined, size: 18),
              label: const Text('Filter'),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: _exporting ? 'Preparing PDF' : 'Export PDF',
              style: IconButton.styleFrom(
                side: const BorderSide(color: floraBorder),
              ),
              onPressed: _exporting ? null : () => _export(report),
              icon: _exporting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.picture_as_pdf_outlined, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: .985, end: 1).animate(animation),
              child: child,
            ),
          ),
          child: Card(
            key: ValueKey(report.label),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<SalesPeriod>(
                    style: SegmentedButton.styleFrom(
                      selectedForegroundColor: floraPlum,
                      selectedBackgroundColor: floraRose,
                      foregroundColor: floraMuted,
                      side: const BorderSide(color: floraBorder),
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                    ),
                    segments: [
                      for (final item in [
                        SalesPeriod.week,
                        SalesPeriod.month,
                        SalesPeriod.all,
                      ])
                        ButtonSegment(
                          value: item,
                          label: Text(
                            item.label,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                    emptySelectionAllowed: true,
                    selected: widget.period == SalesPeriod.custom
                        ? {}
                        : {widget.period},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) {
                      if (selection.isNotEmpty) {
                        widget.onPeriod(selection.single);
                      }
                    },
                  ),
                  const SizedBox(height: 18),
                  _ReportRow(
                    'Total collected',
                    formatMoney(report.gross),
                    highlight: true,
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: report.gross == 0
                          ? 0
                          : report.merchandise / report.gross,
                      minHeight: 8,
                      color: floraSage,
                      backgroundColor: report.gross == 0 ? floraBorder : _lilac,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _ReportRow(
                    'Flower sales',
                    formatMoney(report.merchandise),
                    color: floraSage,
                  ),
                  _ReportRow(
                    'Delivery fees',
                    formatMoney(report.fees),
                    color: _lilac,
                  ),
                  _ReportRow(
                    'Average order',
                    formatMoney(report.average),
                    color: _sky,
                  ),
                  const Divider(height: 26, color: floraBorder),
                  _ReportRow(
                    'Delivered',
                    '${report.delivered.length}',
                    icon: Icons.local_shipping_outlined,
                    color: floraSage,
                  ),
                  _ReportRow(
                    'Items sold',
                    '${report.itemCount}',
                    icon: Icons.shopping_bag_outlined,
                    color: _apricot,
                  ),
                  _ReportRow(
                    'Customers',
                    '${report.customers}',
                    icon: Icons.people_outline,
                    color: _sky,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            leading: const Icon(Icons.inventory_2_outlined, color: _apricot),
            title: const Text(
              'Low stock',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text('Below ${widget.threshold} units'),
            trailing: Text(
              '${widget.lowCount}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: _apricot,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            onTap: widget.onLowStock,
          ),
        ),
        const SizedBox(height: 20),
        Text('Best sellers', style: displayStyle.copyWith(fontSize: 22)),
        if (ranking.isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Delivered products will appear here for the selected period.',
              style: TextStyle(color: floraMuted),
            ),
          ),
        for (final entry in ranking.take(5)) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text(entry.key)),
              Text(
                '${entry.value} sold',
                textAlign: TextAlign.right,
                style: const TextStyle(color: floraRose),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: entry.value / ranking.first.value,
            backgroundColor: floraRosePale,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
      ],
    );
  }
}

class _DailySalesChart extends StatelessWidget {
  const _DailySalesChart(this.report);
  final SalesReport report;

  @override
  Widget build(BuildContext context) {
    final totals = <String, double>{};
    for (final order in report.delivered) {
      final key = reportDate(order.salesDate);
      totals[key] = (totals[key] ?? 0) + order.total;
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (entries.isEmpty) {
      return const SizedBox(
        height: 120,
        child: Center(
          child: Text(
            'No sales data for this period.',
            style: TextStyle(color: floraMuted),
          ),
        ),
      );
    }
    final maxValue = entries
        .map((entry) => entry.value)
        .reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 150,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.max(54.0, constraints.maxWidth / entries.length);
          return ListView.builder(
            key: ValueKey(report.label),
            scrollDirection: Axis.horizontal,
            reverse: true,
            itemExtent: width,
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final entry = entries[entries.length - 1 - index];
              return Tooltip(
                message: '${entry.key} · ${formatMoney(entry.value)}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatMoney(entry.value),
                          style: const TextStyle(
                            color: floraInk,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 350),
                        height: maxValue == 0
                            ? 8
                            : 96 * (entry.value / maxValue),
                        constraints: const BoxConstraints(minHeight: 8),
                        decoration: BoxDecoration(
                          color: floraRose,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        entry.key.substring(5),
                        style: const TextStyle(color: floraMuted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow(
    this.label,
    this.value, {
    this.color,
    this.icon = Icons.circle,
    this.highlight = false,
  });
  final String label, value;
  final Color? color;
  final IconData icon;
  final bool highlight;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        if (color != null) ...[
          SizedBox(
            width: 18,
            child: Icon(
              icon,
              color: color,
              size: icon == Icons.circle ? 9 : 18,
            ),
          ),
          const SizedBox(width: 9),
        ],
        Expanded(
          child: Text(label, style: const TextStyle(color: floraMuted)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: highlight ? 28 : 14,
                fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
    required this.onTap,
  });
  final String label, value;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: 31,
                      child: FittedBox(
                        alignment: Alignment.centerRight,
                        fit: BoxFit.scaleDown,
                        child: Text(
                          value,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        label,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: floraMuted,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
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

class AdminMenu extends StatelessWidget {
  const AdminMenu({
    super.key,
    required this.name,
    required this.email,
    required this.onRename,
    required this.onSignOut,
    required this.onManageRiders,
  });
  final String name, email;
  final Future<void> Function(String) onRename;
  final VoidCallback onSignOut, onManageRiders;
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'My Profile',
    position: PopupMenuPosition.under,
    color: floraPlumLight,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: floraBorder),
    ),
    onSelected: (choice) {
      if (choice == 'riders') {
        onManageRiders();
      } else if (choice == 'logout') {
        confirmSignOut(context, onSignOut);
      } else if (choice == 'profile') {
        showDialog<void>(
          context: context,
          builder: (_) =>
              _ProfileDialog(name: name, email: email, onRename: onRename),
        );
      }
    },
    itemBuilder: (_) => [
      PopupMenuItem(
        enabled: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: const TextStyle(
                color: floraInk,
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const Text(
              'Admin · Florist',
              style: TextStyle(color: floraMuted, fontSize: 12),
            ),
          ],
        ),
      ),
      const PopupMenuDivider(),
      for (final entry in [
        ('profile', 'My profile', Icons.person_outline, floraRose),
        ('riders', 'Manage Riders', Icons.delivery_dining, floraRose),
        ('logout', 'Sign out', Icons.logout, _apricot),
      ])
        PopupMenuItem(
          value: entry.$1,
          child: Row(
            children: [
              Icon(entry.$3, color: entry.$4, size: 20),
              const SizedBox(width: 12),
              Text(entry.$2),
            ],
          ),
        ),
    ],
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: floraRosePale,
            child: Text(
              name.trim().isEmpty
                  ? 'A'
                  : name.trim().characters.first.toUpperCase(),
              style: const TextStyle(
                color: floraRose,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Icon(Icons.keyboard_arrow_down, color: floraMuted, size: 20),
        ],
      ),
    ),
  );
}

class _ProfileDialog extends StatefulWidget {
  const _ProfileDialog({
    required this.name,
    required this.email,
    required this.onRename,
  });
  final String name, email;
  final Future<void> Function(String) onRename;
  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  late String name = widget.name;
  String phone = '';
  bool notifications = true;
  bool busy = false;
  String? error;
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('My profile'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircleAvatar(
          radius: 32,
          backgroundColor: floraRosePale,
          child: Icon(Icons.storefront_outlined, color: floraRose, size: 32),
        ),
        const SizedBox(height: 10),
        const Text(
          'Admin · Florist',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        Text(
          widget.email,
          style: const TextStyle(color: floraMuted),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 22),
        TextFormField(
          initialValue: name,
          maxLength: 60,
          enabled: !busy,
          decoration: fieldDecoration('Display name', Icons.person_outline),
          onChanged: (v) => setState(() => name = v.trim()),
        ),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: widget.email,
          enabled: false,
          decoration: fieldDecoration('Email address', Icons.mail_outline),
        ),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: 'Admin · Florist',
          enabled: false,
          decoration: fieldDecoration('Account role', Icons.badge_outlined),
        ),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: phone,
          enabled: !busy,
          keyboardType: TextInputType.phone,
          decoration: fieldDecoration('Phone number', Icons.phone_outlined),
          onChanged: (v) => setState(() => phone = v),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: floraRose,
          title: const Text(
            'Order notifications',
            style: TextStyle(color: floraInk),
          ),
          subtitle: const Text(
            'Receive updates for new and delivered orders',
            style: TextStyle(color: floraMuted),
          ),
          value: notifications,
          onChanged: busy
              ? null
              : (value) => setState(() => notifications = value),
        ),
        if (error != null)
          Text(error!, style: const TextStyle(color: floraRose)),
      ],
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy || name.isEmpty
            ? null
            : () async {
                setState(() => busy = true);
                try {
                  await widget.onRename(name);
                  if (context.mounted) Navigator.pop(context);
                } catch (_) {
                  if (mounted) {
                    setState(() {
                      busy = false;
                      error = 'Could not save your name. Please try again.';
                    });
                  }
                }
              },
        child: const Text('Save profile'),
      ),
    ],
  );
}

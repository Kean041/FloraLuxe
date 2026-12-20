import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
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
        ? floraSage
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
                  '#${order.id}',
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
          LinearProgressIndicator(
            value: (order.status.index + 1) / OrderStatus.values.length,
            backgroundColor: floraBorder,
            color: statusColor,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.schedule_outlined, color: floraRose, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${MaterialLocalizations.of(context).formatMediumDate(order.deliveryAt)} · ${TimeOfDay.fromDateTime(order.deliveryAt).format(context)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            order.address,
            style: const TextStyle(color: floraMuted, height: 1.45),
          ),
          const SizedBox(height: 6),
          Text(
            'Ordered by ${order.customer}',
            style: const TextStyle(color: floraMuted),
          ),
          if (order.riderName != null)
            Text(
              'Rider · ${order.riderName}',
              style: const TextStyle(color: floraMuted),
            ),
          const Divider(height: 26),
          for (final line in order.lines) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    line.product.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  '× ${line.quantity}',
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            if (line.product.id.startsWith('custom_'))
              Text(
                line.product.description,
                style: const TextStyle(color: floraMuted, height: 1.5),
              ),
            const SizedBox(height: 6),
          ],
          if (order.paymentReference case final reference?)
            SelectableText(
              'FloraLuxe reference · $reference',
              style: const TextStyle(color: floraMuted),
            ),
          TotalRow(
            label: order.paymentMethod.label,
            amount: order.total,
            bold: true,
          ),
          if (order.status == OrderStatus.delivered &&
              order.loadDeliveryProof != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_outlined),
              label: const Text('View proof of delivery'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => _DeliveryPhotoViewer(order: order),
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 12),
            Align(alignment: Alignment.centerRight, child: action),
          ],
        ],
      ),
    );
  }
}

class _DeliveryPhotoViewer extends StatefulWidget {
  const _DeliveryPhotoViewer({required this.order});
  final FloraOrder order;

  @override
  State<_DeliveryPhotoViewer> createState() => _DeliveryPhotoViewerState();
}

class _DeliveryPhotoViewerState extends State<_DeliveryPhotoViewer> {
  late Future<Uint8List> _photo = widget.order.loadDeliveryProof!();

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final delivered = order.deliveredAt?.toLocal();
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          leading: const CloseButton(),
          title: const Text('Proof of delivery'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: FutureBuilder<Uint8List>(
                  future: _photo,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Could not load the delivery photo.'),
                            TextButton.icon(
                              icon: const Icon(Icons.refresh),
                              label: const Text('Try again'),
                              onPressed: () => setState(() {
                                _photo = order.loadDeliveryProof!();
                              }),
                            ),
                          ],
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return InteractiveViewer(
                      child: Image.memory(
                        snapshot.requireData,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.contain,
                        semanticLabel: 'Delivery photo for #${order.id}',
                        errorBuilder: (_, _, _) => const Center(
                          child: Text('The photo is unreadable.'),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Text(
                      ['#${order.id}', ?order.riderName].join(' · '),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (delivered != null)
                      Text(
                        'Delivered ${MaterialLocalizations.of(context).formatShortDate(delivered)} · ${TimeOfDay.fromDateTime(delivered).format(context)}',
                        style: const TextStyle(color: floraMuted),
                        textAlign: TextAlign.center,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Brand extends StatelessWidget {
  const Brand({this.height = 150, super.key});

  final double height;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/floraluxe_logo_transparent.png',
    cacheWidth: 512,
    height: height,
    fit: BoxFit.contain,
  );
}

class BouquetImage extends StatelessWidget {
  const BouquetImage(this.product, {super.key});
  final FlowerProduct product;
  @override
  Widget build(BuildContext context) {
    final name = product.name.toLowerCase();
    final asset = switch (product.category.toLowerCase()) {
      'roses' when name.contains('pink') => 'blush',
      'roses' when name.contains('breath') => 'mini',
      'roses' => 'red',
      'sunflowers' => 'sunflowers',
      'lilies' => 'lilies',
      'tulips' => 'tulips',
      'orchids' => 'orchids',
      'custom' => 'custom',
      _ => 'pastel',
    };
    final photo = product.photo;
    if (photo != null) {
      return Image.memory(
        photo,
        cacheWidth: 500,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => Image.asset(
          'assets/images/$asset.jpg',
          cacheWidth: 500,
          fit: BoxFit.cover,
        ),
      );
    }
    if (product.photoAsset != null) {
      return Image.asset(
        'assets/images/${product.photoAsset}.jpg',
        fit: BoxFit.cover,
        cacheWidth: 500,
        excludeFromSemantics: true,
      );
    }
    return Image.asset(
      'assets/images/$asset.jpg',
      cacheWidth: 500,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
  }
}

class ShopFrame extends StatelessWidget {
  const ShopFrame({required this.child, this.maxWidth = 760, super.key});
  final Widget child;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: child,
    ),
  );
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
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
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
    this.maxLength,
    this.suffix,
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
  final Widget? suffix;
  final int? maxLength;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      maxLines: obscureText ? 1 : maxLines,
      textAlign: textAlign,
      textAlignVertical: maxLines > 1 && textAlign != TextAlign.center
          ? TextAlignVertical.top
          : TextAlignVertical.center,
      onChanged: onChanged,
      maxLength: maxLength,
      decoration: fieldDecoration(label, icon, prefix: prefix).copyWith(
        suffixIcon: suffix,
        suffixIconConstraints: textAlign == TextAlign.center
            ? const BoxConstraints(minWidth: 42)
            : null,
      ),
    );
  }
}

class FloraPressScale extends StatefulWidget {
  const FloraPressScale({required this.child, this.enabled = true, super.key});

  final Widget child;
  final bool enabled;

  @override
  State<FloraPressScale> createState() => _FloraPressScaleState();
}

class _FloraPressScaleState extends State<FloraPressScale> {
  bool _hovered = false;
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!mounted || !widget.enabled) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) {
      if (widget.enabled) setState(() => _hovered = true);
    },
    onExit: (_) {
      if (mounted) {
        setState(() {
          _hovered = false;
          _pressed = false;
        });
      }
    },
    child: Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: !widget.enabled
            ? 1
            : _pressed
            ? .965
            : _hovered
            ? 1.012
            : 1,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    ),
  );
}

class FloraActionButton extends StatelessWidget {
  const FloraActionButton({
    required this.label,
    required this.onPressed,
    super.key,
  });
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => FloraPressScale(
    enabled: onPressed != null,
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 54),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    ),
  );
}

class FlowerMark extends StatelessWidget {
  const FlowerMark({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Image.asset(
      'assets/images/floraluxe_logo_transparent.png',
      fit: BoxFit.contain,
    ),
  );
}

Uint8List _avatarBytes(Uint8List bytes) {
  final input = img.decodeImage(bytes, frame: 0);
  if (input == null) throw const FormatException();
  final photo = img.copyResizeCropSquare(img.bakeOrientation(input), size: 320);
  photo.exif.clear();
  final jpeg = img.encodeJpg(photo, quality: 82);
  if (jpeg.length > 200000) throw const FormatException();
  return jpeg;
}

class ProfileDialog extends StatefulWidget {
  const ProfileDialog({
    super.key,
    this.rider = false,
    required this.name,
    required this.email,
    required this.details,
    required this.onSave,
  });

  final bool rider;
  final String name, email;
  final ProfileDetails details;
  final SaveProfile onSave;

  @override
  State<ProfileDialog> createState() => ProfileDialogState();
}

class ProfileDialogState extends State<ProfileDialog> {
  late final TextEditingController _name;
  final TextEditingController _phone = TextEditingController();
  bool _notifications = true;
  Uint8List? _photo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.name);
    _phone.text = widget.details.phone;
    _photo = widget.details.photo;
    _notifications = widget.details.notifications;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    setState(() => _busy = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
      );
      if (file == null) return;
      final photo = await compute(_avatarBytes, await file.readAsBytes());
      if (mounted) setState(() => _photo = photo);
    } catch (_) {
      if (mounted) {
        await showFloraError(
          context,
          'Could not open this photo. Check gallery access or choose another image.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('My Profile'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: floraRosePale,
              backgroundImage: _photo == null ? null : MemoryImage(_photo!),
              child: _photo == null
                  ? const Icon(Icons.person_outline, size: 42, color: floraRose)
                  : null,
            ),
            Positioned(
              right: -4,
              bottom: -4,
              child: IconButton.filled(
                tooltip: 'Add or update photo',
                onPressed: _busy ? null : _pickPhoto,
                icon: const Icon(Icons.camera_alt_outlined, size: 18),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        FloraInputField(
          controller: _name,
          label: 'Display name',
          icon: Icons.person_outline,
          maxLength: 60,
        ),
        const SizedBox(height: 10),
        TextFormField(
          initialValue: widget.email,
          enabled: false,
          decoration: fieldDecoration('Email address', Icons.mail_outline),
        ),
        const SizedBox(height: 10),

        FloraInputField(
          controller: _phone,
          label: 'Phone number',
          icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: floraRose,
          title: Text(
            widget.rider ? 'Delivery notifications' : 'Order notifications',
            style: const TextStyle(color: floraInk),
          ),
          subtitle: Text(
            widget.rider
                ? 'Receive updates for assigned deliveries'
                : 'Receive updates for orders and delivery',
            style: const TextStyle(color: floraMuted),
          ),
          value: _notifications,
          onChanged: _busy
              ? null
              : (value) => setState(() => _notifications = value),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy
            ? null
            : () async {
                final phone = normalizePhone(_phone.text);
                if (_name.text.trim().isEmpty) {
                  return showFloraError(context, 'Enter a display name.');
                }
                if (phone.isNotEmpty && !validMobile(phone)) {
                  return showFloraError(
                    context,
                    'Enter a valid Philippine mobile number.',
                  );
                }
                setState(() => _busy = true);
                try {
                  await widget.onSave(
                    _name.text.trim(),
                    ProfileDetails(
                      phone: phone,
                      photo: _photo,
                      notifications: _notifications,
                    ),
                  );
                  if (context.mounted) Navigator.pop(context);
                } catch (_) {
                  if (context.mounted) {
                    setState(() => _busy = false);
                    await showFloraError(
                      context,
                      'Could not save your profile. Try again.',
                    );
                  }
                }
              },
        child: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Save profile'),
      ),
    ],
  );
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    required this.name,
    required this.email,
    required this.details,
    required this.onSave,
    required this.onSignOut,
    super.key,
  });

  final String name;
  final String email;
  final ProfileDetails details;
  final SaveProfile onSave;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          Center(
            child: CircleAvatar(
              backgroundImage: details.photo == null
                  ? null
                  : MemoryImage(details.photo!),
              radius: 48,
              backgroundColor: floraRosePale,
              child: details.photo != null
                  ? null
                  : const Icon(
                      Icons.delivery_dining,
                      size: 46,
                      color: floraRose,
                    ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(name, style: Theme.of(context).textTheme.headlineSmall),
          ),
          const Center(
            child: Text(
              'FloraLuxe delivery rider',
              style: TextStyle(color: floraMuted),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            color: floraPlumLight,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _ProfileInfoRow(
                    icon: Icons.person_outline,
                    label: 'Display name',
                    value: name,
                  ),
                  const Divider(height: 24),
                  _ProfileInfoRow(
                    icon: Icons.mail_outline,
                    label: 'Email address',
                    value: email,
                  ),
                  const Divider(height: 24),
                  const _ProfileInfoRow(
                    icon: Icons.badge_outlined,
                    label: 'Account role',
                    value: 'Rider',
                  ),
                  const Divider(height: 24),
                  _ProfileInfoRow(
                    icon: Icons.phone_outlined,
                    label: 'Phone number',
                    value: details.phone.isEmpty ? 'Not set' : details.phone,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => ProfileDialog(
                rider: true,
                name: name,
                email: email,
                details: details,
                onSave: onSave,
              ),
            ),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit profile'),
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
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: floraRose),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: floraMuted, fontSize: 12),
              ),
              const SizedBox(height: 3),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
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
      content: const Text('You can sign back in at any time.'),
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

String formatMoney(double amount) {
  final parts = amount.toStringAsFixed(2).split('.');
  final pesos = parts.first.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  return '₱$pesos${parts.last == '00' ? '' : '.${parts.last}'}';
}

class FloraNavIcon extends StatelessWidget {
  const FloraNavIcon(this.symbol, {super.key});
  final String symbol;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Text(
      symbol,
      textScaler: TextScaler.noScaling,
      style: const TextStyle(
        fontSize: 23,
        height: 1.2,
        fontFamilyFallback: [
          'Segoe UI Emoji',
          'Apple Color Emoji',
          'Noto Color Emoji',
        ],
      ),
    ),
  );
}

Future<void> showFloraError(BuildContext context, String message) {
  FocusScope.of(context).unfocus();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (_, animation, _, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: Tween(begin: .92, end: 1.0).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        ),
        child: child,
      ),
    ),
    pageBuilder: (context, _, _) => SafeArea(
      child: AlertDialog(
        constraints: const BoxConstraints(maxWidth: 340),
        scrollable: true,
        icon: const Icon(Icons.error_outline, color: floraRose),
        content: Text(message, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    ),
  );
}

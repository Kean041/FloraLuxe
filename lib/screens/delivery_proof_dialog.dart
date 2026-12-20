import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../services/firebase_flora_repository.dart';
import '../services/shop_photo.dart';
import '../widgets/common_widgets.dart' show formatMoney;

class DeliveryProofDialog extends StatefulWidget {
  const DeliveryProofDialog({
    required this.order,
    required this.pickPhoto,
    required this.onConfirm,
    super.key,
  });

  final FloraOrder order;
  final ShopPhotoPicker pickPhoto;
  final Future<void> Function(Uint8List photo) onConfirm;

  @override
  State<DeliveryProofDialog> createState() => _DeliveryProofDialogState();
}

class _DeliveryProofDialogState extends State<DeliveryProofDialog> {
  Uint8List? _photo;
  String? _error;
  bool _picking = false;
  bool _saving = false;
  bool get _busy => _picking || _saving;

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final photo = await widget.pickPhoto(source);
      if (photo != null && mounted) setState(() => _photo = photo);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not open the photo. Check permissions or try another image.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _confirm() async {
    final photo = _photo;
    if (_busy || photo == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onConfirm(photo);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is FirebaseDataException ? error.message : 'Could not confirm delivery. Check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final photo = _photo;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        constraints: const BoxConstraints(maxWidth: 460),
        title: const Text('Proof of delivery'),
        content: SizedBox(
          width: 410,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                order.paymentMethod == PaymentMethod.gcash
                    ? 'Confirm the handoff for #${order.id}. GCash reference ${order.paymentReference} is for FloraLuxe tracking only.'
                    : 'Confirm the handoff and collection of ${formatMoney(order.total)} for #${order.id}.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              const Text(
                'Photograph the bouquet at the drop-off. Keep faces and private details out of the photo. The customer and florist can view it.',
                style: TextStyle(color: floraMuted, height: 1.4),
              ),
              const SizedBox(height: 16),
              if (photo != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: ColoredBox(
                    color: floraPlum,
                    child: Image.memory(
                      photo,
                      height: 190,
                      fit: BoxFit.contain,
                      semanticLabel: 'Delivery photo preview',
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (canTakeShopPhoto)
                OutlinedButton.icon(
                  icon: const Icon(Icons.photo_camera_outlined),
                  onPressed: _busy ? null : () => _pick(ImageSource.camera),
                  label: Text(photo == null ? 'Take a photo' : 'Retake photo'),
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.photo_library_outlined),
                onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                label: Text(photo == null ? 'Choose photo' : 'Change photo'),
              ),
              if (_busy) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: const TextStyle(color: floraRose),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: photo == null || _busy ? null : _confirm,
            child: Text(_saving ? 'Saving photo…' : 'Confirm delivery'),
          ),
        ],
      ),
    );
  }
}

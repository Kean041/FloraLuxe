import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../services/shop_photo.dart';
import '../widgets/common_widgets.dart';

class ProductEditorDialog extends StatefulWidget {
  const ProductEditorDialog({
    required this.product,
    required this.onSave,
    super.key,
  });
  final FlowerProduct? product;
  final Future<void> Function(FlowerProduct) onSave;
  @override
  State<ProductEditorDialog> createState() => _ProductEditorDialogState();
}

class _ProductEditorDialogState extends State<ProductEditorDialog> {
  late final _name = TextEditingController(text: widget.product?.name);
  late final _description = TextEditingController(
    text: widget.product?.description,
  );
  late final _stock = TextEditingController(
    text: widget.product?.stock.toString(),
  );
  late final _price = TextEditingController(
    text: widget.product?.price.toStringAsFixed(2),
  );
  late String _category = widget.product?.category ?? 'Roses';
  late Uint8List? _photo = widget.product?.photo;
  bool _saving = false;
  bool _picking = false;
  String? _error;
  bool get busy => _saving || _picking;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _price.dispose();
    _stock.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    FocusScope.of(context).unfocus();
    final source = canTakeShopPhoto
        ? await showModalBottomSheet<ImageSource>(
            context: context,
            showDragHandle: true,
            builder: (context) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.photo_library_outlined,
                      color: floraRose,
                    ),
                    title: const Text('Choose from gallery'),
                    onTap: () => Navigator.pop(context, ImageSource.gallery),
                  ),
                  ListTile(
                    leading: const Icon(
                      Icons.photo_camera_outlined,
                      color: floraSage,
                    ),
                    title: const Text('Take a photo'),
                    onTap: () => Navigator.pop(context, ImageSource.camera),
                  ),
                ],
              ),
            ),
          )
        : ImageSource.gallery;
    if (source == null || !mounted) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final photo = await pickShopPhoto(source);
      if (mounted && photo != null) setState(() => _photo = photo);
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not open the photo. Check permissions or try a different image.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (busy) return;
    final price = double.tryParse(_price.text);
    final stock = num.tryParse(_stock.text);
    if (_name.text.trim().isEmpty ||
        price == null ||
        price <= 0 ||
        stock == null ||
        stock < 0 ||
        stock > 9999) {
      setState(
        () => _error =
            'Enter a product name, a positive price and stock from 0 to 9,999.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        FlowerProduct(
          id:
              widget.product?.id ??
              DateTime.now().microsecondsSinceEpoch.toString(),
          name: _name.text.trim(),
          category: _category,
          description: _description.text.trim(),
          price: price,
          stock: stockValue(stock),
          photo: _photo,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save this listing. Check your connection and try again.';
        });
      }
    }
  }

  Widget _number(
    String label,
    TextEditingController controller,
    Widget prefix,
  ) {
    final pattern = RegExp(r'^\d{0,10}(?:\.\d{0,2})?$');
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textAlign: TextAlign.right,
      textAlignVertical: TextAlignVertical.center,
      inputFormatters: [
        TextInputFormatter.withFunction(
          (before, after) => pattern.hasMatch(after.text) ? after : before,
        ),
      ],
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        prefixIcon: Center(widthFactor: 1, child: prefix),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 36,
          minHeight: 52,
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 10,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.product != null;
    final photo = _photo;
    return PopScope(
      canPop: !busy,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        backgroundColor: floraPlumLight,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: floraBorder),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: AbsorbPointer(
              absorbing: busy,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          editing ? 'Edit product' : 'Add a product',
                          style: displayStyle.copyWith(fontSize: 25),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Material(
                    color: floraRosePale.withValues(alpha: .5),
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: _pick,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox.square(
                                dimension: 62,
                                child: photo != null
                                    ? Image.memory(photo, fit: BoxFit.cover)
                                    : const ColoredBox(
                                        color: floraRosePale,
                                        child: Icon(
                                          Icons.add_photo_alternate_outlined,
                                          color: floraRose,
                                          size: 30,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _picking
                                        ? 'Preparing photo…'
                                        : photo == null
                                        ? 'Add photo'
                                        : 'Change photo',
                                    style: const TextStyle(
                                      color: floraRose,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (photo == null)
                                    const Text(
                                      'Optional product image',
                                      style: TextStyle(
                                        color: floraMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (photo != null)
                              IconButton(
                                tooltip: 'Remove photo',
                                onPressed: () => setState(() => _photo = null),
                                icon: const Icon(Icons.delete_outline),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [LengthLimitingTextInputFormatter(100)],
                    decoration: fieldDecoration(
                      'Product name',
                      Icons.local_florist_outlined,
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    isExpanded: true,
                    decoration: fieldDecoration(
                      'Category',
                      Icons.category_outlined,
                    ),
                    items: [
                      for (final value in {
                        'Roses',
                        'Sunflowers',
                        'Tulips',
                        'Lilies',
                        'Orchids',
                        'Mixed Bouquets',
                        'Mixed',
                        'Other',
                        _category,
                      })
                        DropdownMenuItem(value: value, child: Text(value)),
                    ],
                    onChanged: (value) =>
                        setState(() => _category = value ?? _category),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _description,
                    minLines: 1,
                    maxLines: 4,
                    textAlign: TextAlign.left,
                    textAlignVertical: TextAlignVertical.center,
                    keyboardType: TextInputType.multiline,
                    decoration: fieldDecoration(
                      'Description',
                      Icons.notes_outlined,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _number(
                          'Stock',
                          _stock,
                          const Icon(
                            Icons.inventory_2_outlined,
                            color: floraRose,
                            size: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _number(
                          'Price',
                          _price,
                          const Text(
                            '₱',
                            style: TextStyle(
                              color: floraRose,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: const TextStyle(color: floraRose)),
                  ],
                  const SizedBox(height: 20),
                  FloraActionButton(
                    label: _saving
                        ? 'Saving…'
                        : editing
                        ? 'Save changes'
                        : 'Save product',
                    onPressed: busy ? null : _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

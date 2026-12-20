import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/starter_catalog.dart';
import '../models/flora_models.dart';

/// Device-only shop. Never store passwords or Firebase records here.
class LocalFloristStore {
  static const _catalogKey = 'local.florist.catalog.v1';
  static const _nameKey = 'local.florist.name';

  Future<String?> loadName() async =>
      (await SharedPreferences.getInstance()).getString(_nameKey);

  Future<void> saveName(String name) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(_nameKey, name)) {
      throw StateError('Could not save the florist name.');
    }
  }

  Future<List<FlowerProduct>> load({required bool initialize}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_catalogKey);
    // An empty saved catalog means the florist deleted every product.
    if (raw == null) {
      if (!initialize) return [];
      await save(starterCatalog);
      return List.of(starterCatalog);
    }
    return (jsonDecode(raw) as List).map((item) {
      final data = item as Map<String, dynamic>;
      final photo = data['photo'] as String?;
      return FlowerProduct(
        id: data['id'] as String,
        name: data['name'] as String,
        description: data['description'] as String,
        category: data['category'] as String,
        price: (data['price'] as num).toDouble(),
        stock: data['stock'] as num,
        photoAsset: data['photoAsset'] as String?,
        photo: photo == null ? null : base64Decode(photo),
      );
    }).toList();
  }

  Future<void> save(List<FlowerProduct> products) async {
    final raw = jsonEncode([
      for (final product in products)
        {
          'id': product.id,
          'name': product.name,
          'description': product.description,
          'category': product.category,
          'price': product.price,
          'stock': product.stock,
          'photoAsset': product.photoAsset,
          'photo': product.photo == null ? null : base64Encode(product.photo!),
        },
    ]);
    final prefs = await SharedPreferences.getInstance();
    try {
      if (!await prefs.setString(_catalogKey, raw)) {
        throw StateError('Could not save the catalog.');
      }
    } catch (_) {
      // SharedPreferences updates its memory cache before the disk write.
      await prefs.reload();
      rethrow;
    }
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/scanner.dart';

class FoodScannerException implements Exception {
  final String message;
  const FoodScannerException(this.message);
  @override
  String toString() => 'FoodScannerException: $message';
}

class ProductNotFoundException extends FoodScannerException {
  const ProductNotFoundException() : super('Product not found in Open Food Facts.');
}

class InvalidProductResponseException extends FoodScannerException {
  const InvalidProductResponseException() : super('Could not parse product data.');
}

class RateLimitException extends FoodScannerException {
  const RateLimitException() : super('Too many requests. Please wait a minute and try again.');
}

class FoodScannerService {
  static const _baseUrl = 'https://world.openfoodfacts.org/api/v2/product';
  static const _maxImageSize = 3 * 1024 * 1024;
  static const _maxResponseSize = 2 * 1024 * 1024;

  final http.Client _client;
  final String _language;
  final FoodScannerCache _cache;

  FoodScannerService({http.Client? client, String language = 'en', required FoodScannerCache cache})
    : _client = client ?? http.Client(),
      _language = language,
      _cache = cache;

  Future<ScannedProduct> lookup(String barcode, {bool refresh = false}) async {
    final cached = await _cache.find(barcode);
    if (cached != null && (!refresh || cached.manual)) {
      await _cache.save(cached);
      return cached;
    }

    final product = await _fetchFromApi(barcode);
    final stored = product.copyWith(localImage: cached?.localImage);
    await _cache.save(stored);

    // Download image in background
    unawaited(_downloadImage(stored));

    return stored;
  }

  Future<ScannedProduct> _fetchFromApi(String barcode) async {
    final langs = {_language, 'en'}.toList();
    final fields = [
      'code',
      'product_name',
      ...langs.map((l) => 'product_name_$l'),
      'brands',
      'categories',
      ...langs.map((l) => 'categories_tags_$l'),
      'categories_hierarchy',
      'image_front_url',
      'image_url',
      'serving_size',
      'serving_quantity',
      'serving_quantity_unit',
      'quantity',
      'product_quantity',
      'product_quantity_unit',
      'packagings',
      'nutrition_data_per',
      'nutriments',
    ].join(',');

    final uri = Uri.parse(
      '$_baseUrl/$barcode.json',
    ).replace(queryParameters: {'lc': _language, 'fields': fields});

    final request = http.Request('GET', uri)
      ..headers['User-Agent'] = 'YouCan/1.0 (Flutter; independent fitness app)'
      ..headers['Accept'] = 'application/json';

    final response = await _client.send(request);

    if (response.statusCode == 404) throw ProductNotFoundException();
    if (response.statusCode == 429) throw RateLimitException();
    if (response.statusCode != 200) {
      throw FoodScannerException('Open Food Facts unavailable (HTTP ${response.statusCode}).');
    }

    final body = await response.stream.bytesToString();
    if (body.length > _maxResponseSize) throw InvalidProductResponseException();

    return ScannedProduct.fromJson(_parseApiResponse(body, barcode, _language));
  }

  Map<String, dynamic> _parseApiResponse(String body, String barcode, String language) {
    final json = jsonDecode(body) as Map<String, dynamic>;
    if (!json.containsKey('status')) throw InvalidProductResponseException();
    if (json['status'] == 0) throw ProductNotFoundException();

    final product = json['product'] as Map<String, dynamic>?;
    if (product == null) throw InvalidProductResponseException();

    final nutriments = product['nutriments'] as Map<String, dynamic>? ?? {};

    final perServing = _extractNutrients(nutriments, 'serving');
    final hasServingNutrients = perServing.hasValues;

    final serving = OffServing.parse(product, hasServingNutrients);

    final per100 = _extractNutrients(nutriments, '100g');

    // If we have serving nutrition, use it to improve per100
    final improvedPer100 = serving.nutritionAmount != null
        ? per100.withFallback(perServing.scale(100 / serving.nutritionAmount!).toScanned())
        : per100;

    final name =
        _text(product, 'product_name_$language') ??
        _text(product, 'product_name_en') ??
        _text(product, 'product_name') ??
        'Product $barcode';

    final nameKnown =
        _text(product, 'product_name_$language') != null ||
        _text(product, 'product_name_en') != null ||
        _text(product, 'product_name') != null;

    final category = _extractCategory(product, language);

    return {
      'id': barcode,
      'barcode': barcode,
      'name': name,
      'nameKnown': nameKnown,
      'brand': _text(product, 'brands'),
      'category': category,
      'imageUrl':
          (_text(product, 'image_front_url') ?? _text(product, 'image_url'))?.startsWith('https://') == true
          ? _text(product, 'image_front_url') ?? _text(product, 'image_url')
          : null,
      'servingLabel': serving.label,
      'servingAmount': serving.amount,
      'unit': serving.unit.name,
      'per100': improvedPer100.toJson(),
      'perServing': perServing.toJson(),
      'manual': false,
      'fetchedAt': DateTime.now().millisecondsSinceEpoch,
    };
  }

  ScannedNutrients _extractNutrients(Map<String, dynamic> n, String suffix) {
    final energyUnit = _text(n, 'energy_unit')?.toLowerCase();
    double? kcal = _num(n, 'energy-kcal_$suffix');
    kcal ??= _num(n, 'energy-kj_$suffix')?.let((v) => v / 4.184);
    kcal ??= _num(n, 'energy_$suffix')?.let((v) => energyUnit == 'kcal' ? v : v / 4.184);

    return ScannedNutrients(
      kcal: kcal,
      protein: _num(n, 'proteins_$suffix'),
      carbs: _num(n, 'carbohydrates_$suffix'),
      fat: _num(n, 'fat_$suffix'),
      fiber: _num(n, 'fiber_$suffix'),
      sugar: _num(n, 'sugars_$suffix'),
      sodium: _num(n, 'sodium_$suffix'),
      salt: _num(n, 'salt_$suffix'),
      saturated: _num(n, 'saturated-fat_$suffix'),
      trans: _num(n, 'trans-fat_$suffix'),
      monounsaturated: _num(n, 'monounsaturated-fat_$suffix'),
      polyunsaturated: _num(n, 'polyunsaturated-fat_$suffix'),
      cholesterol: _num(n, 'cholesterol_$suffix'),
    );
  }

  double? _num(Map<String, dynamic> json, String key) {
    if (!json.containsKey(key) || json[key] == null) return null;
    final v = (json[key] as num).toDouble();
    return v.isFinite && v >= 0 ? v : null;
  }

  String? _text(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isNotEmpty && s != 'null' ? s : null;
  }

  String? _extractCategory(Map<String, dynamic> product, String language) {
    final langs = [language, 'en'];
    for (final lang in langs) {
      final tags = product['categories_tags_$lang'] as List<dynamic>?;
      if (tags != null) {
        for (var i = tags.length - 1; i >= 0; i--) {
          final tag = tags[i].toString();
          if (tag.isNotEmpty && !RegExp(r'^[a-z]{2}:').hasMatch(tag)) {
            return tag
                .replaceAll('-', ' ')
                .split(' ')
                .map((w) => w[0].toUpperCase() + w.substring(1))
                .join(' ');
          }
        }
      }
    }
    for (final lang in langs) {
      final hierarchy = product['categories_hierarchy'] as List<dynamic>?;
      if (hierarchy != null) {
        for (final tag in hierarchy.reversed) {
          final s = tag.toString();
          if (s.startsWith('$lang:')) {
            return s
                .substring(lang.length + 1)
                .replaceAll('-', ' ')
                .split(' ')
                .map((w) => w[0].toUpperCase() + w.substring(1))
                .join(' ');
          }
        }
      }
    }
    return _text(product, 'categories')?.split(',').last.trim();
  }

  Future<void> _downloadImage(ScannedProduct product) async {
    final url = product.imageUrl;
    if (url == null) return;

    try {
      final response = await _client.get(Uri.parse(url)).timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) return;
      final contentType = response.headers['content-type'];
      if (contentType == null || !contentType.startsWith('image/')) return;
      if (response.bodyBytes.length > _maxImageSize) return;

      final localPath = await _cache.saveImage(product.id, response.bodyBytes);
      await _cache.updateLocalImage(product.id, localPath);
    } catch (_) {
      // Optional image must never fail the product lookup
    }
  }

  void dispose() => _client.close();
}

extension<T> on T? {
  R? let<R>(R Function(T) f) => this == null ? null : f(this as T);
}

class FoodScannerCache {
  static const _prefsKey = 'food_scanner_cache';
  static const _maxCachedProducts = 100;
  static const _imageDirName = 'scanner-images';

  final SharedPreferences _prefs;
  late final Directory _imageDir;

  FoodScannerCache._(this._prefs, this._imageDir);

  static Future<FoodScannerCache> create() async {
    final prefs = await SharedPreferences.getInstance();
    final docs = await getApplicationDocumentsDirectory();
    final imageDir = Directory('${docs.path}/$_imageDirName');
    if (!await imageDir.exists()) await imageDir.create(recursive: true);
    return FoodScannerCache._(prefs, imageDir);
  }

  Future<ScannedProduct?> find(String id) async {
    final raw = _prefs.getString('$_prefsKey.$id');
    if (raw == null) return null;
    try {
      return ScannedProduct.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<List<ScannedProduct>> history() async {
    final keys = _prefs.getKeys().where((k) => k.startsWith('$_prefsKey.')).toList();
    final products = <ScannedProduct>[];
    for (final key in keys) {
      final raw = _prefs.getString(key);
      if (raw != null) {
        try {
          products.add(ScannedProduct.fromJson(jsonDecode(raw) as Map<String, dynamic>));
        } catch (_) {}
      }
    }
    products.sort((a, b) => b.fetchedAt.compareTo(a.fetchedAt));
    return products;
  }

  Future<void> save(ScannedProduct product) async {
    final json = jsonEncode(product.toJson());
    await _prefs.setString('$_prefsKey.${product.id}', json);
    await _prune();
  }

  Future<void> updateLocalImage(String id, String path) async {
    final product = await find(id);
    if (product != null) {
      await save(product.copyWith(localImage: path));
    }
  }

  Future<void> delete(String id) async {
    await _prefs.remove('$_prefsKey.$id');
    final product = await find(id);
    if (product?.localImage != null) {
      try {
        await File(product!.localImage!).delete();
      } catch (_) {}
    }
    await _pruneImages();
  }

  Future<String> saveImage(String productId, Uint8List bytes) async {
    final file = File('${_imageDir.path}/$productId-${DateTime.now().millisecondsSinceEpoch}.img');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  Future<void> _prune() async {
    final keys = _prefs.getKeys().where((k) => k.startsWith('$_prefsKey.')).toList();
    final nonManual = <String>[];
    for (final key in keys) {
      final raw = _prefs.getString(key);
      if (raw != null) {
        try {
          final product = ScannedProduct.fromJson(jsonDecode(raw) as Map<String, dynamic>);
          if (!product.manual) nonManual.add(key);
        } catch (_) {}
      }
    }
    if (nonManual.length > _maxCachedProducts) {
      nonManual.sort((a, b) {
        final ra = _prefs.getString(a);
        final rb = _prefs.getString(b);
        final ta = ra != null ? (jsonDecode(ra) as Map)['fetchedAt'] as int? ?? 0 : 0;
        final tb = rb != null ? (jsonDecode(rb) as Map)['fetchedAt'] as int? ?? 0 : 0;
        return tb.compareTo(ta);
      });
      for (final key in nonManual.skip(_maxCachedProducts)) {
        await _prefs.remove(key);
      }
    }
  }

  Future<void> _pruneImages() async {
    final keys = _prefs.getKeys().where((k) => k.startsWith('$_prefsKey.')).toList();
    final keptPaths = <String>{};
    for (final key in keys) {
      final raw = _prefs.getString(key);
      if (raw != null) {
        try {
          final product = ScannedProduct.fromJson(jsonDecode(raw) as Map<String, dynamic>);
          if (product.localImage != null) keptPaths.add(product.localImage!);
        } catch (_) {}
      }
    }
    try {
      for (final file in _imageDir.listSync()) {
        if (file is File && !keptPaths.contains(file.path)) {
          await file.delete();
        }
      }
    } catch (_) {}
  }
}

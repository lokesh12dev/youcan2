/// Barcode validation and normalization matching GymMane-Scanner logic exactly.
class FoodBarcode {
  static bool isValid(String value) {
    final clean = value.trim();
    if (clean.length != 8 && clean.length != 12 && clean.length != 13) {
      return false;
    }
    if (clean.codeUnits.any((c) => c < 48 || c > 57)) return false;
    final sum = clean.substring(0, clean.length - 1).split('').reversed.indexed.fold<int>(0, (sum, e) {
      final digit = int.parse(e.$2);
      final weight = e.$1 % 2 == 0 ? 3 : 1;
      return sum + digit * weight;
    });
    final check = (10 - sum % 10) % 10;
    return check == int.parse(clean.substring(clean.length - 1));
  }

  static String? normalize(String value) {
    final clean = value.trim();
    if (!isValid(clean)) return null;
    return clean.length == 12 ? '0$clean' : clean;
  }

  /// Expands UPC-E (8 digits starting with 0 or 1) to EAN-13.
  /// Returns null if not a valid UPC-E.
  static String? expandUpcE(String value) {
    final clean = value.trim();
    if (clean.length != 8 || clean.codeUnits.any((c) => c < 48 || c > 57)) return null;
    if (clean[0] != '0' && clean[0] != '1') return null;

    final d = clean.substring(1, 7);
    String body;
    switch (d[5]) {
      case '0':
      case '1':
      case '2':
        body = '${clean[0]}${d.substring(0, 2)}${d[5]}0000${d.substring(2, 5)}';
        break;
      case '3':
        body = '${clean[0]}${d.substring(0, 3)}00000${d.substring(3, 5)}';
        break;
      case '4':
        body = '${clean[0]}${d.substring(0, 4)}00000${d[4]}';
        break;
      default:
        body = '${clean[0]}${d.substring(0, 5)}0000${d[5]}';
    }
    return normalize(body + clean[7]);
  }

  /// Validates and normalizes any supported barcode format.
  /// Returns the normalized EAN-13 barcode or null if invalid.
  static String? validateAndNormalize(String raw) {
    final normalized = normalize(raw);
    if (normalized != null) return normalized;
    return expandUpcE(raw);
  }
}

enum QuantityUnit { g, ml }

class ScannedNutrients {
  const ScannedNutrients({
    this.kcal,
    this.protein,
    this.carbs,
    this.fat,
    this.fiber,
    this.sugar,
    this.sodium,
    this.salt,
    this.saturated,
    this.trans,
    this.monounsaturated,
    this.polyunsaturated,
    this.cholesterol,
  });

  final double? kcal;
  final double? protein;
  final double? carbs;
  final double? fat;
  final double? fiber;
  final double? sugar;
  final double? sodium;
  final double? salt;
  final double? saturated;
  final double? trans;
  final double? monounsaturated;
  final double? polyunsaturated;
  final double? cholesterol;

  bool get hasValues => [
    kcal,
    protein,
    carbs,
    fat,
    fiber,
    sugar,
    sodium,
    salt,
    saturated,
    trans,
    monounsaturated,
    polyunsaturated,
    cholesterol,
  ].any((v) => v != null);

  ScaledNutrients scale(double factor) => ScaledNutrients(
    kcal: kcal == null ? null : kcal! * factor,
    protein: protein == null ? null : protein! * factor,
    carbs: carbs == null ? null : carbs! * factor,
    fat: fat == null ? null : fat! * factor,
    fiber: fiber == null ? null : fiber! * factor,
    sugar: sugar == null ? null : sugar! * factor,
    sodium: sodium == null ? null : sodium! * factor,
    salt: salt == null ? null : salt! * factor,
    saturated: saturated == null ? null : saturated! * factor,
    trans: trans == null ? null : trans! * factor,
    monounsaturated: monounsaturated == null ? null : monounsaturated! * factor,
    polyunsaturated: polyunsaturated == null ? null : polyunsaturated! * factor,
    cholesterol: cholesterol == null ? null : cholesterol! * factor,
  );

  ScannedNutrients withFallback(ScannedNutrients other) => ScannedNutrients(
    kcal: kcal ?? other.kcal,
    protein: protein ?? other.protein,
    carbs: carbs ?? other.carbs,
    fat: fat ?? other.fat,
    fiber: fiber ?? other.fiber,
    sugar: sugar ?? other.sugar,
    sodium: sodium ?? other.sodium,
    salt: salt ?? other.salt,
    saturated: saturated ?? other.saturated,
    trans: trans ?? other.trans,
    monounsaturated: monounsaturated ?? other.monounsaturated,
    polyunsaturated: polyunsaturated ?? other.polyunsaturated,
    cholesterol: cholesterol ?? other.cholesterol,
  );

  Map<String, dynamic> toJson() => {
    if (kcal != null) 'kcal': kcal,
    if (protein != null) 'protein': protein,
    if (carbs != null) 'carbs': carbs,
    if (fat != null) 'fat': fat,
    if (fiber != null) 'fiber': fiber,
    if (sugar != null) 'sugar': sugar,
    if (sodium != null) 'sodium': sodium,
    if (salt != null) 'salt': salt,
    if (saturated != null) 'saturated': saturated,
    if (trans != null) 'trans': trans,
    if (monounsaturated != null) 'monounsaturated': monounsaturated,
    if (polyunsaturated != null) 'polyunsaturated': polyunsaturated,
    if (cholesterol != null) 'cholesterol': cholesterol,
  };

  factory ScannedNutrients.fromJson(Map<String, dynamic> json) => ScannedNutrients(
    kcal: (json['kcal'] as num?)?.toDouble(),
    protein: (json['protein'] as num?)?.toDouble(),
    carbs: (json['carbs'] as num?)?.toDouble(),
    fat: (json['fat'] as num?)?.toDouble(),
    fiber: (json['fiber'] as num?)?.toDouble(),
    sugar: (json['sugar'] as num?)?.toDouble(),
    sodium: (json['sodium'] as num?)?.toDouble(),
    salt: (json['salt'] as num?)?.toDouble(),
    saturated: (json['saturated'] as num?)?.toDouble(),
    trans: (json['trans'] as num?)?.toDouble(),
    monounsaturated: (json['monounsaturated'] as num?)?.toDouble(),
    polyunsaturated: (json['polyunsaturated'] as num?)?.toDouble(),
    cholesterol: (json['cholesterol'] as num?)?.toDouble(),
  );
}

class ScaledNutrients {
  const ScaledNutrients({
    this.kcal,
    this.protein,
    this.carbs,
    this.fat,
    this.fiber,
    this.sugar,
    this.sodium,
    this.salt,
    this.saturated,
    this.trans,
    this.monounsaturated,
    this.polyunsaturated,
    this.cholesterol,
  });

  final double? kcal;
  final double? protein;
  final double? carbs;
  final double? fat;
  final double? fiber;
  final double? sugar;
  final double? sodium;
  final double? salt;
  final double? saturated;
  final double? trans;
  final double? monounsaturated;
  final double? polyunsaturated;
  final double? cholesterol;

  ScannedNutrients toScanned() => ScannedNutrients(
    kcal: kcal,
    protein: protein,
    carbs: carbs,
    fat: fat,
    fiber: fiber,
    sugar: sugar,
    sodium: sodium,
    salt: salt,
    saturated: saturated,
    trans: trans,
    monounsaturated: monounsaturated,
    polyunsaturated: polyunsaturated,
    cholesterol: cholesterol,
  );
}

class ScannedProduct {
  const ScannedProduct({
    required this.id,
    this.barcode,
    required this.name,
    this.brand,
    this.category,
    this.imageUrl,
    this.localImage,
    this.servingLabel,
    this.servingAmount,
    this.unit = QuantityUnit.g,
    required this.per100,
    required this.perServing,
    this.manual = false,
    required this.fetchedAt,
    this.nameKnown = true,
  });

  final String id;
  final String? barcode;
  final String name;
  final String? brand;
  final String? category;
  final String? imageUrl;
  final String? localImage;
  final String? servingLabel;
  final double? servingAmount;
  final QuantityUnit unit;
  final ScannedNutrients per100;
  final ScannedNutrients perServing;
  final bool manual;
  final int fetchedAt;
  final bool nameKnown;

  ScannedNutrients nutrients(bool perPortion, [double? amount]) {
    if (!perPortion) return per100;
    if (amount == null) return perServing;
    final scaled = per100.scale(amount / 100.0);
    return amount == servingAmount ? scaled.toScanned().withFallback(perServing) : scaled.toScanned();
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'barcode': barcode,
    'name': name,
    'brand': brand,
    'category': category,
    'imageUrl': imageUrl,
    'localImage': localImage,
    'servingLabel': servingLabel,
    'servingAmount': servingAmount,
    'unit': unit.name,
    'per100': per100.toJson(),
    'perServing': perServing.toJson(),
    'manual': manual,
    'fetchedAt': fetchedAt,
    'nameKnown': nameKnown,
  };

  factory ScannedProduct.fromJson(Map<String, dynamic> json) => ScannedProduct(
    id: json['id'] as String,
    barcode: json['barcode'] as String?,
    name: json['name'] as String,
    brand: json['brand'] as String?,
    category: json['category'] as String?,
    imageUrl: json['imageUrl'] as String?,
    localImage: json['localImage'] as String?,
    servingLabel: json['servingLabel'] as String?,
    servingAmount: (json['servingAmount'] as num?)?.toDouble(),
    unit: QuantityUnit.values.byName(json['unit'] as String? ?? 'g'),
    per100: ScannedNutrients.fromJson(json['per100'] as Map<String, dynamic>? ?? {}),
    perServing: ScannedNutrients.fromJson(json['perServing'] as Map<String, dynamic>? ?? {}),
    manual: json['manual'] as bool? ?? false,
    fetchedAt: json['fetchedAt'] as int? ?? DateTime.now().millisecondsSinceEpoch,
    nameKnown: json['nameKnown'] as bool? ?? true,
  );

  ScannedProduct copyWith({String? localImage}) => ScannedProduct(
    id: id,
    barcode: barcode,
    name: name,
    brand: brand,
    category: category,
    imageUrl: imageUrl,
    localImage: localImage ?? this.localImage,
    servingLabel: servingLabel,
    servingAmount: servingAmount,
    unit: unit,
    per100: per100,
    perServing: perServing,
    manual: manual,
    fetchedAt: fetchedAt,
    nameKnown: nameKnown,
  );
}

/// Parses serving information from Open Food Facts data.
class OffServing {
  static const _defaultName = '1 Portion';

  // Dart regex doesn't support lookbehind, so we use a simpler pattern
  static final _quantityRegex = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*(kg|mg|ml|cl|dl|g|l)\b',
    unicode: true,
    caseSensitive: false,
  );

  static final _containerNames = {
    'en:can': '1 Can',
    'en:drink-can': '1 Can',
    'en:beverage-can': '1 Can',
    'en:bottle': '1 Bottle',
    'en:jar': '1 Jar',
    'en:pot': '1 Pot',
    'en:tub': '1 Tub',
    'en:cup': '1 Cup',
    'en:brick': '1 Pack',
    'en:carton': '1 Carton',
  };

  static QuantityUnit? _unitFromString(String? value) {
    if (value == null) return null;
    final lower = value.toLowerCase();
    if (lower == 'g' || lower == 'kg' || lower == 'mg') return QuantityUnit.g;
    if (lower == 'ml' || lower == 'cl' || lower == 'dl' || lower == 'l') return QuantityUnit.ml;
    return null;
  }

  static double? _parseNumber(dynamic v) {
    if (v == null) return null;
    final d = (v as num).toDouble();
    return d.isFinite && d > 0 ? d : null;
  }

  static double _factorForUnit(String? symbol) {
    final lower = symbol?.toLowerCase();
    if (lower == 'kg' || lower == 'l') return 1000.0;
    if (lower == 'mg') return 0.001;
    if (lower == 'cl') return 10.0;
    if (lower == 'dl') return 100.0;
    return 1.0;
  }

  static Quantity? _quantity(double? amount, String? symbol) {
    final unit = _unitFromString(symbol);
    if (unit == null || amount == null) return null;
    final factor = _factorForUnit(symbol);
    final normalized = amount * factor;
    if (!normalized.isFinite || normalized <= 0) return null;
    return Quantity(normalized, unit);
  }

  static ServingParseResult parse(Map<String, dynamic> product, bool hasServingNutrients) {
    final raw = _text(product, 'serving_size');
    final parsed = _parseQuantity(raw);
    final productUnit =
        _unitFromString(_text(product, 'product_quantity_unit')) ??
        _parseQuantity(_text(product, 'quantity'))?.unit ??
        (_text(product, 'nutrition_data_per') == '100ml' ? QuantityUnit.ml : null);

    final servingSymbol =
        _text(product, 'serving_quantity_unit') ?? parsed?.unit.name ?? productUnit?.name ?? 'g';

    final serving = _quantity(_parseNumber(product['serving_quantity']), servingSymbol) ?? parsed;
    final unit = productUnit ?? serving?.unit ?? QuantityUnit.g;
    final nutritionAmount = (serving != null && serving.unit == unit) ? serving.amount : null;

    final label = _cleanLabel(raw);

    final containers = _parseContainers(product, productUnit);
    final matched = nutritionAmount != null
        ? containers
              .where((c) => c.quantity.amount == nutritionAmount && c.quantity.unit == unit)
              .map((c) => c.name)
              .toSet()
              .singleOrNull
        : null;

    if (nutritionAmount != null) {
      return ServingParseResult(
        label: label ?? matched ?? _defaultName,
        amount: nutritionAmount,
        unit: unit,
        nutritionAmount: nutritionAmount,
      );
    }

    if (raw == null && !hasServingNutrients) {
      final container = containers.length == 1 ? containers.first : null;
      if (container != null && (productUnit == null || container.quantity.unit == productUnit)) {
        return ServingParseResult(
          label: container.name,
          amount: container.quantity.amount,
          unit: container.quantity.unit,
          nutritionAmount: null,
        );
      }
    }

    return ServingParseResult(label: label, amount: null, unit: unit, nutritionAmount: null);
  }

  static Quantity? _parseQuantity(String? text) {
    if (text == null) return null;
    final matches = _quantityRegex.allMatches(text).toList();
    if (matches.length != 1 || RegExp(r'\d\s*[x×*]', caseSensitive: false).hasMatch(text)) return null;
    final match = matches.first;
    final g1 = match.group(1);
    final g2 = match.group(2);
    if (g1 == null || g2 == null) return null;
    return _quantity(_parseNumber(g1), g2);
  }

  static String? _cleanLabel(String? text) {
    if (text == null) return null;
    final noMultipack = text.replaceFirst(RegExp(r'^\s*\d+\s*[x×*]', caseSensitive: false), '');
    final cleaned = noMultipack
        .replaceAll(_quantityRegex, '')
        .replaceAll(RegExp(r'\(\s*\)|\[\s*\]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final trimmed = cleaned.replaceAll(RegExp(r'^[\d\s.,x×*()+/\-]+$'), '').trim();
    if (trimmed.isEmpty ||
        !RegExp(r'\p{L}', unicode: true).hasMatch(trimmed) ||
        RegExp(r'^[\d\s.,x×*()+/\-]+$', caseSensitive: false).hasMatch(trimmed)) {
      return null;
    }
    return trimmed;
  }

  static List<ServingContainer> _parseContainers(Map<String, dynamic> product, QuantityUnit? productUnit) {
    final packaging = product['packagings'] as List<dynamic>?;
    if (packaging == null) return [];
    final total =
        _quantity(_parseNumber(product['product_quantity']), productUnit?.name) ??
        _parseQuantity(_text(product, 'quantity'));
    return [
      for (final part in packaging)
        if (part is Map<String, dynamic>)
          for (final shapeId in [part['shape']?['id'] as String?, part['shape'] as String?])
            if (_containerNames.containsKey(shapeId))
              for (final count in [_parseNumber(part['number_of_units'])])
                if (count == null || count % 1.0 == 0.0)
                  for (final q in [
                    _quantity(
                          _parseNumber(part['quantity_per_unit_value']),
                          _text(part, 'quantity_per_unit_unit'),
                        ) ??
                        _parseQuantity(_text(part, 'quantity_per_unit')) ??
                        (total != null && count != null ? Quantity(total.amount / count, total.unit) : null),
                  ])
                    if (q != null) ServingContainer(_containerNames[shapeId]!, q),
    ];
  }

  static String? _text(Map<String, dynamic> json, String key) {
    final v = json[key];
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isNotEmpty && s != 'null' ? s : null;
  }
}

class Quantity {
  final double amount;
  final QuantityUnit unit;

  const Quantity(this.amount, this.unit);
}

class ServingContainer {
  final String name;
  final Quantity quantity;

  const ServingContainer(this.name, this.quantity);
}

class ServingParseResult {
  final String? label;
  final double? amount;
  final QuantityUnit unit;
  final double? nutritionAmount;

  const ServingParseResult({this.label, this.amount, required this.unit, this.nutritionAmount});
}

/// Validation for manual food entry.
class ManualEntryValidator {
  static String? validate({
    required String name,
    required String barcode,
    required String amount,
    required List<String> values,
  }) {
    if (name.trim().isEmpty) return 'Please enter a name.';
    if (barcode.trim().isNotEmpty && FoodBarcode.validateAndNormalize(barcode) == null) {
      return 'Invalid barcode. Check digits and check digit or leave empty.';
    }
    if (amount.trim().isNotEmpty) {
      final parsed = double.tryParse(amount.trim().replaceAll(',', '.'));
      if (parsed == null || parsed <= 0) return 'Portion size must be greater than 0.';
    }
    if (values.length != 7 ||
        values.take(4).any((v) => double.tryParse(v.trim().replaceAll(',', '.')) == null)) {
      return 'Please enter calories, protein, carbs and fat as valid numbers. 0 is allowed.';
    }
    if (values
        .skip(4)
        .any((v) => v.trim().isNotEmpty && double.tryParse(v.trim().replaceAll(',', '.')) == null)) {
      return 'Please enter optional nutrients as valid numbers or leave empty.';
    }
    final numbers = values.map((v) => double.tryParse(v.trim().replaceAll(',', '.'))).toList();
    if (numbers.first! > 1000 || numbers.skip(1).any((v) => v != null && v > 100)) {
      return 'Please check values per 100 g/ml: max 1000 kcal and 100 g per nutrient.';
    }
    return null;
  }
}

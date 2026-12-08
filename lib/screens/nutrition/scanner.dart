part of '../nutrition_screen.dart';

/// Opens the barcode scanner camera view.
Future<String?> showBarcodeScanner(BuildContext context) async {
  return showAppSheet<String?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _ScannerSheet(),
  );
}

class _ScannerSheet extends StatefulWidget {
  const _ScannerSheet();

  @override
  State<_ScannerSheet> createState() => _ScannerSheetState();
}

class _ScannerSheetState extends State<_ScannerSheet> {
  MobileScannerController? _controller;
  bool _torchOn = false;
  bool _scanned = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: [BarcodeFormat.ean13, BarcodeFormat.ean8, BarcodeFormat.upcA, BarcodeFormat.upcE],
      facing: CameraFacing.back,
      torchEnabled: false,
    );
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_scanned) return;
    final barcode = capture.barcodes.firstOrNull?.rawValue;
    if (barcode == null) return;
    final normalized = FoodBarcode.validateAndNormalize(barcode);
    if (normalized == null) return;

    _scanned = true;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return _sheetFrame(context, [
      SheetTitle(t.scanBarcodeTitle),
      const SizedBox(height: 16),
      Container(
        height: 280,
        decoration: BoxDecoration(
          color: gc.bgRaised2,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: gc.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            MobileScanner(
              controller: _controller!,
              onDetect: _onDetect,
              fit: BoxFit.cover,
              errorBuilder: (context, error) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(PhosphorIconsBold.warningCircle, size: 48, color: gc.warn),
                    const SizedBox(height: 12),
                    Text(
                      t.scanErrorTitle,
                      style: AppTheme.f(16, weight: FontWeight.w700, color: gc.text),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      error.errorDetails?.message ?? t.scanErrorGeneric,
                      textAlign: TextAlign.center,
                      style: AppTheme.f(13, color: gc.textSecondary),
                    ),
                  ],
                ),
              ),
              overlayBuilder: (context, constraints) =>
                  CustomPaint(painter: _ScannerOverlayPainter(gc), size: constraints.biggest),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        t.scanBarcodeHint,
        textAlign: TextAlign.center,
        style: AppTheme.s(13, color: gc.textTertiary, height: 1.4),
      ),
      const SizedBox(height: 20),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RoundAction(
            label: _torchOn ? t.torchOff : t.torchOn,
            size: 56,
            onTap: () {
              _controller?.toggleTorch();
              setState(() => _torchOn = !_torchOn);
            },
            child: Icon(
              _torchOn ? PhosphorIconsFill.flashlight : PhosphorIconsRegular.flashlight,
              size: 22,
              color: gc.text,
            ),
          ),
          const SizedBox(width: 16),
          RoundAction(
            label: t.scanFromGallery,
            size: 56,
            onTap: _pickFromGallery,
            child: Icon(PhosphorIconsBold.image, size: 22, color: gc.text),
          ),
        ],
      ),
      const SizedBox(height: 12),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          t.cancel,
          style: AppTheme.f(14, weight: FontWeight.w700, color: gc.textSecondary),
        ),
      ),
    ]);
  }

  Future<void> _pickFromGallery() async {
    // TODO: Implement gallery picking with mobile_scanner's analyzeImage
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.scanGalleryNotImplemented)));
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  final GymColors gc;
  _ScannerOverlayPainter(this.gc);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gc.bg.withValues(alpha: 0.5)
      ..style = PaintingStyle.fill;

    final scanWidth = size.width * 0.75;
    final scanHeight = scanWidth * 0.55;
    final left = (size.width - scanWidth) / 2;
    final top = (size.height - scanHeight) / 2;
    final rect = Rect.fromLTWH(left, top, scanWidth, scanHeight);

    // Draw dimmed background with hole
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(16)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, paint);

    // Draw corner brackets
    final bracketPaint = Paint()
      ..color = gc.accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    const bracketLength = 30.0;
    const radius = 16.0;

    // Top-left
    canvas.drawPath(
      Path()
        ..moveTo(left, top + radius)
        ..arcToPoint(Offset(left + radius, top), radius: const Radius.circular(radius))
        ..lineTo(left + bracketLength, top),
      bracketPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(left + radius, top)
        ..arcToPoint(Offset(left, top + radius), radius: const Radius.circular(radius))
        ..lineTo(left, top + bracketLength),
      bracketPaint,
    );

    // Top-right
    canvas.drawPath(
      Path()
        ..moveTo(left + scanWidth - radius, top)
        ..arcToPoint(Offset(left + scanWidth, top + radius), radius: const Radius.circular(radius))
        ..lineTo(left + scanWidth - bracketLength, top),
      bracketPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(left + scanWidth, top + radius)
        ..arcToPoint(Offset(left + scanWidth - radius, top), radius: const Radius.circular(radius))
        ..lineTo(left + scanWidth, top + bracketLength),
      bracketPaint,
    );

    // Bottom-left
    canvas.drawPath(
      Path()
        ..moveTo(left, top + scanHeight - radius)
        ..arcToPoint(Offset(left + radius, top + scanHeight), radius: const Radius.circular(radius))
        ..lineTo(left + bracketLength, top + scanHeight),
      bracketPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(left + radius, top + scanHeight)
        ..arcToPoint(Offset(left, top + scanHeight - radius), radius: const Radius.circular(radius))
        ..lineTo(left, top + scanHeight - bracketLength),
      bracketPaint,
    );

    // Bottom-right
    canvas.drawPath(
      Path()
        ..moveTo(left + scanWidth - radius, top + scanHeight)
        ..arcToPoint(
          Offset(left + scanWidth, top + scanHeight - radius),
          radius: const Radius.circular(radius),
        )
        ..lineTo(left + scanWidth - bracketLength, top + scanHeight),
      bracketPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(left + scanWidth, top + scanHeight - radius)
        ..arcToPoint(
          Offset(left + scanWidth - radius, top + scanHeight),
          radius: const Radius.circular(radius),
        )
        ..lineTo(left + scanWidth, top + scanHeight - bracketLength),
      bracketPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Sheet shown after a successful scan, with product details and actions.
Future<void> showScannedProductSheet(BuildContext context, ScannedProduct product, Meal meal) async {
  await showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _ScannedProductSheet(product: product, meal: meal),
  );
}

class _ScannedProductSheet extends StatefulWidget {
  final ScannedProduct product;
  final Meal meal;

  const _ScannedProductSheet({required this.product, required this.meal});

  @override
  State<_ScannedProductSheet> createState() => _ScannedProductSheetState();
}

class _ScannedProductSheetState extends State<_ScannedProductSheet> {
  late bool _perPortion = widget.product.servingAmount != null;
  late double _customAmount = widget.product.servingAmount ?? 100;
  late Meal _meal = widget.meal;
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final p = widget.product;
    final unit = p.unit == QuantityUnit.ml ? 'ml' : 'g';
    final shownNutrients = p.nutrients(_perPortion, _perPortion ? _customAmount : null);

    return _sheetFrame(context, [
      _FoodHeroScanner(photo: p.imageUrl, name: p.name, brand: p.brand),
      const SizedBox(height: 6),
      SheetTitle(p.name, subtitle: p.brand),
      const SizedBox(height: 16),
      if (p.servingAmount != null) ...[
        Center(
          child: SegToggle(
            [
              SegOption(t.per100(unit), !_perPortion, () => setState(() => _perPortion = false)),
              SegOption(t.perServingShort, _perPortion, () => setState(() => _perPortion = true)),
            ],
            hPad: 14,
            vPad: 6,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 12),
      ],
      if (_perPortion && p.servingAmount != null) ...[
        _AmountDialScanner(
          value: _customAmount,
          unit: unit,
          min: 1,
          max: p.unit == QuantityUnit.ml ? 2000 : 1000,
          step: p.unit == QuantityUnit.ml ? 10 : 5,
          onChanged: (v) => setState(() => _customAmount = v),
        ),
        const SizedBox(height: 16),
      ],
      _ValueRowsScanner(
        per: shownNutrients,
        title: _perPortion ? t.perServingShort : t.per100(unit),
        approx: !p.nameKnown,
      ),
      const SizedBox(height: 16),
      _MealPicker(value: _meal, onPick: (m) => setState(() => _meal = m)),
      const SizedBox(height: 20),
      PrimaryButton(
        label: _loading ? t.save : t.logAmount(_energy(shownNutrients.kcal ?? 0)),
        onTap: _loading ? null : _logFood,
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: _loading ? null : _saveToLibrary,
        child: Text(
          t.saveToMyFoods,
          style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textSecondary),
        ),
      ),
      const SizedBox(height: 8),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          t.cancel,
          style: AppTheme.f(13, weight: FontWeight.w700, color: gc.danger),
        ),
      ),
    ]);
  }

  Future<void> _logFood() async {
    setState(() => _loading = true);
    try {
      final p = widget.product;
      final grams = p.unit == QuantityUnit.ml ? _customAmount : _customAmount;
      final macros = _toMacros(p.nutrients(_perPortion, _perPortion ? _customAmount : null));
      final food = fit.saveFood(
        name: p.name,
        photo: p.imageUrl ?? '',
        serving: p.servingLabel ?? '',
        grams: grams,
        liquid: p.unit == QuantityUnit.ml,
        macros: macros,
      );
      fit.logFood(food, servings: 1, meal: _meal);
      if (mounted) {
        Navigator.of(context).pop();
        _showLoggedToast(context, food.name, _energy(macros.kcal));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveToLibrary() async {
    final p = widget.product;
    final macros = _toMacros(p.per100);
    final food = fit.saveFood(
      name: p.name,
      photo: p.imageUrl ?? '',
      serving: p.servingLabel ?? '',
      grams: 100,
      liquid: p.unit == QuantityUnit.ml,
      macros: macros,
      group: '',
    );
    if (mounted) {
      Navigator.of(context).pop();
      showNotchToast(
        context,
        t.savedToMyFoods,
        subtitle: food.name,
        icon: PhosphorIconsFill.bookmarkSimple,
        accent: context.gc.sage,
      );
    }
  }

  Macros _toMacros(ScannedNutrients n) => Macros(
    kcal: n.kcal ?? 0,
    protein: n.protein ?? 0,
    carbs: n.carbs ?? 0,
    fat: n.fat ?? 0,
    fiber: n.fiber ?? 0,
    sugar: n.sugar ?? 0,
    sodium: n.sodium ?? 0,
    chol: n.cholesterol ?? 0,
    sat: n.saturated ?? 0,
    trans: n.trans ?? 0,
    mono: n.monounsaturated ?? 0,
    poly: n.polyunsaturated ?? 0,
    iron: 0,
    potassium: 0,
  );

  String _energy(double kcal) => '${fit.energyOf(kcal)} ${fit.energyUnit}';

  void _showLoggedToast(BuildContext context, String name, String energy) {
    showNotchToast(
      context,
      t.loggedFood,
      subtitle: '$name · $energy',
      icon: PhosphorIconsFill.checkCircle,
      accent: context.gc.sage,
    );
  }
}

class _FoodHeroScanner extends StatelessWidget {
  final String? photo;
  final String name;
  final String? brand;

  const _FoodHeroScanner({required this.photo, required this.name, this.brand});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return SizedBox(
      height: 140,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 220,
            height: 160,
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [gc.accent.withValues(alpha: 0.16), gc.accent.withValues(alpha: 0)],
              ),
            ),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.82, end: 1),
            duration: const Duration(milliseconds: 520),
            curve: Curves.easeOutBack,
            builder: (context, s, child) => Transform.scale(scale: s, child: child),
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                color: gc.bgRaised2,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: gc.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: photo != null
                  ? Image.network(photo!, fit: BoxFit.cover, errorBuilder: (_, _, _) => _placeholder(gc))
                  : _placeholder(gc),
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder(GymColors gc) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(PhosphorIconsRegular.package, size: 36, color: gc.accent),
      const SizedBox(height: 8),
      Text(
        name,
        style: AppTheme.f(11, weight: FontWeight.w700, color: gc.text),
        textAlign: TextAlign.center,
      ),
    ],
  );
}

class _AmountDialScanner extends StatelessWidget {
  const _AmountDialScanner({
    required this.value,
    required this.unit,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
  });

  final double value;
  final String unit;
  final double min;
  final double max;
  final double step;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Column(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () async {
            final v = await askNumber(
              context,
              title: t.amountIn(unit),
              initial: value.toStringAsFixed(step < 1 ? 1 : 0),
              decimal: true,
            );
            if (v != null && v > 0) onChanged(v.clamp(min, max * 4));
          },
          child: Ltr(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value == value.roundToDouble() ? value.round().toString() : value.toStringAsFixed(1),
                  style: AppTheme.f(54, weight: FontWeight.w800, color: gc.text, height: 1.05),
                ),
                const SizedBox(width: 8),
                Text(
                  unit,
                  style: AppTheme.f(19, weight: FontWeight.w700, color: gc.textSecondary),
                ),
                const SizedBox(width: 6),
                Icon(PhosphorIconsBold.pencilSimple, size: 13, color: gc.textTertiary),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        RulerPicker(
          value: value.clamp(min, max),
          min: min,
          max: max,
          step: step,
          majorEvery: 10,
          height: 72,
          label: (v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _ValueRowsScanner extends StatelessWidget {
  const _ValueRowsScanner({required this.per, required this.title, this.approx = false});

  final ScannedNutrients per;
  final String title;
  final bool approx;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    Widget row(String label, String value, Color dot) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.textSecondary),
            ),
          ),
          Text(
            value,
            style: AppTheme.f(14, weight: FontWeight.w800, color: gc.text),
          ),
        ],
      ),
    );

    final kcal = per.kcal?.round() ?? 0;
    final protein = per.protein ?? 0;
    final carbs = per.carbs ?? 0;
    final fat = per.fat ?? 0;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: AppTheme.f(
                    10.5,
                    weight: FontWeight.w800,
                    color: gc.textTertiary,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
              if (approx) ...[
                Icon(PhosphorIconsBold.approximateEquals, size: 12, color: gc.warn),
                const SizedBox(width: 4),
                Text(
                  t.approxValues,
                  style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.warn),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          row(sentenceCase(t.kcalLabel), _fmt(kcal), gc.text),
          row(sentenceCase(t.macroProtein), '${_fmt(protein)} g', gc.protein),
          row(sentenceCase(t.macroCarbs), '${_fmt(carbs)} g', gc.carbs),
          row(sentenceCase(t.macroFat), '${_fmt(fat)} g', gc.fat),
          if ((per.fiber ?? 0) > 0) row(t.fiberLabel, '${_fmt(per.fiber!)} g', gc.sage),
          if ((per.sugar ?? 0) > 0) row(t.sugarLabel, '${_fmt(per.sugar!)} g', gc.warn),
          if ((per.sodium ?? 0) > 0) row(t.sodiumLabel, '${per.sodium!.round()} mg', gc.info),
          if ((per.cholesterol ?? 0) > 0)
            row(t.cholesterolLabel, '${per.cholesterol!.round()} mg', gc.textSecondary),
        ],
      ),
    );
  }

  String _fmt(num v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);
}

/// Manual barcode entry sheet.
Future<String?> showManualBarcodeEntry(BuildContext context) async {
  return showAppSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) => const _ManualBarcodeSheet(),
  );
}

class _ManualBarcodeSheet extends StatefulWidget {
  const _ManualBarcodeSheet();

  @override
  State<_ManualBarcodeSheet> createState() => _ManualBarcodeSheetState();
}

class _ManualBarcodeSheetState extends State<_ManualBarcodeSheet> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return _sheetFrame(context, [
      SheetTitle(t.manualBarcodeTitle),
      const SizedBox(height: 16),
      _TextInput(controller: _controller, hint: t.barcodeHint, label: t.barcodeLabel),
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, style: AppTheme.f(12, color: gc.danger)),
      ],
      const SizedBox(height: 20),
      PrimaryButton(label: t.lookup, onTap: _submit),
      const SizedBox(height: 8),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          t.cancel,
          style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textSecondary),
        ),
      ),
    ]);
  }

  void _submit() {
    final normalized = FoodBarcode.validateAndNormalize(_controller.text.trim());
    if (normalized == null) {
      setState(() => _error = t.barcodeInvalid);
      HapticFeedback.heavyImpact();
      return;
    }
    Navigator.of(context).pop(normalized);
  }
}

/// History of scanned products.
Future<void> showScannerHistory(BuildContext context) async {
  await showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _ScannerHistorySheet(),
  );
}

class _ScannerHistorySheet extends StatefulWidget {
  const _ScannerHistorySheet();

  @override
  State<_ScannerHistorySheet> createState() => _ScannerHistorySheetState();
}

class _ScannerHistorySheetState extends State<_ScannerHistorySheet> {
  late Future<List<ScannedProduct>> _historyFuture;
  final _cacheFuture = FoodScannerCache.create();

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  void _loadHistory() {
    _historyFuture = _cacheFuture.then((c) => c.history());
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return _sheetFrame(context, [
      SheetTitle(t.scannerHistoryTitle),
      const SizedBox(height: 16),
      FutureBuilder<List<ScannedProduct>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: CircularProgressIndicator(color: gc.accent),
              ),
            );
          }
          final products = snapshot.data ?? [];
          if (products.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  t.scannerHistoryEmpty,
                  style: AppTheme.s(13, color: gc.textTertiary, height: 1.4),
                ),
              ),
            );
          }
          return Column(
            children: [
              for (final p in products)
                _HistoryTile(
                  product: p,
                  onTap: () {
                    Navigator.of(context).pop();
                    showScannedProductSheet(context, p, fit.defaultMeal);
                  },
                  onDelete: () async {
                    final cache = await _cacheFuture;
                    await cache.delete(p.id);
                    _loadHistory();
                    setState(() {});
                  },
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 20),
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          t.done,
          style: AppTheme.f(14, weight: FontWeight.w700, color: gc.accent),
        ),
      ),
    ]);
  }
}

class _HistoryTile extends StatelessWidget {
  final ScannedProduct product;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _HistoryTile({required this.product, required this.onTap, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: onTap,
      scale: 0.98,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: gc.bgRaised,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: gc.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: product.imageUrl != null
                  ? Image.network(product.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => _icon(gc))
                  : _icon(gc),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(13, weight: FontWeight.w700, color: gc.text),
                  ),
                  if (product.brand != null)
                    Text(
                      product.brand!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(11, color: gc.textSecondary),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    '${product.barcode} · ${_fmtDate(product.fetchedAt)}',
                    style: AppTheme.f(10.5, color: gc.textTertiary),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(PhosphorIconsRegular.trash, size: 18, color: gc.danger),
              onPressed: onDelete,
              tooltip: t.delete,
            ),
          ],
        ),
      ),
    );
  }

  Widget _icon(GymColors gc) => Icon(PhosphorIconsRegular.package, size: 20, color: gc.textTertiary);

  String _fmtDate(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.day}.${d.month}.${d.year}';
  }
}

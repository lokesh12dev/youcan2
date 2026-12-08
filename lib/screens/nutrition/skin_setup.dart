// Skin & Nutrition — Routine Setup Screen
// Optional questions to personalize routine, with skip options

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../services/skin_catalog.dart';
import '../../../services/skin_reminder.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/svg_icon.dart';
import '../../../widgets/ui_kit.dart';
import 'skin_lesson.dart';

class SkinSetupScreen extends StatefulWidget {
  const SkinSetupScreen({super.key, this.catalog});

  /// Optional catalog for testing. If null, uses SkinCatalog.instance.
  final SkinCatalog? catalog;

  @override
  State<SkinSetupScreen> createState() => _SkinSetupScreenState();
}

class _SkinSetupScreenState extends State<SkinSetupScreen> {
  final SkinState _skinState = SkinState.instance;
  int _step = 0;
  RoutineSetup _setup = const RoutineSetup();

  @override
  void initState() {
    super.initState();
    _setup = _skinState.setup;
  }

  SkinCatalog get _catalog => widget.catalog ?? SkinCatalog.instance;

  List<_SetupStep> get _steps => [
    _SetupStep(
      key: 'skinType',
      title: t.setupSkinType,
      subtitle: t.setupSkinTypeHint,
      options: [
        _Option('normal', t.skinTypeNormal, t.skinTypeNormalHint),
        _Option('dry', t.skinTypeDry, t.skinTypeDryHint),
        _Option('oily', t.skinTypeOily, t.skinTypeOilyHint),
        _Option('combination', t.skinTypeCombination, t.skinTypeCombinationHint),
        _Option('unsure', t.skinUnsure, ''),
      ],
    ),
    _SetupStep(
      key: 'sensitivity',
      title: t.setupSensitivity,
      subtitle: t.setupSensitivityHint,
      options: [
        _Option('none', t.sensitivityNone, t.sensitivityNoneHint),
        _Option('mild', t.sensitivityMild, t.sensitivityMildHint),
        _Option('reactive', t.sensitivityReactive, t.sensitivityReactiveHint),
      ],
    ),
    _SetupStep(
      key: 'ageRange',
      title: t.setupAgeRange,
      subtitle: t.setupAgeRangeHint,
      options: [
        _Option('under18', t.skinUnder18, ''),
        _Option('18-25', '18–25', ''),
        _Option('26-35', '26–35', ''),
        _Option('36-45', '36–45', ''),
        _Option('46-55', '46–55', ''),
        _Option('55+', '55+', ''),
      ],
    ),
    _SetupStep(
      key: 'amTime',
      title: t.setupMorningBudget,
      subtitle: t.setupMinutesBudget,
      isNumeric: true,
      min: 1,
      max: 30,
    ),
    _SetupStep(
      key: 'pmTime',
      title: t.setupEveningBudget,
      subtitle: t.setupMinutesBudget,
      isNumeric: true,
      min: 1,
      max: 30,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final step = _steps[_step];

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            // Header with progress
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  RoundBtn(icon: Ic.chevronLeft, onTap: _onBack),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${t.setupStep} ${_step + 1} ${t.stepOf} ${_steps.length}',
                          style: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.textSecondary),
                        ),
                        Text(
                          t.buildMyRoutine,
                          style: AppTheme.d(22, weight: FontWeight.w700, color: gc.text, height: 1.1),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _skipAll,
                    child: Text(
                      t.skinSkipAssessment,
                      style: AppTheme.f(14, weight: FontWeight.w700, color: gc.accent),
                    ),
                  ),
                ],
              ),
            ),
            // Progress bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LinearProgressIndicator(
                value: (_step + 1) / _steps.length,
                backgroundColor: gc.bgRaised2,
                color: gc.accent,
                minHeight: 4,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            // Step content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      style: AppTheme.f(17, weight: FontWeight.w700, color: gc.text, height: 1.3),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      step.subtitle,
                      style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
                    ),
                    const SizedBox(height: 24),
                    if (step.key == 'skinType')
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const SkinLessonScreen(lessonId: 'reference:daily-care'),
                          ),
                        ),
                        child: Text(t.skinSkinTypeHelp),
                      ),
                    if (step.isNumeric)
                      _NumericInput(
                        value: step.key == 'amTime' ? _setup.amTimeMinutes : _setup.pmTimeMinutes,
                        min: step.min!,
                        max: step.max!,
                        onChanged: (v) => setState(() {
                          if (step.key == 'amTime') {
                            _setup = _setup.copyWith(amTimeMinutes: v);
                          } else {
                            _setup = _setup.copyWith(pmTimeMinutes: v);
                          }
                        }),
                      )
                    else
                      _OptionsInput(
                        options: step.options,
                        selected: _selectedForStep(step),
                        onSelect: (key) => setState(() => _setup = _updateSetup(step.key, key)),
                      ),
                  ],
                ),
              ),
            ),
            // Next/Continue button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: Column(
                children: [
                  TextButton(onPressed: _skipQuestion, child: Text(t.skinSkipQuestion)),
                  PrimaryButton(label: _step == _steps.length - 1 ? t.setupPreview : t.next, onTap: _onNext),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _selectedForStep(_SetupStep step) {
    switch (step.key) {
      case 'skinType':
        return _setup.skinType;
      case 'sensitivity':
        return _setup.sensitivity;
      case 'ageRange':
        return _setup.ageRange;
      case 'amTime':
        return _setup.amTimeMinutes?.toString();
      case 'pmTime':
        return _setup.pmTimeMinutes?.toString();
    }
    return null;
  }

  RoutineSetup _updateSetup(String key, String value) {
    switch (key) {
      case 'skinType':
        return _setup.copyWith(skinType: value);
      case 'sensitivity':
        return _setup.copyWith(sensitivity: value);
      case 'ageRange':
        return _setup.copyWith(ageRange: value);
      case 'amTime':
        return _setup.copyWith(amTimeMinutes: int.tryParse(value));
      case 'pmTime':
        return _setup.copyWith(pmTimeMinutes: int.tryParse(value));
    }
    return _setup;
  }

  void _onBack() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      Navigator.of(context).pop();
    }
  }

  void _skipQuestion() {
    setState(() {
      _setup = RoutineSetup(
        skinType: _step == 0 ? null : _setup.skinType,
        sensitivity: _step == 1 ? null : _setup.sensitivity,
        ageRange: _step == 2 ? null : _setup.ageRange,
        amTimeMinutes: _step == 3 ? null : _setup.amTimeMinutes,
        pmTimeMinutes: _step == 4 ? null : _setup.pmTimeMinutes,
      );
    });
    _onNext();
  }

  void _onNext() {
    if (_step < _steps.length - 1) {
      setState(() => _step++);
    } else {
      // Preview routine
      _setup = _setup.copyWith(completedAt: DateTime.now());
      _openPreview(_setup);
    }
  }

  void _skipAll() => _openPreview(const RoutineSetup(), personalOnly: true);

  Future<void> _openPreview(RoutineSetup draft, {bool personalOnly = false}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SkinRoutinePreviewScreen(draft: draft, catalog: _catalog, personalOnly: personalOnly),
      ),
    );
    if (saved == true && mounted) Navigator.of(context).pop(true);
  }
}

class _SetupStep {
  const _SetupStep({
    required this.key,
    required this.title,
    required this.subtitle,
    this.options = const [],
    this.isNumeric = false,
    this.min,
    this.max,
  });

  final String key;
  final String title;
  final String subtitle;
  final List<_Option> options;
  final bool isNumeric;
  final int? min;
  final int? max;
}

class _Option {
  const _Option(this.key, this.label, this.detail);
  final String key;
  final String label;
  final String detail;
}

class _OptionsInput extends StatelessWidget {
  const _OptionsInput({required this.options, required this.selected, required this.onSelect});

  final List<_Option> options;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _OptionTile(
            option: options[i],
            selected: selected == options[i].key,
            onTap: () => onSelect(options[i].key),
          ),
        ],
      ],
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({required this.option, required this.selected, required this.onTap});

  final _Option option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? gc.accentSoft : gc.bgRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? gc.accent : gc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: selected ? gc.accent : gc.bgRaised2,
                shape: BoxShape.circle,
                border: Border.all(color: selected ? gc.accent : gc.border),
              ),
              child: selected ? Center(child: Icon(Icons.check, size: 16, color: gc.onEmber)) : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.label,
                    style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                  ),
                  if (option.detail.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      option.detail,
                      style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NumericInput extends StatelessWidget {
  const _NumericInput({required this.value, required this.min, required this.max, required this.onChanged});

  final int? value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _NumButton(
              icon: Icons.remove,
              onTap: () {
                if ((value ?? min) > min) onChanged((value ?? min) - 1);
              },
            ),
            const SizedBox(width: 32),
            Text(
              '${value ?? min} ${t.minutesShort}',
              style: AppTheme.d(36, weight: FontWeight.w700, color: gc.text, height: 1.1),
            ),
            const SizedBox(width: 32),
            _NumButton(
              icon: Icons.add,
              onTap: () {
                if ((value ?? min) < max) onChanged((value ?? min) + 1);
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Slider(
          value: (value ?? min).toDouble(),
          min: min.toDouble(),
          max: max.toDouble(),
          divisions: max - min,
          onChanged: (v) => onChanged(v.round()),
          activeColor: gc.accent,
          inactiveColor: gc.border,
        ),
      ],
    );
  }
}

class _NumButton extends StatelessWidget {
  const _NumButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: gc.bgRaised2,
          shape: BoxShape.circle,
          border: Border.all(color: gc.border),
        ),
        child: Center(child: Icon(icon, size: 22, color: gc.text)),
      ),
    );
  }
}

// Preview screen after setup
class SkinRoutinePreviewScreen extends StatefulWidget {
  const SkinRoutinePreviewScreen({
    super.key,
    this.draft = const RoutineSetup(),
    this.catalog,
    this.personalOnly = false,
  });
  final RoutineSetup draft;
  final SkinCatalog? catalog;
  final bool personalOnly;

  @override
  State<SkinRoutinePreviewScreen> createState() => _SkinRoutinePreviewScreenState();
}

class _SkinRoutinePreviewScreenState extends State<SkinRoutinePreviewScreen> {
  final _personal = <String, TextEditingController>{};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    for (final period in ['AM', 'PM']) {
      final existing = SkinState.instance.routine
          ?.stepsFor(period)
          .where((step) => step.isPersonal)
          .firstOrNull;
      _personal[period] = TextEditingController(text: existing?.name);
    }
  }

  @override
  void dispose() {
    for (final controller in _personal.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save(List<RoutineStep> recommendations) async {
    if (_saving) return;
    final now = DateTime.now();
    final existing = SkinState.instance.routine;
    final steps = recommendations.isNotEmpty
        ? recommendations
        : [
            for (final entry in _personal.entries)
              if (entry.value.text.trim().isNotEmpty)
                existing
                        ?.stepsFor(entry.key)
                        .where((s) => s.isPersonal && s.name == entry.value.text.trim())
                        .firstOrNull ??
                    RoutineStep(
                      id: 'personal:${entry.key}:${now.microsecondsSinceEpoch}',
                      name: entry.value.text.trim(),
                      description: t.skinSelfChosenStep,
                      iconName: 'list-checks',
                      period: entry.key,
                    ),
          ];
    if (steps.isEmpty) return;
    setState(() => _saving = true);
    try {
      await SkinState.instance.saveRoutine(
        UserRoutine(
          id: existing?.id ?? 'routine_${now.microsecondsSinceEpoch}',
          name: t.myRoutine,
          steps: steps,
          createdAt: existing?.createdAt ?? now,
        ),
        setup: recommendations.isEmpty ? const RoutineSetup() : widget.draft,
      );
      if (SkinState.instance.reminderEnabled) unawaited(SkinReminder.instance.sync());
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.skinRoutineSaveFailed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final catalog = widget.catalog ?? SkinCatalog.instance;
    final steps = widget.personalOnly ? const <RoutineStep>[] : catalog.routineSteps(widget.draft);

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Row(
                children: [
                  RoundBtn(icon: Ic.chevronLeft, onTap: () => Navigator.of(context).pop()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.setupPreview,
                          style: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.textSecondary),
                        ),
                        Text(
                          t.myRoutine,
                          style: AppTheme.d(22, weight: FontWeight.w700, color: gc.text, height: 1.1),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Routine list
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  if (steps.isEmpty) ...[
                    Text(t.skinManualRoutineTitle, style: AppTheme.f(20, color: gc.text)),
                    const SizedBox(height: 8),
                    Text(t.skinManualRoutineBody),
                    const SizedBox(height: 16),
                    for (final entry in _personal.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: TextField(
                          key: ValueKey('skin-personal-${entry.key}'),
                          controller: entry.value,
                          maxLength: 100,
                          enabled: !_saving,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: entry.key == 'AM' ? t.skinOwnMorning : t.skinOwnEvening,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                  ],
                  for (final period in ['AM', 'PM']) ...[
                    if (steps.any((s) => s.period == period)) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 16, bottom: 8),
                        child: Row(
                          children: [
                            Icon(
                              period == 'AM' ? PhosphorIconsRegular.sun : PhosphorIconsRegular.moon,
                              size: 18,
                              color: gc.accent,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              period == 'AM' ? t.am : t.pm,
                              style: AppTheme.f(
                                14,
                                weight: FontWeight.w700,
                                color: gc.textSecondary,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final step in steps.where((s) => s.period == period)) _PreviewStepTile(step: step),
                    ],
                  ],
                ],
              ),
            ),
            // Save button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: PrimaryButton(
                label: t.setupSaveRoutine,
                onTap: _saving || (steps.isEmpty && _personal.values.every((c) => c.text.trim().isEmpty))
                    ? null
                    : () => _save(steps),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewStepTile extends StatelessWidget {
  const _PreviewStepTile({required this.step});
  final RoutineStep step;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: gc.accentSoft, shape: BoxShape.circle),
              child: Center(child: Icon(step.iconName.phosphorIcon, size: 18, color: gc.accent)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.name,
                    style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text),
                  ),
                  Text(
                    step.description,
                    style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(PhosphorIconsRegular.arrowRight, size: 18, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

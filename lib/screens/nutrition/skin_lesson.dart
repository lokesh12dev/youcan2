// Skin & Nutrition — Lesson Screen
// Read/Guide mode with optional video, step cards, and log actions

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../models/nutrition.dart';
import '../../../models/skin_nutrition.dart';
import '../../../services/food_library.dart';
import '../../../services/skin_catalog.dart';
import '../../../state/fit_state.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/glass.dart';
import '../../../widgets/liquid_notch.dart';
import '../../../widgets/ui_kit.dart';
import '../nutrition_screen.dart' show showEntrySheet;
import 'skin_heading.dart';
import 'skin_library.dart';
import 'skin_player.dart';

class SkinLessonScreen extends StatefulWidget {
  const SkinLessonScreen({super.key, required this.lessonId, this.startChapter}) : _fixtureCatalog = null;

  @visibleForTesting
  const SkinLessonScreen.testOnly({
    super.key,
    required this.lessonId,
    required SkinCatalog catalog,
    this.startChapter,
  }) : _fixtureCatalog = catalog;

  final String lessonId;
  final int? startChapter;
  final SkinCatalog? _fixtureCatalog;

  @override
  State<SkinLessonScreen> createState() => _SkinLessonScreenState();
}

class _SkinLessonScreenState extends State<SkinLessonScreen> {
  SkinCatalog get _catalog => widget._fixtureCatalog ?? SkinCatalog.instance;
  SkinLesson? _lesson;
  int _currentStep = 0;
  final _player = GlobalKey<SkinPlayerState>();
  FoodEntry? _lastLog;
  bool _logging = false;
  final _checkedIngredients = <int>{};
  _LessonMode _mode = _LessonMode.read;
  bool _pauseAtStep = false;
  bool _timerRunning = false;
  Duration _elapsed = Duration.zero;
  Timer? _stepTimer;

  @override
  void initState() {
    super.initState();
    _loadLesson();
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    super.dispose();
  }

  void _toggleTimer() {
    if (_timerRunning) {
      _stepTimer?.cancel();
      setState(() => _timerRunning = false);
      return;
    }
    setState(() => _timerRunning = true);
    _stepTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed += const Duration(seconds: 1));
    });
  }

  void _resetTimer() {
    _stepTimer?.cancel();
    setState(() {
      _timerRunning = false;
      _elapsed = Duration.zero;
    });
  }

  String get _elapsedLabel {
    final minutes = _elapsed.inMinutes.toString().padLeft(2, '0');
    final seconds = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  void _loadLesson() {
    _lesson = _catalog.lessonById(widget.lessonId);
    setState(() {
      if (_lesson != null) {
        final saved = SkinState.instance.getResume(widget.lessonId);
        final index = widget.startChapter ?? (saved?.revision == _lesson!.revision ? saved?.chapterIndex : 0);
        _currentStep = (index ?? 0).clamp(0, _lesson!.steps.length - 1);
        if (widget.startChapter != null) {
          _mode = _LessonMode.guide;
        } else if (_lesson!.hasApprovedMedia) {
          _mode = _LessonMode.watch;
        }
      }
    });
  }

  void _selectStep(int step) {
    final lesson = _lesson!;
    setState(() => _currentStep = step);
    _player.currentState?.selectAction(step);
    SkinState.instance.updateResume(lesson.id, chapterIndex: step, revision: lesson.revision);
  }

  Future<void> _openLogSheet(SkinLesson lesson) async {
    if (_logging || !fit.nutritionBeta || !lesson.canLog || !lesson.hasVerifiedPortion) return;
    if (_catalog.portionLines(lesson, language: appLanguage) == null) {
      showNotchToast(context, t.skinLogUnavailableReason, icon: PhosphorIconsRegular.info, sound: false);
      return;
    }
    // Stable operation id for this confirmation. A double tap or retry reuses
    // it, while a new confirmed serving gets a new id.
    setState(() => _logging = true);
    final opId = 'portion-${DateTime.now().microsecondsSinceEpoch}';
    final choice = await showAppSheet<_LogChoice>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LogSheet(
        catalog: _catalog,
        lesson: lesson,
        initialMeal: fit.defaultMeal,
        initialDay: fit.nutritionDay,
      ),
    );
    if (!mounted) return;
    setState(() => _logging = false);
    if (choice == null || !fit.nutritionBeta) return;
    final lines = _catalog.portionLines(lesson, language: appLanguage, factor: choice.factor);
    if (lines == null) {
      showNotchToast(context, t.skinLogUnavailableReason, icon: PhosphorIconsRegular.info, sound: false);
      return;
    }
    final per = lines.fold(Macros.zero, (Macros sum, line) => sum + line.total);
    final grams = _catalog.basePortionGrams(lesson)! * choice.factor;
    final entry = fit.entryForPortion(
      id: opId,
      name: lesson.name,
      per: per,
      grams: grams,
      meal: choice.meal,
      day: choice.day,
      liquid: lesson.route == ContentRoute.drink,
    );
    setState(() => _logging = true);
    final logged = fit.logFoodEntry(entry);
    if (!mounted) return;
    setState(() {
      _logging = false;
      if (logged != null) _lastLog = logged;
    });
    if (logged != null) {
      showNotchToast(
        context,
        t.skinServingLogged,
        icon: PhosphorIconsRegular.checkCircle,
        accent: context.gc.sage,
        sound: false,
      );
    }
  }

  void _undoLog() {
    final entry = _lastLog;
    if (entry == null) return;
    fit.removeEntry(entry.id);
    setState(() => _lastLog = null);
    showNotchToast(context, t.skinLogRemoved, icon: PhosphorIconsRegular.arrowCounterClockwise, sound: false);
  }

  Future<void> _viewLog() async {
    final entry = _lastLog;
    if (entry == null) return;
    await showEntrySheet(context, entry);
    if (!mounted || _lastLog?.id != entry.id) return;
    setState(() => _lastLog = fit.foodLog.where((logged) => logged.id == entry.id).firstOrNull);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final lesson = _lesson;

    if (lesson == null) {
      return _LessonNotFound();
    }

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          SkinState.instance.clearActiveLesson();
        }
      },
      child: Scaffold(
        backgroundColor: gc.pageBg,
        body: SafeArea(
          bottom: false,
          child: CustomScrollView(
            slivers: [
              // Lesson header
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: _LessonHeader(
                    lesson: lesson,
                    currentStep: _currentStep,
                    onBack: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
              if (lesson.reference case (final source, final url))
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                         if (lesson.isReferenceArticle)
                           Text(t.skinReferenceScope, style: AppTheme.f(14, color: gc.textSecondary)),
                        TextButton(
                          onPressed: () async {
                            if (!await launchUrl(Uri.parse(url)) && context.mounted) {
                              ScaffoldMessenger.of(
                                context,
                              ).showSnackBar(SnackBar(content: Text(t.skinSourceOpenFailed)));
                            }
                          },
                          child: Text(source),
                        ),
                      ],
                    ),
                  ),
                ),
              // Safety/correctness card
              if (lesson.safety != SafetyLevel.none) SliverToBoxAdapter(child: _SafetyCard(lesson: lesson)),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final (mode, label) in [
                        if (lesson.hasApprovedMedia) (_LessonMode.watch, t.skinWatch),
                        (_LessonMode.read, t.skinRead),
                        (_LessonMode.guide, t.skinGuideMode),
                      ])
                        Semantics(
                          selected: _mode == mode,
                          child: TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              backgroundColor: _mode == mode ? gc.accentSoft : null,
                            ),
                            onPressed: () => setState(() => _mode = mode),
                            child: Text(label),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_mode == _LessonMode.watch)
                SliverToBoxAdapter(
                  child: SkinPlayer(
                    key: _player,
                    lesson: lesson,
                    initialStep: _currentStep,
                    onAction: (step) {
                      setState(() => _currentStep = step);
                      if (_pauseAtStep) _player.currentState?.pause();
                    },
                  ),
                ),
              if (_mode == _LessonMode.read) ...[
                if (lesson.items.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.skinIngredientsAndAmounts, style: AppTheme.f(18, color: gc.text)),
                          for (final (index, item) in lesson.items.indexed)
                            if (lesson.route == ContentRoute.food || lesson.route == ContentRoute.drink)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    label: item.name,
                                    child: Checkbox(
                                      value: _checkedIngredients.contains(index),
                                      onChanged: (checked) => setState(() {
                                        if (checked == true) {
                                          _checkedIngredients.add(index);
                                        } else {
                                          _checkedIngredients.remove(index);
                                        }
                                      }),
                                    ),
                                  ),
                                  Expanded(
                                    child: _IngredientRow(item: item, route: lesson.route),
                                  ),
                                ],
                              )
                            else
                              _IngredientRow(item: item, route: lesson.route),
                        ],
                      ),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverList.builder(
                    itemCount: lesson.steps.length,
                    itemBuilder: (_, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _StepCard(lesson: lesson, stepIndex: index),
                    ),
                  ),
                ),
                SliverToBoxAdapter(child: _LessonNotes(lesson: lesson)),
              ] else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _StepCard(lesson: lesson, stepIndex: _currentStep),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: gc.bgRaised,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: gc.border),
                          ),
                          child: Text(
                            _elapsedLabel,
                            style: AppTheme.f(16, weight: FontWeight.w700, color: gc.text).copyWith(
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _timerRunning ? t.skinPause : t.skinPlay,
                          onPressed: _toggleTimer,
                          icon: Icon(_timerRunning ? Icons.pause_circle_outline : Icons.play_circle_outline),
                        ),
                        IconButton(
                          tooltip: t.skinRetry,
                          onPressed: _resetTimer,
                          icon: const Icon(Icons.restart_alt_rounded),
                        ),
                        TextButton.icon(
                          onPressed: () => _player.currentState?.replayAction(),
                          icon: const Icon(Icons.replay_rounded, size: 18),
                          label: Text(t.skinReplayStep),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Switch(
                              value: _pauseAtStep,
                              onChanged: (value) => setState(() => _pauseAtStep = value),
                            ),
                            Text(t.skinPauseAtStep, style: AppTheme.f(13, color: gc.textSecondary)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              // Confirmation after a verified serving log
              if (_lastLog != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: _LoggedBar(entry: _lastLog!, onUndo: _undoLog, onView: _viewLog),
                  ),
                ),
              // Navigation
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: _LessonNav(
                    lesson: lesson,
                    currentStep: _currentStep,
                    showSteps: _mode != _LessonMode.read,
                    onPrev: () => _selectStep(_currentStep - 1),
                    onNext: () => _selectStep(_currentStep + 1),
                    canLog: fit.nutritionBeta && lesson.canLog && lesson.hasVerifiedPortion,
                    logging: _logging,
                    onLog: () => _openLogSheet(lesson),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _LessonMode { watch, read, guide }

class _LessonNotes extends StatelessWidget {
  const _LessonNotes({required this.lesson});
  final SkinLesson lesson;

  @override
  Widget build(BuildContext context) {
    final sections = [
      if (lesson.equipment.isNotEmpty) (t.skinEquipment, lesson.equipment.join('\n')),
      if (lesson.allergens.isNotEmpty) (t.skinAllergens, lesson.allergens.join(' · ')),
      if (lesson.storageNote case final String note) (t.skinStorage, note),
      if (lesson.substitutionNote case final String note) (t.skinSubstitutions, note),
      if (lesson.nutritionNote case final String note) (t.skinNutritionPreview, note),
      if (lesson.evidence.isNotEmpty)
        (
          t.skinEvidence,
          lesson.evidence.map((item) => '${item.title}\n${item.source} · ${item.reviewedOn}').join('\n\n'),
        ),
    ];
    return Column(
      children: [
        for (final (label, detail) in sections)
          ExpansionTile(
            title: Text(label),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            children: [Text(detail)],
          ),
      ],
    );
  }
}

class _LessonHeader extends StatelessWidget {
  const _LessonHeader({required this.lesson, required this.currentStep, required this.onBack});

  final SkinLesson lesson;
  final int currentStep;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SkinBackButton(onPressed: onBack),
            const Spacer(),
            _SaveButton(lesson: lesson),
          ],
        ),
        Text(
          '${lesson.category.localizedTitle} · ${lesson.isReferenceArticle ? t.skinReferenceArticle : lesson.format.label}',
          style: AppTheme.f(14, color: gc.accent),
        ),
        const SizedBox(height: 6),
        SkinHeading(lesson.name, size: 36),
        const SizedBox(height: 6),
        Text(lesson.detail, style: AppTheme.f(16, color: gc.textSecondary)),
        if (currentStep > 0) Text('${t.step} ${currentStep + 1} ${t.stepOf} ${lesson.steps.length}'),
      ],
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.lesson});

  final SkinLesson lesson;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return ListenableBuilder(
      listenable: SkinState.instance,
      builder: (_, _) {
        final saved = SkinState.instance.isSaved(lesson.id);
        return IconButton(
          tooltip: saved ? t.saved : t.save,
          isSelected: saved,
          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: gc.accent),
          onPressed: () => SkinState.instance.toggleSaved(lesson.id, revision: lesson.revision),
        );
      },
    );
  }
}

class _SafetyCard extends StatelessWidget {
  const _SafetyCard({required this.lesson});

  final SkinLesson lesson;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    Color bgColor;
    Color borderColor;
    Color iconColor;
    IconData icon;
    String text;

    if (lesson.safety == SafetyLevel.blocked) {
      bgColor = gc.danger.withValues(alpha: 0.15);
      borderColor = gc.danger;
      iconColor = gc.danger;
      icon = PhosphorIconsRegular.prohibit;
      text = t.skinSafetyBlocked;
    } else if (lesson.safety == SafetyLevel.warning) {
      bgColor = gc.warn.withValues(alpha: 0.15);
      borderColor = gc.warn;
      iconColor = gc.warn;
      icon = PhosphorIconsRegular.warning;
      text = lesson.safetyNote ?? '';
    } else {
      bgColor = gc.info.withValues(alpha: 0.15);
      borderColor = gc.info;
      iconColor = gc.info;
      icon = PhosphorIconsRegular.info;
      text = lesson.safetyNote ?? '';
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: AppTheme.f(14, weight: FontWeight.w600, color: iconColor, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.lesson, required this.stepIndex});

  final SkinLesson lesson;
  final int stepIndex;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final step = lesson.steps[stepIndex];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gc.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Step number
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: gc.accent, shape: BoxShape.circle),
                child: Center(
                  child: Text(
                    '${stepIndex + 1}',
                    style: AppTheme.f(13, weight: FontWeight.w700, color: gc.onEmber),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  step.label,
                  style: AppTheme.f(17, weight: FontWeight.w700, color: gc.text, height: 1.3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Description
          Text(
            step.description,
            style: AppTheme.f(15, weight: FontWeight.w500, color: gc.text, height: 1.45),
          ),

          // Amounts / ingredients
          if (step.amounts.isNotEmpty || step.safetyNote != null) ...[
            const SizedBox(height: 12),
            _AmountsSection(amounts: step.amounts, safetyNote: step.safetyNote),
          ],
        ],
      ),
    );
  }
}

class _AmountsSection extends StatelessWidget {
  const _AmountsSection({required this.amounts, this.safetyNote});

  final String amounts;
  final String? safetyNote;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;

    // Parse amounts - show as list
    final lines = amounts.isEmpty ? const <String>[] : amounts.split(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (lines.isNotEmpty)
          Text(
            t.skinIngredientsAndAmounts,
            style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.textSecondary),
          ),
        if (lines.isNotEmpty) const SizedBox(height: 6),
        for (var i = 0; i < lines.length; i++) ...[
          Padding(
            padding: EdgeInsetsDirectional.only(bottom: i < lines.length - 1 ? 6 : 0),
            child: Row(
              children: [
                Icon(PhosphorIconsRegular.drop, size: 14, color: gc.textTertiary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    lines[i],
                    style: AppTheme.f(14, weight: FontWeight.w500, color: gc.text, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (safetyNote != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: gc.warn.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: gc.warn.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(PhosphorIconsRegular.warning, size: 16, color: gc.warn),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    safetyNote ?? '',
                    style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.warn, height: 1.3),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _IngredientRow extends StatelessWidget {
  const _IngredientRow({required this.item, required this.route});

  final LessonItem item;
  final ContentRoute route;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final foodId = item.foodLibraryId;
    final food = foodId != null && (route == ContentRoute.food || route == ContentRoute.drink)
        ? FoodLibrary.byId(foodId)
        : null;
    final macros = food?.completeMacros == true ? food?.per100 : null;
    final node = foodId == null ? null : SkinCatalog.instance.ingredientByFoodLibraryId(foodId, route: route);

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Divider(height: 1, thickness: 1, color: gc.border.withValues(alpha: 0.5)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                food?.nameFor(appLanguage) ?? item.name,
                style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text),
              ),
            ),
            if (node != null) ...[Icon(PhosphorIconsRegular.caretRight, size: 14, color: gc.textTertiary)],
          ],
        ),
        const SizedBox(height: 4),
        if (item.quantity.isNotEmpty) Text(item.quantity),
        if (item.labelDirections case final String directions) Text(directions),
        if (macros != null) ...[
          Text(
            t.nutritionPer100g,
            style: AppTheme.f(11.5, weight: FontWeight.w500, color: gc.textTertiary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              _NutritionChip(label: '${macros.kcal.toStringAsFixed(0)} kcal', color: gc.accent),
              _NutritionChip(label: 'P ${macros.protein.toStringAsFixed(0)}', color: gc.sage),
              _NutritionChip(label: 'C ${macros.carbs.toStringAsFixed(0)}', color: gc.brass),
              _NutritionChip(label: 'F ${macros.fat.toStringAsFixed(0)}', color: gc.sageSoft),
            ],
          ),
        ],
      ],
    );
    if (node == null) return body;
    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinIngredientScreen(ingredientId: node.id))),
      child: body,
    );
  }
}

class _NutritionChip extends StatelessWidget {
  const _NutritionChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        label,
        style: AppTheme.f(12, weight: FontWeight.w700, color: color),
      ),
    );
  }
}

class _LessonNav extends StatelessWidget {
  const _LessonNav({
    required this.lesson,
    required this.currentStep,
    required this.onPrev,
    required this.onNext,
    required this.canLog,
    required this.logging,
    required this.onLog,
    required this.showSteps,
  });

  final SkinLesson lesson;
  final int currentStep;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final bool canLog;
  final bool logging;
  final VoidCallback onLog;
  final bool showSteps;

  bool get _recipeLike =>
      lesson.format == LessonFormat.recipe ||
      lesson.format == LessonFormat.portion ||
      lesson.format == LessonFormat.infusion;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final isFirst = currentStep == 0;
    final isLast = currentStep >= lesson.steps.length - 1;

    return Column(
      children: [
        // Verified log action; otherwise an honest reason, never a fake zero.
        if (canLog)
          PrimaryButton(label: logging ? t.skinLogging : t.logServing, onTap: logging ? null : onLog)
        else if (_recipeLike && !fit.nutritionBeta)
          TextButton(
            onPressed: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              fit.goSettings();
            },
            child: Text(t.skinOpenNutritionSettings),
          )
        else if (_recipeLike && (lesson.route == ContentRoute.food || lesson.route == ContentRoute.drink))
          _LogUnavailableNote(text: t.skinLogUnavailableReason),

        if (canLog) const SizedBox(height: 12),

        // Navigation buttons
        if (showSteps)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!isFirst) TextButton(onPressed: onPrev, child: Text(t.back)),
              const SizedBox(width: 24),
              if (!isLast) TextButton(onPressed: onNext, child: Text(t.next)),
            ],
          ),
        const SizedBox(height: 12),
        if (showSteps)
          Text(
            '${t.step} ${currentStep + 1} ${t.stepOf} ${lesson.steps.length}',
            style: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.textTertiary),
          ),
      ],
    );
  }
}

class _LogUnavailableNote extends StatelessWidget {
  const _LogUnavailableNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gc.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(PhosphorIconsRegular.info, size: 18, color: gc.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textSecondary, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoggedBar extends StatelessWidget {
  const _LoggedBar({required this.entry, required this.onUndo, required this.onView});

  final FoodEntry entry;
  final VoidCallback onUndo;
  final VoidCallback onView;

  String _dayLabel() {
    final now = DateTime.now();
    final sameDay = entry.at.year == now.year && entry.at.month == now.month && entry.at.day == now.day;
    return sameDay ? t.nutritionToday : t.shortDate(entry.at);
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 8),
      decoration: BoxDecoration(
        color: gc.sage.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gc.sage.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(PhosphorIconsRegular.checkCircle, size: 20, color: gc.sage),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.skinServingLogged,
                      style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text, height: 1.25),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${fit.mealLabel(entry.meal)} · ${_dayLabel()}',
                      style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.25),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton(onPressed: onUndo, child: Text(t.undo)),
              TextButton(onPressed: onView, child: Text(t.skinViewLog)),
            ],
          ),
        ],
      ),
    );
  }
}

class _LogChoice {
  const _LogChoice({required this.factor, required this.meal, required this.day});

  final double factor;
  final Meal meal;
  final DateTime day;
}

class _LogSheet extends StatefulWidget {
  const _LogSheet({
    required this.catalog,
    required this.lesson,
    required this.initialMeal,
    required this.initialDay,
  });

  final SkinCatalog catalog;
  final SkinLesson lesson;
  final Meal initialMeal;
  final DateTime initialDay;

  @override
  State<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<_LogSheet> {
  late Meal _meal = widget.initialMeal;
  late DateTime _day = DateTime(widget.initialDay.year, widget.initialDay.month, widget.initialDay.day);
  double _factor = 1;
  bool _confirmed = false;

  List<PortionLine>? get _lines =>
      widget.catalog.portionLines(widget.lesson, language: appLanguage, factor: _factor);

  void _step(double by) {
    final next = (_factor + by).clamp(0.5, 3.0).toDouble();
    if (next == _factor) return;
    setState(() => _factor = next);
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year, now.month, now.day + NutritionState.kNutritionDaysAhead),
    );
    if (picked != null && mounted) {
      setState(() => _day = DateTime(picked.year, picked.month, picked.day));
    }
  }

  void _confirm() {
    if (_confirmed) return;
    setState(() => _confirmed = true);
    Navigator.of(context).pop(_LogChoice(factor: _factor, meal: _meal, day: _day));
  }

  String _factorLabel() {
    final whole = _factor == _factor.roundToDouble();
    return '${whole ? _factor.toStringAsFixed(0) : _factor.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '')}×';
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final lines = _lines;
    final per = lines?.fold(Macros.zero, (Macros sum, line) => sum + line.total) ?? Macros.zero;
    final grams = (widget.catalog.basePortionGrams(widget.lesson) ?? 0) * _factor;
    final meals = fit.mealsShown;

    return AppSheet(
      footer: lines == null ? null : PrimaryButton(label: t.skinConfirmLog, onTap: _confirmed ? null : _confirm),
      children: [
        SheetTitle(
          t.skinLogServingTitle,
          subtitle: '${widget.lesson.name} · ${t.skinRevision(widget.lesson.revision)}',
        ),
        const SizedBox(height: 18),
        if (lines == null)
          _LogUnavailableNote(text: t.skinLogUnavailableReason)
        else ...[
          // Verified portion control
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _ScaleButton(
                icon: PhosphorIconsRegular.minus,
                label: t.decrease,
                onTap: widget.lesson.canScale && _factor > 0.5 ? () => _step(-0.5) : null,
              ),
              SizedBox(
                width: 96,
                child: Text(
                  _factorLabel(),
                  textAlign: TextAlign.center,
                  style: AppTheme.d(26, weight: FontWeight.w700, color: gc.text),
                ),
              ),
              _ScaleButton(
                icon: PhosphorIconsRegular.plus,
                label: t.increase,
                onTap: widget.lesson.canScale && _factor < 3 ? () => _step(0.5) : null,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t.skinPortion,
            textAlign: TextAlign.center,
            style: AppTheme.f(12.5, weight: FontWeight.w600, color: gc.textSecondary),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: gc.bgRaised2,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gc.border.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t.skinNutritionPreview,
                  style: AppTheme.f(12, weight: FontWeight.w700, color: gc.textSecondary),
                ),
                const SizedBox(height: 8),
                for (final line in lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${line.name} · ${fit.amountLabel(line.grams, false)}',
                            style: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.text, height: 1.3),
                          ),
                        ),
                        Text(
                          '${line.total.kcal.round()} kcal',
                          style: AppTheme.f(13, weight: FontWeight.w700, color: gc.textSecondary),
                        ),
                      ],
                    ),
                  ),
                Divider(height: 16, thickness: 1, color: gc.border.withValues(alpha: 0.6)),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        fit.amountLabel(grams, false),
                        style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text),
                      ),
                    ),
                    Text(
                      '${per.kcal.round()} kcal',
                      style: AppTheme.f(16, weight: FontWeight.w800, color: gc.accent),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _NutritionChip(label: 'P ${per.protein.toStringAsFixed(1)}', color: gc.sage),
                    _NutritionChip(label: 'C ${per.carbs.toStringAsFixed(1)}', color: gc.brass),
                    _NutritionChip(label: 'F ${per.fat.toStringAsFixed(1)}', color: gc.textSecondary),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            t.skinMeal,
            style: AppTheme.f(12.5, weight: FontWeight.w700, color: gc.textSecondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final meal in meals)
                Pressable(
                  onTap: () => setState(() => _meal = meal),
                  scale: 0.95,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: meal == _meal ? gc.accentSoft : gc.bgRaised2,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: meal == _meal ? gc.accent : gc.border),
                    ),
                    child: Text(
                      fit.mealLabel(meal),
                      style: AppTheme.f(
                        13,
                        weight: FontWeight.w700,
                        color: meal == _meal ? gc.accent : gc.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Pressable(
            onTap: _pickDay,
            scale: 0.98,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: gc.bgRaised2,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: gc.border),
              ),
              child: Row(
                children: [
                  Icon(PhosphorIconsRegular.calendarBlank, size: 18, color: gc.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${t.skinLogDate} · ${t.shortDate(_day)}',
                      style: AppTheme.f(13.5, weight: FontWeight.w600, color: gc.text),
                    ),
                  ),
                  Icon(PhosphorIconsRegular.caretRight, size: 14, color: gc.textTertiary),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(PhosphorIconsRegular.info, size: 14, color: gc.textTertiary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t.skinPortionBasis,
                  style: AppTheme.f(11.5, weight: FontWeight.w500, color: gc.textTertiary, height: 1.35),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ScaleButton extends StatelessWidget {
  const _ScaleButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return IconButton(
      tooltip: label,
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: gc.text,
        disabledForegroundColor: gc.textTertiary,
        backgroundColor: gc.bgRaised2,
        side: BorderSide(color: gc.border),
      ),
    );
  }
}

class _LessonNotFound extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Scaffold(
      backgroundColor: gc.pageBg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(PhosphorIconsRegular.info, size: 64, color: gc.textTertiary),
              const SizedBox(height: 20),
              Text(
                t.lessonNotFound,
                textAlign: TextAlign.center,
                style: AppTheme.f(20, weight: FontWeight.w700, color: gc.text, height: 1.3),
              ),
              const SizedBox(height: 10),
              TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(t.goBack)),
            ],
          ),
        ),
      ),
    );
  }
}

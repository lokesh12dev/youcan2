// Skin & Nutrition — My Routine Screen
// AM/PM completion checklist with Done, Skip, Undo, and optional setup

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/svg_icon.dart';
import '../../../widgets/ui_kit.dart';
import '../../../widgets/glass.dart';
import '../../../widgets/dialogs.dart';
import '../../../services/skin_reminder.dart';
import '../../../services/skin_catalog.dart';
import 'skin_lesson.dart';
import 'skin_setup.dart';

class SkinRoutineScreen extends StatefulWidget {
  const SkinRoutineScreen({super.key, this.embedded = false, this.active = true});

  /// True when shown as a tab inside [SkinHub]. The hub already provides the
  /// header/back affordance, so the screen hides its own back button.
  final bool embedded;
  final bool active;

  @override
  State<SkinRoutineScreen> createState() => _SkinRoutineScreenState();
}

class _SkinRoutineScreenState extends State<SkinRoutineScreen> with WidgetsBindingObserver {
  final SkinState _skinState = SkinState.instance;
  late String _currentPeriod;
  Timer? _midnight;

  UserRoutine? get _routine => _skinState.routine;

  @override
  void initState() {
    super.initState();
    _currentPeriod = _determinePeriod();
    _skinState.addListener(_onSkinChanged);
    WidgetsBinding.instance.addObserver(this);
    _armMidnight();
  }

  @override
  void dispose() {
    _skinState.removeListener(_onSkinChanged);
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    super.dispose();
  }

  void _armMidnight() {
    _midnight?.cancel();
    if (!widget.active) return;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(tomorrow.difference(now), () {
      _onSkinChanged();
      _armMidnight();
    });
  }

  @override
  void didUpdateWidget(covariant SkinRoutineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) _armMidnight();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _onSkinChanged();
      _armMidnight();
    }
  }

  void _onSkinChanged() {
    if (mounted) setState(() {});
  }

  String _determinePeriod() {
    final hour = DateTime.now().hour;
    return hour < 12 ? 'AM' : 'PM';
  }

  void _openGuide(RoutineStep step) {
    if (SkinCatalog.instance.allowsStep(step)) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SkinLessonScreen(lessonId: step.lessonId!, startChapter: step.lessonStepIndex),
        ),
      );
    }
  }

  Future<void> _handleFeedback(FeedbackKind kind, RoutineStep step) async {
    final routine = _routine;
    if (routine == null) return;

    if (kind == FeedbackKind.irritation) {
      final confirm = await askConfirm(
        context,
        title: t.irritation,
        body: t.skinPauseConfirm,
        confirmLabel: t.skinPause,
      );
      if (!confirm) return;
      await _skinState.pauseStep(step.id);
      await _skinState.recordFeedback(FeedbackRecord(stepId: step.id, kind: kind, at: DateTime.now()));
      await SkinReminder.instance.sync();
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${t.step} "${step.name}" ${t.paused}'), backgroundColor: context.gc.warn),
      );
    } else if (kind == FeedbackKind.tooLong) {
      await _skinState.recordFeedback(FeedbackRecord(stepId: step.id, kind: kind, at: DateTime.now()));
      if (!mounted) return;
      final catalog = SkinCatalog.instance;
      final minutes = routine.stepsFor(step.period).fold<int>(0, (total, candidate) {
        if (!catalog.allowsStep(candidate)) return total;
        return total +
            catalog.lessonById(candidate.lessonId!)!.steps[candidate.lessonStepIndex!].routineRule!.minutes;
      });
      final draft = _skinState.setup.copyWith(
        amTimeMinutes: step.period == 'AM' ? (minutes - 1).clamp(0, 30) : null,
        pmTimeMinutes: step.period == 'PM' ? (minutes - 1).clamp(0, 30) : null,
      );
      final shorter = catalog.routineSteps(draft);
      if (!step.isPersonal && shorter.isNotEmpty && shorter.length < routine.steps.length) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => SkinRoutinePreviewScreen(draft: draft)));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.skinFeedbackRecorded)));
      }
    } else if (kind == FeedbackKind.skipToday) {
      await _skinState.markSkipped(DateTime.now(), _currentPeriod, step.id);
      if (mounted) setState(() {});
    } else {
      await _skinState.recordFeedback(FeedbackRecord(stepId: step.id, kind: kind, at: DateTime.now()));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.skinFeedbackRecorded)));
      }
    }
  }

  Future<void> _resumeStep(RoutineStep step) async {
    await _skinState.resumeStep(step.id);
    await SkinReminder.instance.sync();
    if (mounted) setState(() {});
  }

  Future<void> _skipStep(RoutineStep step) async {
    await _skinState.markSkipped(DateTime.now(), _currentPeriod, step.id);
    if (mounted) setState(() {});
  }

  Future<void> _undoStep(RoutineStep step) async {
    await _skinState.undoStep(DateTime.now(), _currentPeriod, step.id);
    if (mounted) setState(() {});
  }

  void _showFeedbackSheet(RoutineStep step) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.gc.bgRaised,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SheetHandle(),
            SheetTitle(t.skinFeedbackTitle),
            const SizedBox(height: 16),
            _FeedbackOption(
              icon: PhosphorIconsRegular.checkCircle,
              label: t.skinComfortable,
              onTap: () {
                Navigator.pop(context);
                _handleFeedback(FeedbackKind.comfortable, step);
              },
            ),
            const SizedBox(height: 12),
            _FeedbackOption(
              icon: PhosphorIconsRegular.clock,
              label: t.tooLong,
              onTap: () {
                Navigator.pop(context);
                _handleFeedback(FeedbackKind.tooLong, step);
              },
            ),
            const SizedBox(height: 12),
            _FeedbackOption(
              icon: PhosphorIconsRegular.x,
              label: t.skipToday,
              onTap: () {
                Navigator.pop(context);
                _handleFeedback(FeedbackKind.skipToday, step);
              },
            ),
            const SizedBox(height: 12),
            _FeedbackOption(
              icon: PhosphorIconsRegular.warning,
              label: t.irritation,
              onTap: () {
                Navigator.pop(context);
                _handleFeedback(FeedbackKind.irritation, step);
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _showReminders() async {
    if (_routine == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t.skinReminderNoRoutine), duration: const Duration(seconds: 2)));
      return;
    }
    final outcome = await showAppSheet<_ReminderOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ReminderSheet(),
    );
    if (!mounted || outcome == null) return;
    final message = switch (outcome) {
      _ReminderOutcome.saved => t.skinReminderSaved,
      _ReminderOutcome.off => t.skinReminderOff,
      _ReminderOutcome.denied => t.skinReminderPermission,
    };
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 3)));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final routine = _routine;

    if (routine == null) {
      return _NoRoutineState();
    }
    bool trackable(RoutineStep step) => step.isPersonal || SkinCatalog.instance.allowsStep(step);
    final steps = routine.stepsFor(_currentPeriod).where(trackable).toList();
    if (steps.isEmpty && !routine.steps.any(trackable)) return _NoRoutineState();
    final stats = _skinState.getPeriodStats(DateTime.now(), _currentPeriod, steps);

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            // Header
            SliverAppBar(
              pinned: true,
              backgroundColor: gc.pageBg,
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  tooltip: t.skinRoutineReminders,
                  onPressed: _showReminders,
                  icon: const Icon(PhosphorIconsRegular.bellSimple),
                ),
                PopupMenuButton<bool>(
                  tooltip: t.moreOptions,
                  itemBuilder: (_) => [
                    PopupMenuItem(value: false, child: Text(t.skinEditRoutine)),
                    PopupMenuItem(value: true, child: Text(t.delete)),
                  ],
                  onSelected: (remove) async {
                    if (!remove) {
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkinSetupScreen()));
                      return;
                    }
                    if (await askConfirm(
                      context,
                      title: t.myRoutine,
                      body: t.skinDeleteRoutineBody,
                      confirmLabel: t.delete,
                    )) {
                      await _skinState.clearRoutine();
                    }
                  },
                ),
              ],
              titleSpacing: widget.embedded ? 20 : 0,
              title: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    if (!widget.embedded) ...[
                      RoundBtn(icon: Ic.chevronLeft, onTap: () => Navigator.of(context).pop()),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Text(
                        MaterialLocalizations.of(context).formatMediumDate(DateTime.now()),
                        style: AppTheme.f(16, weight: FontWeight.w700, color: gc.text),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Period toggle
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: _PeriodToggle(
                  current: _currentPeriod,
                  onSwitch: (p) => setState(() => _currentPeriod = p),
                ),
              ),
            ),
            // Completion header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Wrap(
                  spacing: 12,
                  children: [
                    Text(
                      '${t.completion} ${stats.done}/${stats.total}',
                      style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
                    ),
                    if (stats.skipped > 0) ...[
                      Text(
                        '(${stats.skipped} ${t.skipped})',
                        style: AppTheme.f(13, weight: FontWeight.w500, color: gc.textTertiary),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (steps.isEmpty)
              SliverToBoxAdapter(
                child: Padding(padding: const EdgeInsets.all(20), child: Text(t.skinNoStepsThisPeriod)),
              ),
            // Steps list
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final step = steps[index];
                  final status = _skinState.getStatus(DateTime.now(), _currentPeriod, step.id);
                  return _StepTile(
                    step: step,
                    completed: status == StepStatus.done,
                    skipped: status == StepStatus.skipped,
                    paused: _skinState.isPaused(step.id),
                    onTap: step.isPersonal ? null : () => _openGuide(step),
                    onDone: () => _toggleDone(step),
                    onSkip: () => _skipStep(step),
                    onUndo: () => _undoStep(step),
                    onResume: () => _resumeStep(step),
                    onFeedback: () => _showFeedbackSheet(step),
                  );
                }, childCount: steps.length),
              ),
            ),
            SliverToBoxAdapter(child: const SizedBox(height: 80)),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleDone(RoutineStep step) async {
    final status = _skinState.getStatus(DateTime.now(), _currentPeriod, step.id);
    if (status == StepStatus.done) {
      await _skinState.undoStep(DateTime.now(), _currentPeriod, step.id);
    } else {
      await _skinState.markDone(DateTime.now(), _currentPeriod, step.id);
    }
    if (!mounted) return;
    setState(() {});
  }
}

class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({required this.current, required this.onSwitch});

  final String current;
  final ValueChanged<String> onSwitch;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _PeriodButton(label: t.am, selected: current == 'AM', onTap: () => onSwitch('AM')),
        const SizedBox(width: 12),
        _PeriodButton(label: t.pm, selected: current == 'PM', onTap: () => onSwitch('PM')),
      ],
    );
  }
}

class _PeriodButton extends StatelessWidget {
  const _PeriodButton({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Semantics(
      selected: selected,
      child: Pressable(
        onTap: onTap,
        scale: 0.95,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? gc.accentSoft : gc.bgRaised,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? gc.accent : gc.border),
          ),
          child: Text(
            label,
            style: AppTheme.f(
              13.5,
              weight: FontWeight.w700,
              color: selected ? gc.accent : gc.text,
              height: 1.2,
            ),
          ),
        ),
      ),
    );
  }
}

class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.step,
    required this.completed,
    required this.skipped,
    required this.paused,
    required this.onTap,
    required this.onDone,
    required this.onSkip,
    required this.onUndo,
    required this.onResume,
    required this.onFeedback,
  });

  final RoutineStep step;
  final bool completed;
  final bool skipped;
  final bool paused;
  final VoidCallback? onTap;
  final VoidCallback onDone;
  final VoidCallback onSkip;
  final VoidCallback onUndo;
  final VoidCallback onResume;
  final VoidCallback onFeedback;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;

    String statusText;
    Color statusColor;
    if (paused) {
      statusText = t.paused;
      statusColor = gc.textTertiary;
    } else if (completed) {
      statusText = t.completedToday;
      statusColor = gc.sage;
    } else if (skipped) {
      statusText = t.skippedToday;
      statusColor = gc.textTertiary;
    } else {
      statusText = step.description;
      statusColor = gc.text;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: paused ? null : onTap,
            title: Text(step.name, style: AppTheme.f(18, color: gc.text)),
            subtitle: Text(statusText, style: AppTheme.s(15, color: statusColor)),
          ),
          TextButtonTheme(
            data: TextButtonThemeData(style: TextButton.styleFrom(minimumSize: const Size(48, 48))),
            child: Wrap(
              spacing: 8,
              children: [
                if (paused)
                  TextButton(onPressed: onResume, child: Text(t.resume))
                else if (completed || skipped)
                  TextButton(onPressed: onUndo, child: Text(t.undo))
                else ...[
                  TextButton(onPressed: onDone, child: Text(t.done)),
                  TextButton(onPressed: onSkip, child: Text(t.skipToday)),
                  IconButton(
                    onPressed: onFeedback,
                    tooltip: t.skinFeedbackTitle,
                    icon: const Icon(Icons.more_horiz),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoRoutineState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(PhosphorIconsRegular.listChecks, size: 64, color: gc.textTertiary),
              const SizedBox(height: 20),
              Text(
                t.noRoutineYet,
                textAlign: TextAlign.center,
                style: AppTheme.f(20, weight: FontWeight.w700, color: gc.text, height: 1.3),
              ),
              const SizedBox(height: 10),
              Text(
                t.buildYourFirstRoutine,
                textAlign: TextAlign.center,
                style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: t.buildMyRoutine,
                onTap: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SkinSetupScreen())),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedbackOption extends StatelessWidget {
  const _FeedbackOption({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 24, color: gc.text),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: AppTheme.f(16, weight: FontWeight.w600, color: gc.text),
              ),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 20, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

enum _ReminderOutcome { saved, off, denied }

class _ReminderSheet extends StatefulWidget {
  const _ReminderSheet();

  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  late bool _enabled = SkinState.instance.reminderEnabled;
  late TimeOfDay _am = _time(SkinState.instance.reminderAmMinute);
  late TimeOfDay _pm = _time(SkinState.instance.reminderPmMinute);
  bool _busy = false;

  static TimeOfDay _time(int minute) => TimeOfDay(hour: minute ~/ 60, minute: minute % 60);

  Future<void> _pick({required bool morning}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: morning ? _am : _pm,
      helpText: morning ? t.skinReminderMorning : t.skinReminderEvening,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (morning) {
        _am = picked;
      } else {
        _pm = picked;
      }
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    final state = SkinState.instance;
    await state.updateReminder(
      enabled: _enabled,
      amMinute: _am.hour * 60 + _am.minute,
      pmMinute: _pm.hour * 60 + _pm.minute,
    );
    final granted = await SkinReminder.instance.sync(askPermission: _enabled);
    if (_enabled && !granted) {
      await state.updateReminder(
        enabled: false,
        amMinute: state.reminderAmMinute,
        pmMinute: state.reminderPmMinute,
      );
    }
    if (!mounted) return;
    Navigator.of(
      context,
    ).pop(!_enabled ? _ReminderOutcome.off : (granted ? _ReminderOutcome.saved : _ReminderOutcome.denied));
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return AppSheet(
      children: [
        SheetTitle(t.skinRoutineReminders),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
          decoration: BoxDecoration(
            color: gc.bgRaised2,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gc.border),
          ),
          child: Row(
            children: [
              Icon(PhosphorIconsRegular.bellSimple, size: 20, color: gc.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t.skinReminderAt,
                  style: AppTheme.f(14.5, weight: FontWeight.w600, color: gc.text),
                ),
              ),
              Switch(
                value: _enabled,
                onChanged: (v) => setState(() => _enabled = v),
                activeThumbColor: gc.onEmber,
                activeTrackColor: gc.accent,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _ReminderTimeRow(
          label: t.skinReminderMorning,
          icon: PhosphorIconsRegular.sunHorizon,
          time: _am,
          enabled: _enabled,
          onTap: () => _pick(morning: true),
        ),
        const SizedBox(height: 10),
        _ReminderTimeRow(
          label: t.skinReminderEvening,
          icon: PhosphorIconsRegular.moonStars,
          time: _pm,
          enabled: _enabled,
          onTap: () => _pick(morning: false),
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(PhosphorIconsRegular.info, size: 15, color: gc.textTertiary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                t.skinReminderSheetNote,
                style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary, height: 1.4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        PrimaryButton(label: _busy ? t.skinLogging : t.done, onTap: _busy ? null : _save),
      ],
    );
  }
}

class _ReminderTimeRow extends StatelessWidget {
  const _ReminderTimeRow({
    required this.label,
    required this.icon,
    required this.time,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final TimeOfDay time;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: enabled ? onTap : null,
      scale: 0.98,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: gc.bgRaised2,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: gc.border),
          ),
          child: Row(
            children: [
              Icon(icon, size: 19, color: gc.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: AppTheme.f(14, weight: FontWeight.w600, color: gc.text),
                ),
              ),
              Text(
                time.format(context),
                style: AppTheme.f(14, weight: FontWeight.w700, color: gc.accent),
              ),
              const SizedBox(width: 4),
              Icon(PhosphorIconsRegular.caretRight, size: 15, color: gc.textTertiary),
            ],
          ),
        ),
      ),
    );
  }
}

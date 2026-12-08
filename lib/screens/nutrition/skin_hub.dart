// Skin & Nutrition Hub — Entry point from Nutrition diary
// Opens via Navigator push to preserve diary scroll/state

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../services/skin_catalog.dart';
import '../../../services/file_share.dart';
import '../../../widgets/dialogs.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import 'skin_heading.dart';
import 'skin_explore.dart';
import 'skin_routine.dart';
import 'skin_saved.dart';

class SkinHub extends StatefulWidget {
  const SkinHub({super.key});

  static const routeName = '/skin-nutrition';

  @override
  State<SkinHub> createState() => _SkinHubState();
}

class _SkinHubState extends State<SkinHub> with AutomaticKeepAliveClientMixin {
  final SkinCatalog _catalog = SkinCatalog.instance;
  final SkinState _skinState = SkinState.instance;
  int _tabIndex = 0; // 0=Explore, 1=My Routine, 2=Saved
  bool _failed = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _ensureLoaded();
  }

  Future<void> _ensureLoaded() async {
    try {
      await Future.wait([_catalog.load(), _skinState.load()]);
      _failed = false;
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final gc = context.gc;

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: !_skinState.isLoaded || !_catalog.isLoaded
            ? Center(
                child: _failed
                    ? TextButton(onPressed: _ensureLoaded, child: Text(t.skinRetry))
                    : const CircularProgressIndicator(),
              )
            : Column(
                children: [
                  // Header with tabs
                  _Header(currentIndex: _tabIndex, onTap: (i) => setState(() => _tabIndex = i)),
                  // Tab content
                  Expanded(
                    child: IndexedStack(
                      index: _tabIndex,
                      children: [
                        SkinExploreScreen(onOpenRoutine: () => setState(() => _tabIndex = 1)),
                        SkinRoutineScreen(embedded: true, active: _tabIndex == 1),
                        SkinSavedScreen(onExplore: () => setState(() => _tabIndex = 0)),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final tabs = [
      (t.skinExplore, PhosphorIconsRegular.compass),
      (t.skinMyRoutine, PhosphorIconsRegular.listChecks),
      (t.skinSaved, PhosphorIconsRegular.bookmarkSimple),
    ];

    return Container(
      color: gc.pageBg,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title row with back button
          Row(
            children: [
              const SkinBackButton(),
              const Spacer(),
              PopupMenuButton<bool>(
                tooltip: t.moreOptions,
                itemBuilder: (_) => [
                  PopupMenuItem(value: false, child: Text(t.skinExportPrivate)),
                  PopupMenuItem(value: true, child: Text(t.skinClearPrivate)),
                ],
                onSelected: (clear) async {
                  final confirmed = await askConfirm(
                    context,
                    title: clear ? t.skinClearPrivate : t.skinExportPrivate,
                    body: clear ? t.skinClearPrivateBody : t.skinExportBody,
                    confirmLabel: clear ? t.delete : t.skinExportPrivate,
                  );
                  if (!confirmed) return;
                  final state = SkinState.instance;
                  await state.load();
                  if (clear) {
                    await state.wipeAll();
                  } else {
                    await shareFile(
                      'skin-nutrition.json',
                      utf8Bytes(jsonEncode(state.exportData())),
                      mime: 'application/json',
                    );
                  }
                },
              ),
            ],
          ),
          SkinHeading(t.skinNutrition, size: 36),
          if (currentIndex == 0) Text(t.skinDailyCareTagline, style: AppTheme.f(15, color: gc.textSecondary)),
          if (kIsWeb && currentIndex != 0)
            Text(t.skinSessionOnly, style: AppTheme.s(14, color: gc.textSecondary)),
          // Tab bar
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  _TabButton(
                    label: tabs[i].$1,
                    icon: tabs[i].$2,
                    selected: currentIndex == i,
                    onTap: () => onTap(i),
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

class _TabButton extends StatelessWidget {
  const _TabButton({required this.label, required this.icon, required this.selected, required this.onTap});

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Semantics(
      selected: selected,
      child: TextButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(label),
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: selected ? gc.accent : gc.textSecondary,
          backgroundColor: selected ? gc.accentSoft : null,
        ),
      ),
    );
  }
}

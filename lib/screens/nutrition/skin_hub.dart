// Skin & Nutrition hub — V20 video-first entry point.
//
// The hub no longer owns Explore / My Routine / Saved tabs. It loads the
// private routine state and hands the whole member surface to the editorial
// video home.

import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../services/skin_catalog.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import 'skin_video_home.dart';

class SkinHub extends StatefulWidget {
  const SkinHub({super.key});

  static const routeName = '/skin-nutrition';

  @override
  State<SkinHub> createState() => _SkinHubState();
}

class _SkinHubState extends State<SkinHub> with AutomaticKeepAliveClientMixin {
  final SkinCatalog _catalog = SkinCatalog.instance;
  final SkinState _skinState = SkinState.instance;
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
            : const SkinVideoHomeScreen(),
      ),
    );
  }
}

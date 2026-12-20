// Skin & Nutrition hub — the 420-demonstration care library home.
//
// The hub loads the private routine state and the bundled care catalogue, then
// hands the whole member surface to the editorial care home (Skin + Hair
// domains, 25 categories, search, saved and continue watching).

import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../models/care_video.dart';
import '../../../services/skin_catalog.dart';
import '../../../state/skin_state.dart';
import '../../../theme/app_colors.dart';
import 'care_home.dart';

class SkinHub extends StatefulWidget {
  const SkinHub({super.key});

  static const routeName = '/skin-nutrition';

  @override
  State<SkinHub> createState() => _SkinHubState();
}

class _SkinHubState extends State<SkinHub> with AutomaticKeepAliveClientMixin {
  final SkinCatalog _catalog = SkinCatalog.instance;
  final SkinState _skinState = SkinState.instance;
  CareCatalogue? _care;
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
      final results = await Future.wait([_catalog.load(), _skinState.load(), CareCatalogue.load()]);
      _care = results[2] as CareCatalogue;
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
    final care = _care;

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: care == null || !_skinState.isLoaded || !_catalog.isLoaded
            ? Center(
                child: _failed
                    ? TextButton(onPressed: _ensureLoaded, child: Text(t.skinRetry))
                    : const CircularProgressIndicator(),
              )
            : CareHomeScreen(catalogue: care),
      ),
    );
  }
}

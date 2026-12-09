import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/l10n/l10n.dart';
import 'package:youcan/models/skin_video_candidate.dart';
import 'package:youcan/screens/nutrition/skin_video_library.dart';
import 'package:youcan/theme/app_theme.dart';

SkinVideoCandidate _candidate() => const SkinVideoCandidate(
  id: 'V001',
  title: 'Warm water facial steam',
  category: 'Daily routines',
  durationMs: 60000,
  description: 'A demonstrated preparation.',
  observedSummary: 'Steam over a bowl.',
  reviewedDetail: 'Steam is hot; keep a safe distance.',
  materialsObserved: 'Bowl, towel, hot water.',
  quantityNote: 'No measured quantity.',
  creatorClaimToReview: 'The creator claims instant glow.',
  editorialAction: 'Do not repeat the cosmetic claim.',
  disposition: 'Editorial review required',
  rightsStatus: 'unverified',
  textApproved: false,
  mediaApproved: false,
  publicationEligible: false,
  chapterCandidates: [],
);

Future<void> _pump(WidgetTester tester, {required bool reviewMode}) async {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      home: SkinVideoCandidateDetailScreen(
        candidate: _candidate(),
        playbackEnabled: false,
        mediaUrl: '',
        isSaved: false,
        reviewMode: reviewMode,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setAppLanguage('en'));

  testWidgets('the member lesson does not expose publication-internal warnings', (tester) async {
    await _pump(tester, reviewMode: false);

    expect(find.textContaining('Redistribution rights'), findsNothing);
    expect(find.textContaining('Creator claim'), findsNothing);
    expect(find.textContaining('Editorial and safety review'), findsNothing);
    expect(find.textContaining('video demonstration'), findsOneWidget);
  });

  testWidgets('the editorial review surface keeps provenance visible', (tester) async {
    await _pump(tester, reviewMode: true);

    expect(find.textContaining('Redistribution rights'), findsOneWidget);
    expect(find.textContaining('Creator claim'), findsOneWidget);
    expect(find.textContaining('Editorial and safety review'), findsOneWidget);
  });
}

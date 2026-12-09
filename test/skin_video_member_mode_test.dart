import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/l10n/l10n.dart';
import 'package:youcan/models/skin_video_candidate.dart';
import 'package:youcan/screens/nutrition/skin_video_library.dart';
import 'package:youcan/theme/app_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => setAppLanguage('en'));

  testWidgets('the member lesson does not expose publication-internal warnings', (tester) async {
    tester.view.physicalSize = const Size(800, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const SkinVideoLessonScreen(
          candidate: _candidateStub,
          playbackEnabled: false,
          mediaUrl: '',
          isSaved: false,
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('Redistribution rights'), findsNothing);
    expect(find.textContaining('CREATOR CLAIM'), findsNothing);
    expect(find.textContaining('EDITORIAL'), findsNothing);
    expect(find.textContaining('This video is not published yet.'), findsOneWidget);
  });

  testWidgets('the source review surface keeps provenance visible', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: SkinSourceReviewScreen(candidates: const [_candidateStub])),
    );
    await tester.pump();

    expect(find.textContaining('rights unverified'), findsOneWidget);

    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();

    expect(find.textContaining('CREATOR CLAIM TO REVIEW'), findsOneWidget);
    expect(find.textContaining('EDITORIAL ACTION'), findsOneWidget);
    expect(find.textContaining('DISPOSITION'), findsOneWidget);
  });
}

const _candidateStub = SkinVideoCandidate(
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

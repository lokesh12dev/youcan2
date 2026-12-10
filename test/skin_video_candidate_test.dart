import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/models/skin_video_candidate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loads each source occurrence and keeps unverified chapter cues held', () async {
    final candidates = await SkinVideoCandidate.loadAll();

    expect(candidates, hasLength(94));
    expect(candidates.map((item) => item.id).toSet(), hasLength(94));
    expect(candidates.fold<int>(0, (total, item) => total + item.chapterCandidates.length), 579);
    expect(candidates.every((item) => item.rightsStatus.startsWith('owner-confirmed')), isTrue);
    expect(candidates.every((item) => item.publicationEligible && item.mediaApproved && item.textApproved), isTrue);
    expect(candidates.every((item) => (item.publicVideoUrl ?? '').startsWith('https://')), isTrue);
    expect(candidates.every((item) => (item.publicPosterUrl ?? '').startsWith('https://')), isTrue);
    expect(
      candidates.every(
        (item) => item.chapterCandidates.every((cue) {
          final status = cue.status.toLowerCase();
          return status.contains('verify') || status.contains('pending');
        }),
      ),
      isTrue,
    );
  });

  test('source duration formatter handles minute and second boundaries', () {
    final candidate = SkinVideoCandidate(
      id: 'V001',
      title: 'Example',
      category: 'Daily routines',
      durationMs: 60500,
      description: '',
      observedSummary: '',
      reviewedDetail: '',
      materialsObserved: '',
      quantityNote: '',
      creatorClaimToReview: '',
      editorialAction: '',
      disposition: '',
      rightsStatus: 'unverified',
      textApproved: false,
      mediaApproved: false,
      publicationEligible: false,
      chapterCandidates: const [],
    );

    expect(candidate.durationLabel, '1:00');
  });

  test('member playback requires every publication gate and an authorized URL', () async {
    final candidates = await SkinVideoCandidate.loadAll();
    expect(candidates.every((item) => item.hasPublishedVideo), isTrue);

    SkinVideoCandidate build({bool eligible = true, bool media = true, String? url = 'https://media.example/V001.mp4'}) =>
        SkinVideoCandidate(
          id: 'V001', title: 'Example', category: 'Daily routines', durationMs: 1000,
          description: '', observedSummary: '', reviewedDetail: '', materialsObserved: '',
          quantityNote: '', creatorClaimToReview: '', editorialAction: '', disposition: '',
          rightsStatus: 'cleared', textApproved: true, mediaApproved: media,
          publicationEligible: eligible, chapterCandidates: const [], publicVideoUrl: url,
        );

    expect(build().hasPublishedVideo, isTrue);
    expect(build(eligible: false).hasPublishedVideo, isFalse);
    expect(build(media: false).hasPublishedVideo, isFalse);
    expect(build(url: null).hasPublishedVideo, isFalse);
  });
}

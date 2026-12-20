import 'package:flutter/foundation.dart';

import '../models/skin_video_candidate.dart';

/// Loopback source server used only by private owner-review builds. Release
/// builds on Vercel do not define YOUCAN_SKIN_LOCAL_REVIEW; the false
/// compile-time branch tree-shakes its URL and the media-server probe.
const skinLocalMediaBase = 'http://127.0.0.1:8651';
const skinLocalReviewEnabled = bool.fromEnvironment('YOUCAN_SKIN_LOCAL_REVIEW');

/// Authorized hosted origin for published member lessons. Configured at build
/// time; individual clips are only playable when their record carries a
/// cleared [SkinVideoCandidate.publicVideoUrl].
const skinHostedMediaBase = String.fromEnvironment('YOUCAN_SKIN_VIDEO_BASE');
bool get skinHostedConfigured => skinHostedMediaBase.isNotEmpty;

bool get skinIsLoopbackWeb =>
    skinLocalReviewEnabled && kIsWeb && const {'127.0.0.1', 'localhost'}.contains(Uri.base.host);

const skinSavedKey = 'skin_video_candidates_saved_v1';
const skinResumeKey = 'skin_video_candidates_resume_v1';
const skinRecentKey = 'skin_video_candidates_recent_v1';

/// Playback is allowed when a record is published, or when the private
/// loopback review server is running for the owner's local demo.
bool skinPlaybackEnabled(SkinVideoCandidate item, {required bool localServer}) =>
    item.hasPublishedVideo || (skinIsLoopbackWeb && localServer);

String skinVideoMediaUrl(SkinVideoCandidate item, {required bool localServer}) {
  if (skinIsLoopbackWeb && localServer) return '$skinLocalMediaBase/clip/${item.id}';
  // A hosted origin alone does not make a source clip public: only a cleared
  // record can supply a member-facing URL.
  return item.hasPublishedVideo ? item.publicVideoUrl! : '';
}

String? skinPosterUrl(SkinVideoCandidate item, {required bool localServer}) {
  if (skinIsLoopbackWeb && localServer) return '$skinLocalMediaBase/poster/${item.id}';
  final hosted = item.publicPosterUrl ??
      (skinHostedConfigured ? '$skinHostedMediaBase/poster/${item.id}' : null);
  return hosted;
}

import 'dart:convert';

import 'package:flutter/services.dart';

/// Factual editorial record for one original Skin & Nutrition source video.
/// It is deliberately separate from [SkinLesson]: candidate media is not
/// member-published until both its text and redistribution rights are cleared.
class SkinVideoCandidate {
  const SkinVideoCandidate({
    required this.id,
    required this.title,
    required this.category,
    required this.durationMs,
    required this.description,
    required this.observedSummary,
    required this.reviewedDetail,
    required this.materialsObserved,
    required this.quantityNote,
    required this.creatorClaimToReview,
    required this.editorialAction,
    required this.disposition,
    required this.rightsStatus,
    required this.textApproved,
    required this.mediaApproved,
    required this.publicationEligible,
    required this.chapterCandidates,
    this.publicVideoUrl,
    this.publicPosterUrl,
  });

  final String id;
  final String title;
  final String category;
  final int durationMs;
  final String description;
  final String observedSummary;
  final String reviewedDetail;
  final String materialsObserved;
  final String quantityNote;
  final String creatorClaimToReview;
  final String editorialAction;
  final String disposition;
  final String rightsStatus;
  final bool textApproved;
  final bool mediaApproved;
  final bool publicationEligible;
  final List<SkinVideoChapterCandidate> chapterCandidates;

  /// Authorized hosted media URL. Only set after rights and safety clearance.
  final String? publicVideoUrl;

  /// Authorized hosted poster image for the published lesson.
  final String? publicPosterUrl;

  /// A member may watch this lesson only when every publication gate is open
  /// and an authorized media URL exists.
  bool get hasPublishedVideo => publicationEligible && mediaApproved && publicVideoUrl != null;

  String get durationLabel {
    final totalSeconds = durationMs ~/ 1000;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  factory SkinVideoCandidate.fromJson(Map<String, dynamic> json) => SkinVideoCandidate(
    id: json['id'] as String,
    title: json['title'] as String,
    category: json['category'] as String,
    durationMs: (json['durationMs'] as num?)?.toInt() ?? 0,
    description: json['description'] as String? ?? '',
    observedSummary: json['observedSummary'] as String? ?? '',
    reviewedDetail: json['reviewedDetail'] as String? ?? '',
    materialsObserved: json['materialsObserved'] as String? ?? '',
    quantityNote: json['quantityNote'] as String? ?? '',
    creatorClaimToReview: json['creatorClaimToReview'] as String? ?? '',
    editorialAction: json['editorialAction'] as String? ?? '',
    disposition: json['disposition'] as String? ?? 'Editorial review required',
    rightsStatus: json['rightsStatus'] as String? ?? 'unverified',
    textApproved: json['textApproved'] == true,
    mediaApproved: json['mediaApproved'] == true,
    publicationEligible: json['publicationEligible'] == true,
    publicVideoUrl: (json['publicVideoUrl'] as String?)?.trim().isEmpty == true
        ? null
        : json['publicVideoUrl'] as String?,
    publicPosterUrl: (json['publicPosterUrl'] as String?)?.trim().isEmpty == true
        ? null
        : json['publicPosterUrl'] as String?,
    chapterCandidates: [
      for (final value in (json['chapterCandidates'] as List<dynamic>? ?? const []))
        SkinVideoChapterCandidate.fromJson(value as Map<String, dynamic>),
    ],
  );

  static Future<List<SkinVideoCandidate>> loadAll() async {
    // Decode the bundle bytes directly instead of rootBundle.loadString: the
    // 200 KB record exceeds loadString's 50 KB threshold, which would offload
    // UTF-8 decoding to an isolate. Keeping it inline makes the load complete
    // deterministically in tests and during web startup.
    final data = await rootBundle.load('assets/skin/video_candidates.json');
    final raw = utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    final values = jsonDecode(raw) as List<dynamic>;
    return [for (final value in values) SkinVideoCandidate.fromJson(value as Map<String, dynamic>)];
  }
}

class SkinVideoChapterCandidate {
  const SkinVideoChapterCandidate({
    required this.startMs,
    required this.endMs,
    required this.cue,
    required this.status,
  });

  final int startMs;
  final int endMs;
  final String cue;
  final String status;

  factory SkinVideoChapterCandidate.fromJson(Map<String, dynamic> json) => SkinVideoChapterCandidate(
    startMs: (json['startMs'] as num).toInt(),
    endMs: (json['endMs'] as num).toInt(),
    cue: json['cue'] as String,
    status: json['status'] as String? ?? 'Candidate; not verified',
  );
}

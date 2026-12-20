import 'dart:convert';

import 'package:flutter/services.dart';

/// One video in the YouCan care library shipped with the 2.7.0 APK.
///
/// Each record pairs a bundled portrait thumbnail with its source MP4 and the
/// editorial category it belongs to. IDs are stable and namespaced by domain
/// (`skin-<pinId>` / `hair-<pinId>`).
class CareVideo {
  const CareVideo({
    required this.id,
    required this.pinId,
    required this.domain,
    required this.title,
    required this.categoryId,
    required this.category,
    required this.thumb,
    required this.mp4,
    required this.pinUrl,
  });

  final String id;
  final String pinId;
  final String domain;
  final String title;
  final String categoryId;
  final String category;
  final String thumb;
  final String mp4;
  final String pinUrl;

  factory CareVideo.fromJson(Map<String, dynamic> json) => CareVideo(
    id: json['id'] as String,
    pinId: json['pinId'] as String,
    domain: json['domain'] as String,
    title: json['title'] as String,
    categoryId: json['categoryId'] as String,
    category: json['category'] as String,
    thumb: json['thumb'] as String,
    mp4: json['mp4'] as String,
    pinUrl: json['pinUrl'] as String,
  );
}

class CareCategory {
  const CareCategory({required this.id, required this.name, required this.domain});

  final String id;
  final String name;
  final String domain;

  factory CareCategory.fromJson(Map<String, dynamic> json, String domain) => CareCategory(
    id: json['id'] as String,
    name: json['name'] as String,
    domain: domain,
  );
}

/// Immutable catalogue of the 420 care demonstrations: 210 skin and 210 hair,
/// partitioned into 13 skin categories and 12 hair categories.
class CareCatalogue {
  CareCatalogue({
    required this.version,
    required this.source,
    required this.total,
    required this.categories,
    required this.videos,
  }) : _byId = {for (final video in videos) video.id: video};

  final int version;
  final String source;
  final int total;
  final Map<String, List<CareCategory>> categories;
  final List<CareVideo> videos;
  final Map<String, CareVideo> _byId;

  static const assetPath = 'assets/skin/care_catalogue.json';

  static Future<CareCatalogue> load() async {
    // Decode bundle bytes directly: the 184 KB catalogue exceeds
    // loadString's isolate threshold and would leave widget tests waiting on
    // a background isolate. Inline UTF-8 decoding is deterministic on web and
    // in tests.
    final data = await rootBundle.load(assetPath);
    final raw = utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    return parse(raw);
  }

  static CareCatalogue parse(String raw) {
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final rawCategories = map['categories'] as Map<String, dynamic>;
    final categories = <String, List<CareCategory>>{};
    for (final entry in rawCategories.entries) {
      final domain = entry.key;
      categories[domain] = [
        for (final value in entry.value as List<dynamic>)
          CareCategory.fromJson(value as Map<String, dynamic>, domain),
      ];
    }
    final videos = [
      for (final value in map['videos'] as List<dynamic>) CareVideo.fromJson(value as Map<String, dynamic>),
    ];
    return CareCatalogue(
      version: (map['version'] as num?)?.toInt() ?? 1,
      source: map['source'] as String? ?? '',
      total: (map['total'] as num?)?.toInt() ?? videos.length,
      categories: categories,
      videos: videos,
    );
  }

  List<CareCategory> categoriesFor(String domain) => categories[domain] ?? const [];

  List<CareVideo> videosInDomain(String domain) => videos.where((video) => video.domain == domain).toList(growable: false);

  List<CareVideo> videosIn(String domain, String categoryId) => videos
      .where((video) => video.domain == domain && video.categoryId == categoryId)
      .toList(growable: false);

  CareVideo? byId(String id) => _byId[id];

  CareCategory? category(String domain, String categoryId) {
    for (final item in categoriesFor(domain)) {
      if (item.id == categoryId) return item;
    }
    return null;
  }

  bool hasCategory(String domain, String categoryId) => category(domain, categoryId) != null;
}

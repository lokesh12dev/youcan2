import 'package:flutter/material.dart';

import '../models/skin_nutrition.dart';
import '../screens/nutrition/skin_lesson.dart';
import '../services/skin_catalog.dart';
import 'connect_api.dart';
import 'connect_entry.dart';

bool _shareable(SkinLesson lesson) => lesson.hasApprovedText && !lesson.isBlockedFromCoaching;

Future<Json?> chooseSkinResource(BuildContext context) async {
  final catalog = SkinCatalog.instance;
  await catalog.load();
  if (!context.mounted) return null;
  final lessons = catalog.readableLessons.where(_shareable).toList();
  final lesson = await showDialog<SkinLesson>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Share a Skin & Nutrition guide'),
      children: [
        if (lessons.isEmpty) const SimpleDialogOption(child: Text('No approved guides are available.')),
        for (final lesson in lessons)
          SimpleDialogOption(onPressed: () => Navigator.pop(context, lesson), child: Text(lesson.name)),
      ],
    ),
  );
  return lesson == null
      ? null
      : {
          'kind': 'skin_resource',
          'payload': {'version': 1, 'lesson': lesson.id, 'revision': lesson.revision},
        };
}

Future<void> openSkinResource(BuildContext context, Json payload) async {
  final catalog = SkinCatalog.instance;
  await catalog.load();
  if (!context.mounted) return;
  final lesson = catalog.lessonById(payload['lesson'] as String);
  if (lesson == null || lesson.revision != payload['revision'] || !_shareable(lesson)) {
    connectNotice(context, 'This guide revision is unavailable in your approved catalog.');
    return;
  }
  await Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => SkinLessonScreen(lessonId: lesson.id)));
}

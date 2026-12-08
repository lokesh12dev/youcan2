import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_driver/driver_extension.dart';
import 'package:youcan/main.dart' as app;
import 'package:youcan/models/skin_nutrition.dart';
import 'package:youcan/screens/nutrition/skin_player.dart';
import 'package:youcan/state/fit_state.dart';

Future<void> main() async {
  var action = -1;
  final player = GlobalKey<SkinPlayerState>();
  enableFlutterDriverExtension(
    handler: (command) async {
      switch (command) {
        case 'home':
          fit.onboarded = true;
          fit.nutritionBeta = true;
          fit.setUnits('kg');
          fit.goHome();
        case 'diary':
          final entries = fit.foodLog.where((entry) => entry.name == 'Greek Yogurt Bowl with Berries & Nuts');
          return jsonEncode({for (final entry in entries) entry.id: entry.totalGrams});
        case 'video':
          runApp(
            MaterialApp(
              home: Scaffold(
                body: ListView(
                  children: [
                    SkinPlayer.testOnly(
                      key: player,
                      lesson: _fixture,
                      initialStep: 0,
                      existingBundledAsset: 'assets/exercise_videos/push-up-technique.mp4',
                      onAction: (step) => action = step,
                    ),
                  ],
                ),
              ),
            ),
          );
        case 'rapidSeek':
          player.currentState!
            ..selectAction(1)
            ..selectAction(0)
            ..selectAction(1);
        case 'action':
          return '$action';
      }
      return 'ok';
    },
  );
  await app.main();
}

const _hash = '1653442997cbbaa9215a2c2a7dc02d877378de2efd30185d5dc4c6a1f47940a2';
const _fixture = SkinLesson(
  id: 'test-only-player',
  category: SkinCategory.routines,
  name: 'Player test fixture',
  format: LessonFormat.video,
  route: ContentRoute.routine,
  assetHash: _hash,
  capabilities: {ContentCapability.read, ContentCapability.play, ContentCapability.seek},
  steps: [
    LessonStep(index: 0, label: 'First action', description: 'First test marker', amounts: ''),
    LessonStep(index: 1, label: 'Second action', description: 'Second test marker', amounts: ''),
  ],
  chapters: [
    ChapterInfo(index: 0, label: 'First chapter', startMs: 0, endMs: 10000, assetHash: _hash),
    ChapterInfo(index: 1, label: 'Second chapter', startMs: 10000, endMs: 19958, assetHash: _hash),
  ],
  media: LessonMediaAsset(
    path: 'assets/skin/test-only-player.mp4',
    sha256: _hash,
    revision: 1,
    durationMs: 19958,
    rightsRef: 'fixture-only',
    avReviewRef: 'fixture-only',
    transcript: 'A silent exercise demo used solely to test playback; chapter markers are synthetic.',
  ),
);

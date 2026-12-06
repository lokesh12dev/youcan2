import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/catalog/exercise_catalog.dart';
import 'package:youcan/catalog/exercise_demos.dart';

void main() {
  test('every built-in demo resolves to a real encoded clip and poster', () {
    final missing = <String>[];
    final broken = <String>[];
    for (final entry in kExerciseDemoKeys.entries) {
      final video = File('assets/exercise_videos/${entry.value}.mp4');
      final poster = File('assets/exercise_videos/${entry.value}.jpg');
      if (!video.existsSync()) missing.add('${entry.key}: ${video.path}');
      if (!poster.existsSync()) missing.add('${entry.key}: ${poster.path}');
      if (video.existsSync()) {
        if (video.lengthSync() < 2048) {
          broken.add('${entry.key}: vídeo demasiado corto (${video.lengthSync()} B)');
        } else {
          final raf = video.openSync();
          final head = raf.readSync(12);
          raf.closeSync();
          final brand = String.fromCharCodes(head.sublist(4, 8));
          if (brand != 'ftyp') broken.add('${entry.key}: MP4 sin cabecera ftyp');
        }
      }
      if (poster.existsSync() && poster.lengthSync() < 1024) {
        broken.add('${entry.key}: póster demasiado pequeño');
      }
    }
    expect(missing, isEmpty, reason: 'demostraciones sin fichero: ${missing.take(8)}');
    expect(broken, isEmpty, reason: 'demostraciones corruptas: ${broken.take(8)}');
    expect(kExerciseDemoKeys.length, greaterThan(300),
        reason: 'el paquete de vídeos parece incompleto');
  });

  test('every built-in demo key belongs to a catalog exercise', () {
    final ids = kExercises.map((e) => e.id).toSet();
    final orphans = kExerciseDemoKeys.keys.where((id) => !ids.contains(id)).toList();
    expect(orphans, isEmpty, reason: 'ids desconocidos: ${orphans.take(8)}');
  });

  test('the asset folder contains no unused clip', () {
    final referenced = kExerciseDemoKeys.values.toSet();
    final files = Directory('assets/exercise_videos')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.mp4'))
        .map((f) => f.path.split('/').last.substring(0, f.path.split('/').last.length - 4))
        .toSet();
    expect(files.difference(referenced), isEmpty, reason: 'clips sin usar en assets');
    expect(referenced.difference(files), isEmpty, reason: 'clips referenciados que faltan');
  });

  test('demo helpers build the matching asset paths', () {
    final id = kExerciseDemoKeys.keys.first;
    final key = kExerciseDemoKeys[id]!;
    expect(exerciseDemoVideo(id), 'assets/exercise_videos/$key.mp4');
    expect(exerciseDemoPoster(id), 'assets/exercise_videos/$key.jpg');
    expect(exerciseDemoVideo('sin-demostracion'), isNull);
    expect(exerciseDemoPoster('sin-demostracion'), isNull);
  });
}

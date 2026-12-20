import 'package:flutter_test/flutter_test.dart';
import 'package:youcan/models/skin_nutrition.dart';

ChapterInfo _chapter(int index, int startMs, int endMs) =>
    ChapterInfo(index: index, label: 'Step $index', startMs: startMs, endMs: endMs);

void main() {
  final chapters = [_chapter(0, 0, 5000), _chapter(1, 5000, 12000), _chapter(2, 12000, 20000)];

  test('no chapters resolves to nothing', () {
    expect(chapterAtPosition(const [], 1000), isNull);
  });

  test('a position before the first boundary keeps the first action', () {
    expect(chapterAtPosition([_chapter(0, 2000, 5000)], 0)?.index, 0);
  });

  test('exact chapter boundaries select the new action', () {
    expect(chapterAtPosition(chapters, 4999)?.index, 0);
    expect(chapterAtPosition(chapters, 5000)?.index, 1);
    expect(chapterAtPosition(chapters, 12000)?.index, 2);
  });

  test('positions inside a chapter keep it selected', () {
    expect(chapterAtPosition(chapters, 8500)?.index, 1);
  });

  test('a position after the last chapter stays on the last action', () {
    expect(chapterAtPosition(chapters, 60000)?.index, 2);
  });
}

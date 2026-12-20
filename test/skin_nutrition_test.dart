import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:youcan/catalog/skin_release.dart';
import 'package:youcan/l10n/l10n.dart';
import 'package:youcan/models/care_video.dart';
import 'package:youcan/models/nutrition.dart';
import 'package:youcan/models/skin_nutrition.dart';
import 'package:youcan/models/skin_video_candidate.dart';
import 'package:youcan/screens/nutrition/care_category.dart';
import 'package:youcan/screens/nutrition/care_home.dart';
import 'package:youcan/screens/nutrition/care_lesson.dart';
import 'package:youcan/screens/nutrition/care_style.dart';
import 'package:youcan/screens/nutrition/care_widgets.dart';
import 'package:youcan/screens/nutrition/skin_hub.dart';
import 'package:youcan/screens/nutrition/skin_lesson.dart';
import 'package:youcan/screens/nutrition/skin_library.dart';
import 'package:youcan/screens/nutrition/skin_routine.dart';
import 'package:youcan/screens/nutrition/skin_search.dart';
import 'package:youcan/screens/nutrition/skin_setup.dart';
import 'package:youcan/screens/nutrition/skin_video_editorial.dart';
import 'package:youcan/screens/nutrition/skin_video_library.dart';
import 'package:youcan/services/backup_zip.dart';
import 'package:youcan/services/care_video_store.dart';
import 'package:youcan/services/food_library.dart';
import 'package:youcan/services/local_store.dart';
import 'package:youcan/services/skin_catalog.dart';
import 'package:youcan/state/fit_state.dart';
import 'package:youcan/state/skin_state.dart';
import 'package:youcan/theme/app_theme.dart';

import 'support/skin_catalog_samples.dart';

void main() {
  final samples = sampleCatalog();
  TestWidgetsFlutterBinding.ensureInitialized();

  // The care home reads the 420-record JSON from the asset bundle alongside
  // the skin catalog. Asset I/O needs the real event loop in widget tests, so
  // pump inside runAsync until the care home is mounted.
  Future<void> pumpSkinHub(WidgetTester tester, Widget app) async {
    await tester.pumpWidget(app);
    await tester.runAsync(() async {
      for (var attempt = 0; attempt < 120 && find.byType(CareHomeScreen).evaluate().isEmpty; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
  }

  setUpAll(() async {
    FoodLibrary.parse(File('assets/data/foods.tsv').readAsStringSync());
    FoodLibrary.parseDishes(File('assets/data/dishes.tsv').readAsStringSync());
    await samples.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.instance.init();
    fit.resetAllData();
    fit.setUnits('kg');
  });

  test('review binds the exact revision, route and verified portion', () {
    final lesson = samples.lessonById('apple_slices')!;
    ReviewedGuide record({int revision = 1, ContentRoute route = ContentRoute.food, String? portion}) =>
        ReviewedGuide(
          lesson: lesson,
          revision: revision,
          route: route,
          textRights: 'test-rights',
          accuracyReview: 'test-accuracy',
          safetyReview: 'test-safety',
          accessibilityReview: 'test-accessibility',
          portionReview: portion,
        );
    expect(record(portion: 'test-portion').eligible, isTrue);
    expect(record(revision: 2, portion: 'test-portion').eligible, isFalse);
    expect(record(route: ContentRoute.drink, portion: 'test-portion').eligible, isFalse);
    expect(record().eligible, isFalse);
  });

  test('strict exclusions reject unpublished or unchecked allergen suitability', () {
    for (final allergen in ['wheat', 'dairy', 'treeNut']) {
      expect(samples.search('apple', exclusions: {allergen}).isEmpty, isTrue);
    }
    expect(samples.search('apple', route: ContentRoute.drink).isEmpty, isTrue);
    expect(samples.search('apple', route: ContentRoute.food).lessons.single.lesson.id, 'apple_slices');
  });

  test('media revision, full coverage and silent alternative are independently required', () {
    final hash = List.filled(64, 'a').join();
    SkinLesson lesson({required int end, int revision = 1, bool hasAudio = false}) => SkinLesson(
      id: 'test-encoding',
      category: SkinCategory.routines,
      name: 'Test encoding',
      format: LessonFormat.video,
      route: ContentRoute.routine,
      assetHash: hash,
      revision: revision,
      steps: const [LessonStep(index: 0, label: 'Frame', description: 'Color bars', amounts: '')],
      capabilities: const {ContentCapability.read, ContentCapability.play},
      chapters: [ChapterInfo(index: 0, label: 'Frame', startMs: 0, endMs: end, assetHash: hash)],
      media: LessonMediaAsset(
        path: 'assets/skin/test.mp4',
        sha256: hash,
        revision: 1,
        durationMs: 1000,
        rightsRef: 'fixture',
        avReviewRef: 'fixture',
        transcript: 'Color bars',
        hasAudio: hasAudio,
      ),
    );
    expect(lesson(end: 1000).hasApprovedMedia, isTrue);
    expect(lesson(end: 900).hasApprovedMedia, isFalse);
    expect(lesson(end: 1000, revision: 2).hasApprovedMedia, isFalse);
    expect(lesson(end: 1000, hasAudio: true).hasApprovedMedia, isFalse);
  });

  test('reviewed routine selection is generic for minors and excludes stale step revisions', () {
    const guide = SkinLesson(
      id: 'test-coach',
      category: SkinCategory.routines,
      name: 'Test coach',
      format: LessonFormat.written,
      route: ContentRoute.routine,
      capabilities: {ContentCapability.read, ContentCapability.recommend, ContentCapability.schedule},
      steps: [
        LessonStep(
          index: 0,
          label: 'Generic',
          description: 'Test only',
          amounts: '',
          routineRule: RoutineRule(period: 'AM', minutes: 2, reason: 'Generic path'),
        ),
        LessonStep(
          index: 1,
          label: 'Restricted',
          description: 'Test only',
          amounts: '',
          routineRule: RoutineRule(period: 'AM', minutes: 2, reason: 'Adults only', adultsOnly: true),
        ),
      ],
    );
    final catalog = SkinCatalog.testOnly([guide], [], []);
    expect(catalog.routineSteps(const RoutineSetup()).map((s) => s.name), ['Generic']);
    expect(catalog.routineSteps(const RoutineSetup(ageRange: 'under18')).map((s) => s.name), ['Generic']);
    final adult = catalog.routineSteps(const RoutineSetup(ageRange: '18-25', amTimeMinutes: 4));
    expect(adult.map((s) => s.name), ['Generic', 'Restricted']);
    expect(catalog.allowsStep(adult.first, schedule: true), isTrue);
    final newer = SkinCatalog.testOnly([guide.copyWith(revision: 2)], [], []);
    expect(newer.allowsStep(adult.first, schedule: true), isFalse);
  });

  test('private export is distinct from backup; wipe clears every private namespace key', () async {
    final skin = SkinState.instance;
    await skin.load();
    final day = DateTime(2026, 12, 7);
    await skin.updateSetup(const RoutineSetup(skinType: 'private-marker'));
    await skin.toggleSaved('private-marker');
    await skin.markSkipped(day, 'PM', 'private-marker');
    await skin.pauseStep('private-marker');
    await skin.updateReminder(enabled: true, amMinute: 500, pmMinute: 1200);
    expect(jsonEncode(skin.exportData()), contains('private-marker'));
    expect(jsonEncode(fit.toJson()), isNot(contains('private-marker')));
    final bytes = await buildBackupZip();
    final archive = ZipDecoder().decodeBytes(bytes);
    expect(utf8.decode(archive.findFile(kBackupJsonEntry)!.readBytes()!), isNot(contains('private-marker')));
    expect(await restoreBackupZip(bytes), isTrue);
    expect(skin.isPaused('private-marker'), isTrue);
    expect(skin.getStatus(day, 'PM', 'private-marker'), StepStatus.skipped);
    await skin.undoStep(day, 'PM', 'private-marker');
    expect(skin.getStatus(day, 'PM', 'private-marker'), StepStatus.ready);
    final pendingBookmark = skin.toggleSaved('pending-private-bookmark');
    await Future.wait([pendingBookmark, skin.wipeAll()]);
    expect(Store.instance.prefs!.getKeys().where((k) => k.startsWith('skin_')), isEmpty);
    expect(jsonEncode(skin.exportData()), isNot(contains('private-marker')));
    expect(skin.reminderEnabled, isFalse);
  });

  testWidgets('withheld IDs open an unavailable view', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const SkinLessonScreen(lessonId: 'V053'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.skinLessonNotFound), findsOneWidget);
  });

  testWidgets('written fixture can be read and followed without creating a diary entry', (tester) async {
    final lesson = samples.lessonById('apple_slices')!;
    final before = fit.foodLog.length;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: SkinLessonScreen.testOnly(lessonId: lesson.id, catalog: samples),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(t.skinWatch), findsNothing);
    await tester.scrollUntilVisible(find.byType(Checkbox), 140);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
    await tester.scrollUntilVisible(find.text(t.skinGuideMode), -140);
    await tester.tap(find.text(t.skinGuideMode));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text(lesson.steps.single.label), 140);
    expect(find.text(lesson.steps.single.label), findsOneWidget);
    expect(fit.foodLog.length, before);
  });

  for (final (label, theme, direction, width, scale) in [
    ('phone light', AppTheme.light, TextDirection.ltr, 390.0, 1.0),
    ('narrow dark RTL', AppTheme.dark, TextDirection.rtl, 320.0, 2.0),
    ('wide AMOLED', AppTheme.amoled, TextDirection.ltr, 1120.0, 1.0),
  ]) {
    testWidgets('video home → collection → lesson and back at $label', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 760);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await pumpSkinHub(
        tester,
        MaterialApp(
          theme: theme,
          builder: (context, child) => Directionality(
            textDirection: direction,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
          ),
          home: const SkinHub(),
        ),
      );
      expect(find.byType(CareHomeScreen), findsOneWidget);
      expect(find.text('Glass skin,\nstep by step'), findsOneWidget);
      expect(find.text('Skin · 210'), findsOneWidget);
      expect(find.text('Hair · 210'), findsOneWidget);
      final chip = find.byKey(const ValueKey('care-chip-cleanse'));
      await tester.scrollUntilVisible(
        chip,
        200,
        scrollable: find.descendant(of: find.byType(CareHomeScreen), matching: find.byType(Scrollable)).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byType(CareCategoryScreen), findsOneWidget);
      expect(find.text('Cleansing & makeup removal'), findsOneWidget);
      final categoryScroll = find.descendant(of: find.byType(CareCategoryScreen), matching: find.byType(Scrollable)).first;
      for (var i = 0; i < 12 && find.byType(CareVideoTile).evaluate().isEmpty; i++) {
        await tester.drag(categoryScroll, const Offset(0, -240));
        await tester.pumpAndSettle();
      }
      final firstTile = find.byType(CareVideoTile).first;
      await tester.ensureVisible(firstTile);
      await tester.pumpAndSettle();
      await tester.tap(firstTile);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(find.byType(CareLessonScreen), findsOneWidget);
      expect(find.textContaining('could not be loaded'), findsOneWidget);
      final saveButton = find.text('Save video');
      await tester.scrollUntilVisible(saveButton, 200, scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(saveButton, findsOneWidget);
      expect(find.text('Original pin'), findsOneWidget);

      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      expect(find.byType(CareCategoryScreen), findsOneWidget);
      // The category header's back button is scrolled off after opening the
      // lesson; use the system back gesture instead.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(CareHomeScreen), findsOneWidget);
    });
  }

  test('V20 editorial configuration partitions all 94 records exactly once', () {
    final records = (jsonDecode(File('assets/skin/video_candidates.json').readAsStringSync()) as List<dynamic>)
        .cast<Map<String, dynamic>>();
    expect(records, hasLength(94));

    final byCategory = <String, List<Map<String, dynamic>>>{};
    for (final record in records) {
      byCategory.putIfAbsent(record['category'] as String, () => []).add(record);
    }
    expect(byCategory.map((category, rows) => MapEntry(category, rows.length)), {
      'Glow Drinks': 21,
      'Food recipes': 28,
      'Homemade face masks': 18,
      'Skincare products': 11,
      'Daily routines': 4,
      'DIY topical': 6,
      'Body care': 4,
      'Hair care': 2,
    });

    expect(skinVideoCategories, hasLength(8));
    expect({for (final editorial in skinVideoCategories) editorial.category}, byCategory.keys.toSet());
    expect(skinVideoHero.videoId, 'V006');
    expect(skinVideoHero.videoId, isNot('V001'));

    for (final editorial in skinVideoCategories) {
      final rows = byCategory[editorial.category]!;
      final ids = {for (final row in rows) row['id'] as String};
      expect(ids, isNotEmpty, reason: editorial.category);
      expect(ids, contains(editorial.featuredId), reason: editorial.category);
      expect(editorial.featuredId, isNot(rows.first['id']), reason: '${editorial.category} featured must not be the first record');

      final subIds = [for (final sub in editorial.subCollections) ...sub.ids];
      expect(subIds.toSet(), ids, reason: '${editorial.category} sub-collections must cover exactly its records');
      expect(subIds.toSet(), hasLength(subIds.length), reason: '${editorial.category} lists no duplicate records');
      expect(File(editorial.asset).existsSync(), isTrue, reason: editorial.asset);
    }
    expect(File(skinVideoHero.asset).existsSync(), isTrue);
  });

  testWidgets('care home is editorial and does not expose internal catalogue chrome', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await pumpSkinHub(tester, MaterialApp(theme: AppTheme.dark, home: const SkinHub()));

    expect(find.byType(CareHomeScreen), findsOneWidget);
    expect(find.text('YOUCAN'), findsOneWidget);
    expect(find.text('Skin & Nutrition'), findsOneWidget);
    expect(find.text('Glass skin,\nstep by step'), findsOneWidget);
    expect(find.text('Start with glass skin'), findsOneWidget);
    expect(find.text('Explore'), findsNothing);
    expect(find.text('Original video library'), findsNothing);
    expect(find.text('Build my routine'), findsNothing);
    expect(find.byWidgetPredicate((widget) => widget.runtimeType.toString().startsWith('SegmentedButton')), findsNothing);
    expect(find.textContaining(RegExp(r'\bV\d{3}\b')), findsNothing);
    expect(find.textContaining('pinimg.com'), findsNothing);
    expect(find.textContaining('in.pinterest.com'), findsNothing);
    expect(
      File('lib/screens/nutrition/skin_video_library.dart').readAsStringSync(),
      isNot(contains('LessonMode')),
      reason: 'the Watch/Follow/Read selector must not return',
    );

    // Switch to the Hair domain and confirm the domain hero, counts and
    // search all follow the active library.
    await tester.tap(find.text('Hair · 210'));
    await tester.pumpAndSettle();
    expect(find.text('Healthy hair,\nwash day to finish'), findsOneWidget);
    expect(find.text('Start with wash day'), findsOneWidget);
    expect(find.text('Hair wash routine'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'curly');
    await tester.pumpAndSettle();
    expect(find.textContaining('for “curly”'), findsOneWidget);
    expect(find.byType(CareVideoTile), findsWidgets);

    await tester.enterText(find.byType(TextField), 'zzzz-no-such-video');
    await tester.pumpAndSettle();
    expect(find.textContaining('No hair videos match'), findsOneWidget);
    await tester.tap(find.text('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('Start with wash day'), findsOneWidget);
  });

  test('care catalogue ships 420 paired videos across 25 populated categories', () async {
    final catalogue = await CareCatalogue.load();
    expect(catalogue.total, 420);
    expect(catalogue.videos, hasLength(420));
    expect(catalogue.categoriesFor('skin'), hasLength(13));
    expect(catalogue.categoriesFor('hair'), hasLength(12));
    expect(catalogue.videosInDomain('skin'), hasLength(210));
    expect(catalogue.videosInDomain('hair'), hasLength(210));

    final ids = <String>{};
    final mp4s = <String>{};
    final pins = <String>{};
    for (final video in catalogue.videos) {
      expect(ids.add(video.id), isTrue, reason: video.id);
      expect(mp4s.add(video.mp4), isTrue, reason: video.mp4);
      expect(pins.add(video.pinId), isTrue, reason: video.pinId);
      expect(video.id, '${video.domain}-${video.pinId}');
      expect(video.title.trim(), isNotEmpty, reason: video.id);
      expect(video.mp4, startsWith('https://v1.pinimg.com/videos/'), reason: video.id);
      expect(video.mp4, endsWith('.mp4'), reason: video.id);
      expect(video.pinUrl, 'https://in.pinterest.com/pin/${video.pinId}/');
      expect(catalogue.hasCategory(video.domain, video.categoryId), isTrue, reason: video.id);
      expect(catalogue.category(video.domain, video.categoryId)!.name, video.category);
      expect(catalogue.byId(video.id), same(video));
      final expectedThumb = ['assets', 'care_videos', '${video.domain}-${video.pinId}.jpg'].join('/');
      expect(video.thumb, expectedThumb);
      expect(File(video.thumb).existsSync(), isTrue, reason: video.thumb);
    }

    for (final domain in const ['skin', 'hair']) {
      var total = 0;
      for (final category in catalogue.categoriesFor(domain)) {
        final items = catalogue.videosIn(domain, category.id);
        expect(items, isNotEmpty, reason: '$domain/${category.id}');
        expect(items.every((video) => video.domain == domain && video.categoryId == category.id), isTrue);
        total += items.length;
      }
      expect(total, 210, reason: domain);
    }

    for (final entry in careHeroes.entries) {
      final hero = catalogue.byId(entry.value.videoId);
      expect(hero, isNotNull, reason: entry.key);
      expect(hero!.domain, entry.key);
    }
  });

  test('care store keeps saved, recent and resume state in its own keys', () async {
    SharedPreferences.setMockInitialValues({});
    final store = CareStore.instance;
    await store.load();
    await store.clearPrivate();
    await store.toggleSaved('skin-1');
    await store.toggleSaved('hair-2');
    await store.markOpened('skin-1');
    await store.markOpened('hair-2');
    await store.markOpened('skin-1');
    await store.saveResume('skin-1', 42000);
    await store.saveResume('hair-2', 1500, notify: true);

    expect(store.isSaved('skin-1'), isTrue);
    expect(store.isSaved('hair-2'), isTrue);
    expect(store.recent, ['skin-1', 'hair-2']);
    expect(store.resumeMs('skin-1'), 42000);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList(careSavedKey), ['hair-2', 'skin-1']);
    expect(prefs.getStringList(careRecentKey), ['skin-1', 'hair-2']);
    expect(jsonDecode(prefs.getString(careResumeKey)!), {'skin-1': 42000, 'hair-2': 1500});
    expect(prefs.getKeys().any((key) => key.startsWith('skin_video')), isFalse);
    expect(jsonEncode(SkinState.instance.exportData()), isNot(contains('skin-1')));
    expect(store.exportData()['saved'], ['hair-2', 'skin-1']);

    await store.toggleSaved('skin-1');
    expect(store.isSaved('skin-1'), isFalse);
    await store.clearPrivate();
    expect(store.saved, isEmpty);
    expect(store.recent, isEmpty);
    expect(store.resume, isEmpty);
    expect(prefs.getKeys().where((key) => key.startsWith('care_videos_')), isEmpty);
  });

  testWidgets('integrated lesson details stay readable at narrow large text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 760);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final records = (jsonDecode(File('assets/skin/video_candidates.json').readAsStringSync()) as List<dynamic>)
        .cast<Map<String, dynamic>>();
    final candidate = SkinVideoCandidate.fromJson(records.firstWhere((row) => row['id'] == 'V006'));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: SkinVideoLessonScreen(candidate: candidate, playbackEnabled: false, mediaUrl: '', isSaved: false),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('What you will need'), 300);
    await tester.ensureVisible(find.text('What you will need'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('What you will need'));
    await tester.pumpAndSettle();
    expect(find.text('Ingredients & materials'), findsOneWidget);
    expect(find.text('Beetroot'), findsOneWidget);
    expect(find.text('seen on screen'), findsOneWidget);
    expect(find.text('No measured amounts'), findsOneWidget);
    expect(find.textContaining('[visual]'), findsNothing);

    await tester.scrollUntilVisible(find.text('Good to know'), 200);
    await tester.ensureVisible(find.text('Good to know'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Good to know'));
    await tester.pumpAndSettle();
    expect(find.text('Before you try this'), findsOneWidget);
    expect(find.text('Keep hot liquids and steam away from the face.'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Descriptive transcript'), 200);
    await tester.ensureVisible(find.text('Descriptive transcript'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descriptive transcript'));
    await tester.pumpAndSettle();
    expect(find.text('Sampled cues, not a verbatim caption track. Tap a moment to jump to it.'), findsOneWidget);

    expect(tester.takeException(), isNull);
  });

  test('member catalog excludes draft recipes, products and all source occurrences', () async {
    final catalog = SkinCatalog.instance;
    await catalog.load();
    for (final lesson in samples.allLessons) {
      expect(catalog.lessonById(lesson.id), isNull);
    }
    for (var i = 1; i <= 94; i++) {
      expect(catalog.lessonById('V${i.toString().padLeft(3, '0')}'), isNull);
    }
    expect(catalog.plans, isEmpty);
    expect(catalog.products, isEmpty);
  });

  test('member reference articles are searchable without unlocking approval gates', () async {
    // Test with the actual loaded catalog (reference articles + released guides)
    final catalog = SkinCatalog.instance;
    await catalog.load();
    
    // Reference articles should still be present and searchable
    for (final category in SkinCategory.values) {
      final lessons = catalog.lessonsIn(category);
      // At least one reference article should exist per category
      expect(lessons.where((l) => l.isReferenceArticle && l.reference != null), isNotEmpty, reason: 'category $category');
    }
    // Search should find reference articles without requiring approval gates
    for (final query in ['cleanser', 'oats', 'diet plan', 'sunscreen', 'morning routine']) {
      expect(catalog.search(query).isEmpty, isFalse, reason: query);
    }
    expect(catalog.search('oats', exclusions: {'wheat'}).isEmpty, isTrue);
    expect(catalog.search('no-such-topic').isEmpty, isTrue);
  });

  test('member recipe scales complete FoodLibrary rows while the infusion stays read-only', () async {
    final catalog = SkinCatalog.instance;
    await catalog.load();
    final bowl = catalog.lessonById('greek-yogurt-bowl')!;
    final lines = catalog.portionLines(bowl, factor: 2)!;
    expect(bowl.canLog, isTrue);
    expect(bowl.isReferenceArticle, isFalse);
    expect(lines, hasLength(7));
    expect(lines.fold<double>(0, (sum, line) => sum + line.grams), 614);
    expect(lines.fold<double>(0, (sum, line) => sum + line.total.kcal), closeTo(760, 1));
    expect(catalog.ingredientByFoodLibraryId('a:greek-yogurt')?.linkedLessonIds, [bowl.id]);

    final infusion = catalog.lessonById('green-tea-citrus')!;
    expect(infusion.hasApprovedText, isTrue);
    expect(infusion.canLog, isFalse);
    expect(catalog.portionLines(infusion), isNull);
  });

  test('global search matches typed product and plan results and excludes unchecked records', () {
    final variant = samples.products.first;
    final item = fit.entryForPortion(
      id: 'test-search-portion',
      name: 'Apple',
      per: const Macros(kcal: 52, protein: 0.3, carbs: 14, fat: 0.2),
      grams: 100,
      meal: Meal.breakfast,
      day: fit.nutritionDay,
    );
    final plan = ReviewedPlan(
      id: 'test-search-plan',
      revision: 1,
      name: 'Test breakfast rotation',
      days: [
        SkinPlanDay(label: 'Monday', items: [item]),
      ],
      eligibility: 'Fixture only',
      reviewRef: 'fixture',
      safetyReview: 'fixture',
      rightsRef: 'fixture',
    );
    final catalog = SkinCatalog.testOnly([], [], [variant], plans: [plan]);
    expect(catalog.search(variant.name).products, [variant]);
    expect(catalog.search('breakfast apple').plans, [plan]);
    expect(catalog.search(variant.name, route: ContentRoute.drink).isEmpty, isTrue);
    expect(catalog.search('apple', exclusions: {'dairy'}).isEmpty, isTrue);
  });

  testWidgets('member can skip the assessment and enter a personal step before saving', (tester) async {
    await pumpSkinHub(
      tester,
      MaterialApp(
        theme: AppTheme.dark,
        home: const SkinHub(),
      ),
    );

    await tester.tap(find.byTooltip('My Routine'));
    await tester.pumpAndSettle();
    expect(find.byType(SkinRoutineScreen), findsOneWidget);
    await tester.tap(find.text(t.buildMyRoutine));
    await tester.pumpAndSettle();
    expect(find.byType(SkinSetupScreen), findsOneWidget);

    await tester.tap(find.text(t.skinSkipAssessment));
    await tester.pumpAndSettle();
    expect(find.byType(SkinRoutinePreviewScreen), findsOneWidget);
    expect(find.text(t.skinManualRoutineTitle), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('skin-personal-AM')), 'My usual morning care');
    await tester.pumpAndSettle();
    expect(find.text('My usual morning care'), findsOneWidget);
    expect(SkinState.instance.routine, isNull);

    await tester.runAsync(() async {
      await tester.tap(find.text(t.setupSaveRoutine));
      // Wait for the queued preference write before leaving the real async zone.
      for (var frame = 0; frame < 50 && find.byType(SkinRoutinePreviewScreen).evaluate().isNotEmpty; frame++) {
        await tester.pumpAndSettle();
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pumpAndSettle();
    expect(find.byType(SkinRoutinePreviewScreen), findsNothing);
    final steps = SkinState.instance.routine!.steps;
    expect(steps.single.name, 'My usual morning care');
    expect(steps.single.isPersonal, isTrue);
    await tester.runAsync(SkinState.instance.wipeAll);
  });

  group('ingredient graph', () {
    test('every linked guide resolves to a reviewed catalog entry', () {
      for (final ingredient in samples.ingredients) {
        for (final id in ingredient.linkedLessonIds) {
          expect(samples.lessonById(id), isNotNull, reason: '${ingredient.id} links missing lesson $id');
        }
      }
    });

    test('a FoodLibrary record resolves back to its ingredient node', () {
      final oats = samples.ingredientByFoodLibraryId('a:oats');
      expect(oats, isNotNull);
      expect(oats!.id, 'oats');
      expect(oats.foodLibraryId, 'a:oats');
      expect(samples.ingredientByFoodLibraryId('a:missing'), isNull);
    });

    test('product example profiles only list known categories', () {
      const known = {'mask', 'cleanser', 'moisturizer', 'sunscreen'};
      for (final product in samples.products) {
        expect(known, contains(product.category), reason: product.id);
        expect(product.ingredients, isNotEmpty, reason: product.id);
      }
    });

    testWidgets('a search result ingredient opens its reviewed detail', (tester) async {
      final ingredient = samples.ingredients.firstWhere((item) => item.name.isNotEmpty);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: SkinSearchScreen(initialQuery: ingredient.name, catalog: samples),
        ),
      );
      await tester.pumpAndSettle();
      final result = find.descendant(of: find.byType(ListView), matching: find.text(ingredient.name)).first;
      await tester.ensureVisible(result);
      await tester.tap(result);
      await tester.pumpAndSettle();
      expect(find.byType(SkinIngredientScreen), findsOneWidget);
      expect(find.text(ingredient.name), findsWidgets);
    });
  });

  group('reminder preference', () {
    test('stays off by default and persists locally without sync data', () async {
      final skin = SkinState.instance;
      expect(skin.reminderEnabled, isFalse);
      await skin.updateReminder(enabled: true, amMinute: 7 * 60 + 15, pmMinute: 21 * 60 + 45);
      final raw = Store.instance.prefs!.getString('skin_reminder_v1');
      expect(raw, isNotNull);
      final map = jsonDecode(raw!) as Map<String, dynamic>;
      expect(map['enabled'], isTrue);
      expect(map['amMinute'], 7 * 60 + 15);
      expect(map['pmMinute'], 21 * 60 + 45);
      await skin.updateReminder(enabled: false, amMinute: 8 * 60, pmMinute: 20 * 60);
      expect(skin.reminderEnabled, isFalse);
    });
  });

  group('verified portions', () {
    test('the portion fixture links apple, not a placeholder food', () {
      final lesson = samples.lessonById('apple_slices');
      expect(lesson, isNotNull);
      expect(lesson!.hasVerifiedPortion, isTrue);
      expect(lesson.items.single.foodLibraryId, 'a:apple');
      expect(lesson.items.single.grams, 100);
    });

    test('scaling changes grams and every macro by the same factor', () {
      final lesson = samples.lessonById('apple_slices')!;
      final one = samples.portionLines(lesson, factor: 1)!;
      final two = samples.portionLines(lesson, factor: 2)!;
      expect(two.single.grams, one.single.grams * 2);
      expect(two.single.total.kcal, closeTo(one.single.total.kcal * 2, 0.001));
      expect(two.single.total.carbs, closeTo(one.single.total.carbs * 2, 0.001));
    });

    test('unverified yield keeps scaling and logging unavailable', () {
      final lesson = samples.lessonById('beetroot_oats_chilla');
      expect(lesson, isNotNull);
      expect(lesson!.hasVerifiedPortion, isFalse);
      expect(samples.portionLines(lesson), isNull);
      expect(lesson.canLog, isFalse);
    });
  });

  group('nutrition handoff', () {
    testWidgets('confirming, viewing and undoing a serving preserves the originating diary day', (
      tester,
    ) async {
      fit.nutritionBeta = true;
      final diaryDay = fit.nutritionDay;
      final route = fit.route;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: SkinLessonScreen.testOnly(lessonId: 'apple_slices', catalog: samples),
        ),
      );
      await tester.pumpAndSettle();
      final log = find.text(t.logServing);
      await tester.scrollUntilVisible(log, 180);
      await tester.tap(log);
      await tester.pumpAndSettle();
      expect(fit.foodLog, isEmpty);

      final confirm = find.text(t.skinConfirmLog);
      await tester.ensureVisible(confirm);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(fit.foodLog, hasLength(1));

      final view = find.text(t.skinViewLog);
      await tester.scrollUntilVisible(view, 120);
      await tester.tap(view);
      await tester.pumpAndSettle();
      expect(fit.route, route);
      expect(fit.nutritionDay, diaryDay);
      expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isTrue);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.undo));
      await tester.pumpAndSettle();
      expect(fit.foodLog, isEmpty);
      expect(view, findsNothing);
    });

    test('a double tap or retry with the same operation id logs once', () {
      final lesson = samples.lessonById('apple_slices')!;
      final per = samples
          .portionLines(lesson, factor: 1)!
          .fold(Macros.zero, (Macros sum, line) => sum + line.total);
      final entry = fit.entryForPortion(
        id: 'sk-apple-retry',
        name: lesson.name,
        per: per,
        grams: 100,
        meal: Meal.breakfast,
        day: fit.nutritionDay,
      );

      final first = fit.logFoodEntry(entry);
      final second = fit.logFoodEntry(entry);

      expect(first, isNotNull);
      expect(second!.id, first!.id);
      expect(fit.foodLog.where((e) => e.id == 'sk-apple-retry').length, 1);
      expect(fit.entriesOn(fit.nutritionDay).length, 1);
    });

    test('a separately confirmed second serving gets its own entry', () {
      final lesson = samples.lessonById('apple_slices')!;
      final per = samples
          .portionLines(lesson, factor: 1)!
          .fold(Macros.zero, (Macros sum, line) => sum + line.total);
      FoodEntry build(String id) => fit.entryForPortion(
        id: id,
        name: lesson.name,
        per: per,
        grams: 100,
        meal: Meal.snacks,
        day: fit.nutritionDay,
      );

      fit.logFoodEntry(build('sk-apple-1'));
      fit.logFoodEntry(build('sk-apple-2'));

      expect(fit.foodLog.length, 2);
      expect(fit.foodLog.map((e) => e.id), containsAll(['sk-apple-1', 'sk-apple-2']));
    });

    test('undo removes exactly the logged entry', () {
      final lesson = samples.lessonById('apple_slices')!;
      final per = samples
          .portionLines(lesson, factor: 1)!
          .fold(Macros.zero, (Macros sum, line) => sum + line.total);
      final entry = fit.entryForPortion(
        id: 'sk-apple-undo',
        name: lesson.name,
        per: per,
        grams: 100,
        meal: Meal.lunch,
        day: fit.nutritionDay,
      );
      fit.logFoodEntry(entry);
      final removed = fit.removeEntry('sk-apple-undo');
      expect(removed?.id, 'sk-apple-undo');
      expect(fit.foodLog.where((e) => e.id == 'sk-apple-undo'), isEmpty);
      expect(fit.entriesOn(fit.nutritionDay), isEmpty);
    });
  });
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';

import '../catalog/exercise_demos.dart';
import '../models/exercise.dart';
import '../services/plan_share.dart';
import '../state/fit_state.dart';
import '../widgets/exercise_media.dart';
import 'connect_api.dart';
import 'connect_entry.dart';
import 'connect_media.dart';
import 'connect_nutrition.dart';
import 'connect_schedule.dart';
import 'connect_session.dart';
import 'connect_skin.dart';
import 'connect_workspace.dart';

Future<Json?> composeCoaching(BuildContext context, String kind) async {
  if (kind == 'exercise_reference') {
    final exercise = await _pickExercise(context);
    return exercise == null
        ? null
        : {
            'kind': kind,
            'payload': {'version': 1, 'exercise': exercise.id, 'title': exercise.name},
          };
  }
  if (kind == 'progress_update') {
    final fields = await connectFields(
      context,
      'Share a progress update',
      [
        const ConnectField('title', 'Title', max: 120),
        const ConnectField('notes', 'What would you like to share?', multiline: true, max: 2000),
      ],
      intro: 'Only the update you write here is shared. Your private progress records stay on this device.',
      action: 'Share update',
    );
    return fields == null
        ? null
        : {
            'kind': kind,
            'payload': {'version': 1, ...fields},
          };
  }
  if (kind == 'check_in') {
    final fields = await connectFields(
      context,
      'Request a check-in',
      [
        const ConnectField('title', 'Check-in title', initial: 'Weekly check-in', max: 120),
        const ConnectField(
          'questions',
          'One question per line',
          initial:
              'How did your workouts feel this week?\nHow are your energy and recovery?\nWhat would you like to discuss?',
          multiline: true,
          max: 1400,
        ),
      ],
      action: 'Send request',
      intro: 'Ask what is useful for coaching. Your client can skip individual questions.',
    );
    if (fields == null || !context.mounted) return null;
    final questions = _lines(fields['questions']!);
    if (questions.isEmpty || questions.length > 8 || questions.any((question) => question.length > 250)) {
      connectNotice(context, 'Enter 1–8 questions, up to 250 characters each.');
      return null;
    }
    return {
      'kind': kind,
      'payload': {'version': 1, 'title': fields['title'], 'questions': questions},
    };
  }
  return Navigator.of(context).push<Json>(MaterialPageRoute(builder: (_) => const _WorkoutForm()));
}

List<String> _lines(String value) =>
    value.split('\n').map((line) => line.trim()).where((line) => line.isNotEmpty).toList();

class _WorkoutForm extends StatefulWidget {
  const _WorkoutForm();

  @override
  State<_WorkoutForm> createState() => _WorkoutFormState();
}

class _WorkoutFormState extends State<_WorkoutForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _notes = TextEditingController();
  final _exercises = <_ExerciseFields>[_ExerciseFields()];
  final _days = <int>{};

  Future<void> _choose(_ExerciseFields fields) async {
    final exercise = await _pickExercise(context);
    if (mounted && exercise != null) setState(() => fields.exercise = exercise);
  }

  Future<void> _preview() async {
    if (!_form.currentState!.validate()) return;
    final payload = {
      'version': 1,
      'title': _name.text.trim(),
      'notes': _notes.text.trim(),
      'days': _days.toList()..sort(),
      'exercises': [for (final fields in _exercises) fields.toJson()],
    };
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(payload['title'] as String, style: connectTitle(context, 32)),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_days.isNotEmpty) Text(_dayNames(_days)),
            if (_notes.text.trim().isNotEmpty) Text(_notes.text.trim()),
            for (final fields in _exercises)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(fields.exercise!.name),
                subtitle: Text(_exercisePrescription(fields.toJson())),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep editing')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Send workout')),
        ],
      ),
    );
    if (send == true && mounted) Navigator.pop(context, {'kind': 'workout', 'payload': payload});
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();
    for (final exercise in _exercises) {
      exercise.dispose();
    }
    super.dispose();
  }

  String? _number(String? value, int min, int max) {
    final number = int.tryParse(value ?? '');
    return number != null && number >= min && number <= max ? null : '$min–$max';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Workout builder')),
    body: SafeArea(
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 15, 22, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Assign a workout', style: connectTitle(context, 40)),
              const SizedBox(height: 15),
              TextFormField(
                controller: _name,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Workout name'),
                validator: (value) => (value ?? '').trim().isEmpty ? 'Enter a name' : null,
              ),
              TextFormField(
                controller: _notes,
                maxLength: 2000,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Coach instructions (optional)'),
              ),
              const SizedBox(height: 8),
              Text('Suggested training days', style: Theme.of(context).textTheme.titleMedium),
              Wrap(
                spacing: 6,
                children: [
                  for (var day = 1; day <= 7; day++)
                    FilterChip(
                      label: Text(_dayNames([day])),
                      selected: _days.contains(day),
                      onSelected: (selected) => setState(() => selected ? _days.add(day) : _days.remove(day)),
                    ),
                ],
              ),
              for (final (index, fields) in _exercises.indexed)
                Padding(
                  key: ObjectKey(fields),
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: FormField<Exercise>(
                              validator: (_) =>
                                  fields.exercise == null ? 'Choose an exercise from the library.' : null,
                              builder: (field) => Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      await _choose(fields);
                                      if (field.mounted) field.didChange(fields.exercise);
                                    },
                                    icon: const Icon(Icons.fitness_center),
                                    label: Text(fields.exercise?.name ?? 'Choose exercise ${index + 1}'),
                                  ),
                                  if (field.errorText case final error?)
                                    Text(error, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                                ],
                              ),
                            ),
                          ),
                          if (fields.exercise case final exercise?
                              when exerciseDemoVideo(exercise.id) != null)
                            IconButton(
                              tooltip: 'Play exercise demonstration',
                              icon: const Icon(Icons.play_circle_outline_rounded),
                              onPressed: () => _showExerciseDemo(context, exercise),
                            ),
                          if (_exercises.length > 1)
                            IconButton(
                              tooltip: 'Remove exercise',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                setState(() => _exercises.removeAt(index));
                                WidgetsBinding.instance.addPostFrameCallback((_) => fields.dispose());
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          for (final (label, control, min, max) in [
                            ('Sets', fields.sets, 1, 20),
                            ('Reps', fields.reps, 1, 200),
                            ('Rest (s)', fields.rest, 0, 900),
                          ])
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(end: 5),
                                child: TextFormField(
                                  controller: control,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(labelText: label),
                                  validator: (value) => _number(value, min, max),
                                ),
                              ),
                            ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: fields.repsMax,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'Max reps (optional)'),
                              validator: (value) => (value ?? '').trim().isEmpty
                                  ? null
                                  : _number(value, int.tryParse(fields.reps.text) ?? 1, 200),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextFormField(
                              controller: fields.weight,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: const InputDecoration(labelText: 'Weight kg (optional)'),
                              validator: (value) {
                                if ((value ?? '').trim().isEmpty) return null;
                                final number = double.tryParse(value!.trim());
                                return number != null && number.isFinite && number >= 0 && number <= 1500
                                    ? null
                                    : 'Enter a valid weight';
                              },
                            ),
                          ),
                        ],
                      ),
                      TextFormField(
                        controller: fields.cue,
                        maxLength: 500,
                        decoration: const InputDecoration(
                          labelText: 'Tempo, effort or technique cue (optional)',
                        ),
                      ),
                    ],
                  ),
                ),
              if (_exercises.length < 25)
                TextButton.icon(
                  onPressed: () => setState(() => _exercises.add(_ExerciseFields())),
                  icon: const Icon(Icons.add),
                  label: const Text('Add exercise'),
                ),
              const SizedBox(height: 12),
              FilledButton(onPressed: _preview, child: const Text('Preview workout')),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ExerciseFields {
  Exercise? exercise;
  final sets = TextEditingController(text: '3');
  final reps = TextEditingController(text: '10');
  final repsMax = TextEditingController();
  final rest = TextEditingController(text: '60');
  final weight = TextEditingController();
  final cue = TextEditingController();

  Json toJson() => {
    'name': exercise!.name,
    'exercise': exercise!.id,
    'sets': int.parse(sets.text),
    'reps': int.parse(reps.text),
    'repsMax': ?int.tryParse(repsMax.text),
    'restSeconds': int.parse(rest.text),
    if (weight.text.trim().isNotEmpty) 'weightKg': double.parse(weight.text),
    if (cue.text.trim().isNotEmpty) 'cue': cue.text.trim(),
  };

  void dispose() {
    for (final controller in [sets, reps, repsMax, rest, weight, cue]) {
      controller.dispose();
    }
  }
}

String _dayNames(Iterable<int> days) =>
    days.map((day) => DateFormat.E().format(DateTime(2024, 1, day))).join(', ');

String _exercisePrescription(Json exercise) =>
    '${exercise['sets']} × ${exercise['reps']}'
    '${exercise['repsMax'] == null ? '' : '–${exercise['repsMax']}'} · ${exercise['restSeconds']}s rest'
    '${exercise['weightKg'] == null ? '' : ' · ${exercise['weightKg']} kg'}'
    '${exercise['cue'] == null ? '' : '\n${exercise['cue']}'}';

Future<Exercise?> _pickExercise(BuildContext context, {bool demoOnly = false}) => showDialog<Exercise>(
  context: context,
  builder: (_) => _CoachExercisePicker(demoOnly: demoOnly),
);

class _CoachExercisePicker extends StatefulWidget {
  const _CoachExercisePicker({required this.demoOnly});
  final bool demoOnly;

  @override
  State<_CoachExercisePicker> createState() => _CoachExercisePickerState();
}

class _CoachExercisePickerState extends State<_CoachExercisePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final choices = fit
        .exercisesMatching(_query)
        .where((exercise) => widget.demoOnly ? exerciseDemoVideo(exercise.id) != null : exercise.mode.isEmpty)
        .take(60)
        .toList();
    return AlertDialog(
      title: Text(widget.demoOnly ? 'Reference demonstrations' : 'Exercise library'),
      content: SizedBox(
        width: 410,
        height: 320,
        child: Column(
          children: [
            TextField(
              decoration: const InputDecoration(hintText: 'Search exercises', prefixIcon: Icon(Icons.search)),
              onChanged: (value) => setState(() => _query = value),
            ),
            Expanded(
              child: choices.isEmpty
                  ? const Center(child: Text('No matching exercises'))
                  : ListView.builder(
                      itemCount: choices.length,
                      itemBuilder: (context, index) {
                        final exercise = choices[index];
                        return ListTile(
                          title: Text(exercise.name),
                          subtitle: Text(exercise.equipment),
                          trailing: exerciseDemoVideo(exercise.id) == null
                              ? null
                              : IconButton(
                                  tooltip: 'Play ${exercise.name} demonstration',
                                  icon: const Icon(Icons.play_circle_outline_rounded),
                                  onPressed: () => _showExerciseDemo(context, exercise),
                                ),
                          onTap: () => Navigator.pop(context, exercise),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))],
    );
  }
}

Future<void> _showExerciseDemo(BuildContext context, Exercise exercise) => Navigator.push<void>(
  context,
  MaterialPageRoute(
    builder: (_) => Scaffold(
      appBar: AppBar(title: Text(exercise.name)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            ExerciseMedia(ex: exercise, live: true),
            for (final step in exercise.steps) ListTile(title: Text(step)),
          ],
        ),
      ),
    ),
  ),
);

Future<Json?> composeFormReview(BuildContext context, ConnectApi api, String conversation, Json attachment) =>
    Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => _FormReviewEditor(api: api, conversation: conversation, attachment: attachment),
      ),
    );

class _FormReviewEditor extends StatefulWidget {
  const _FormReviewEditor({required this.api, required this.conversation, required this.attachment});
  final ConnectApi api;
  final String conversation;
  final Json attachment;

  @override
  State<_FormReviewEditor> createState() => _FormReviewEditorState();
}

class _FormReviewEditorState extends State<_FormReviewEditor> {
  VideoPlayerController? _video;
  late Future<void> _load = _initialize();
  final _notes = TextEditingController();
  final _annotations = <Json>[];
  Exercise? _reference;

  Future<void> _initialize() async {
    await _video?.dispose();
    final headers = await widget.api.authorization();
    if (!mounted) return;
    final path = '/conversations/${widget.conversation}/attachments/${widget.attachment['id']}';
    final player = VideoPlayerController.networkUrl(widget.api.uri(path), httpHeaders: headers);
    _video = player;
    await player.initialize().timeout(const Duration(seconds: 20));
  }

  Future<void> _mark(VideoPlayerController video) async {
    await video.pause();
    if (!mounted) return;
    final time = video.value.position.inMilliseconds / 1000;
    final result = await connectFields(context, '${time.toStringAsFixed(2)}s · Form correction', [
      const ConnectField('note', 'Feedback', max: 500, multiline: true),
    ], action: 'Add correction');
    if (mounted && result != null) {
      setState(() {
        _annotations.add({'seconds': time, 'note': result['note']});
        _annotations.sort((a, b) => (a['seconds'] as num).compareTo(b['seconds'] as num));
      });
    }
  }

  @override
  void dispose() {
    unawaited(_video?.dispose());
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exercise form review')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(17),
        children: [
          FutureBuilder<void>(
            future: _load,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return ListTile(
                  title: const Text('Couldn’t load the exercise video.'),
                  trailing: TextButton(
                    onPressed: () => setState(() => _load = _initialize()),
                    child: const Text('Retry'),
                  ),
                );
              }
              if (snapshot.connectionState != ConnectionState.done) return const LinearProgressIndicator();
              final video = _video!;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: 250, child: ConnectVideoControls(video: video, fullscreen: true)),
                  FilledButton.tonalIcon(
                    onPressed: _annotations.length >= 20 ? null : () => _mark(video),
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: const Text('Add correction at playhead'),
                  ),
                ],
              );
            },
          ),
          for (final (index, item) in _annotations.indexed)
            ListTile(
              title: Text('${(item['seconds'] as num).toStringAsFixed(2)}s · ${item['note']}'),
              leading: const Icon(Icons.play_circle_outline_rounded),
              onTap: () => _video?.seekTo(Duration(milliseconds: ((item['seconds'] as num) * 1000).round())),
              trailing: IconButton(
                tooltip: 'Remove correction',
                onPressed: () => setState(() => _annotations.removeAt(index)),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final exercise = await _pickExercise(context, demoOnly: true);
              if (mounted && exercise != null) setState(() => _reference = exercise);
            },
            icon: const Icon(Icons.video_library_outlined),
            label: Text(_reference?.name ?? 'Attach a reference demonstration'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notes,
            maxLength: 2000,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Overall coaching notes (optional)'),
          ),
          FilledButton(
            onPressed: _annotations.isEmpty
                ? null
                : () => Navigator.pop(context, {
                    'kind': 'form_review',
                    'payload': {
                      'version': 1,
                      'notes': _notes.text.trim(),
                      'annotations': _annotations,
                      if (_reference != null) 'reference': _reference!.id,
                    },
                  }),
            child: const Text('Send form review'),
          ),
        ],
      ),
    ),
  );
}

class ConnectCoachingCard extends StatelessWidget {
  const ConnectCoachingCard({
    super.key,
    required this.row,
    required this.own,
    required this.pending,
    required this.session,
    required this.conversation,
    required this.onSend,
    required this.onDecision,
    required this.findMessage,
  });

  final Json row;
  final bool own;
  final bool pending;
  final ConnectSession session;
  final String conversation;
  final Future<void> Function(Json) onSend;
  final Future<void> Function(String) onDecision;
  final Json? Function(String) findMessage;

  Future<void> _workout(BuildContext context, Json payload) async {
    final exercises = jsonRows(payload['exercises']);
    final days = (payload['days'] as List?)?.cast<int>() ?? const [];
    final plan = PlanRoutine(
      payload['title'] as String,
      [
        for (final (index, exercise) in exercises.indexed)
          PlanItem(
            exercise['name'] as String,
            exercise['sets'] as int,
            id: exercise['exercise'] as String?,
            reps: exercise['reps'] as int,
            repsMax: exercise['repsMax'] as int?,
            weightKg: (exercise['weightKg'] as num?)?.toDouble(),
            restSec: exercise['restSeconds'] as int,
            loggingNote: [
              if (index == 0) payload['notes'] as String? ?? '',
              exercise['cue'] as String? ?? '',
            ].where((note) => note.isNotEmpty).join('\n'),
          ),
      ],
      group: 'YouCan Connect',
      days: days,
    );
    final preview = fit.previewPlan([plan]);
    final decision = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(plan.name, style: connectTitle(context, 33)),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((payload['notes'] as String).isNotEmpty) ...[
              Text(payload['notes'] as String),
              const Divider(),
            ],
            for (final exercise in exercises)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(exercise['name'] as String),
                subtitle: Text(_exercisePrescription(exercise)),
                trailing: _demoButton(context, exercise['exercise'] as String?),
              ),
            if (days.isNotEmpty) Text('Suggested days: ${_dayNames(days)}'),
            if (!own && preview.missed.isNotEmpty)
              Text('These movements are unavailable in your local catalog: ${preview.missed.join(', ')}.'),
            if (!own) const Text('Save adds a routine to your library. It does not change your schedule.'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          if (!own && !pending) ...[
            TextButton(onPressed: () => Navigator.pop(context, 'declined'), child: const Text('Decline')),
            TextButton(
              onPressed: () => Navigator.pop(context, 'changes_requested'),
              child: const Text('Request changes'),
            ),
            if (preview.missed.isEmpty && preview.added > 0)
              FilledButton(
                onPressed: () => Navigator.pop(context, 'accepted'),
                child: const Text('Accept and save'),
              ),
            if (days.isNotEmpty &&
                preview.missed.isEmpty &&
                preview.added > 0 &&
                days.every((day) => !fit.weeklyPlan.containsKey(day)))
              OutlinedButton(
                onPressed: () => Navigator.pop(context, 'schedule'),
                child: const Text('Accept and schedule'),
              ),
          ],
        ],
      ),
    );
    if (decision == null || !context.mounted) return;
    if (decision == 'accepted' || decision == 'schedule') {
      if (!fit.ownsPlan(plan) || decision == 'schedule') {
        fit.applyPlan([plan], schedule: decision == 'schedule');
      }
    }
    await onDecision(decision == 'schedule' ? 'accepted' : decision);
  }

  Widget? _demoButton(BuildContext context, String? id) {
    if (id == null || exerciseDemoVideo(id) == null) return null;
    final exercise = fit.exerciseById(id);
    return exercise == null
        ? null
        : IconButton(
            tooltip: 'Play exercise demonstration',
            onPressed: () => _showExerciseDemo(context, exercise),
            icon: const Icon(Icons.play_circle_outline_rounded),
          );
  }

  Future<void> _respond(BuildContext context, Json payload) async {
    final questions = (payload['questions'] as List).cast<String>();
    final answers = await connectFields(
      context,
      payload['title'] as String,
      [
        for (final (index, question) in questions.indexed)
          ConnectField('$index', question, multiline: true, requiredValue: false, promptAbove: true),
      ],
      intro: 'Only share what you’re comfortable discussing with your trainer.',
      action: 'Send responses',
    );
    if (answers == null) return;
    await onSend({
      'kind': 'check_in_response',
      'replyTo': row['id'],
      'payload': {
        'version': 1,
        'answers': [for (final index in Iterable<int>.generate(questions.length)) answers['$index'] ?? ''],
      },
    });
  }

  @override
  Widget build(BuildContext context) {
    final payload = row['payload'] as Json;
    if (payload['version'] != 1) return const Text('Update YouCan to view this coaching message.');
    switch (row['kind']) {
      case 'skin_resource':
        return TextButton.icon(
          onPressed: pending ? null : () => openSkinResource(context, payload),
          icon: const Icon(Icons.auto_stories_outlined, size: 16),
          label: const Text('Open Skin & Nutrition guide'),
        );
      case 'nutrition_plan':
      case 'library_recipe':
        final recipe = row['kind'] == 'library_recipe';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(recipe ? 'YouCan recipe' : payload['title'] as String, style: connectTitle(context, 26)),
            if (row['decision'] case final String decision)
              Text(switch (decision) {
                'accepted' => 'Accepted',
                'declined' => 'Declined',
                _ => 'Changes requested',
              }),
            TextButton.icon(
              onPressed: pending ? null : () => previewNutrition(context, row, own, onDecision),
              icon: const Icon(Icons.restaurant_menu, size: 16),
              label: Text(recipe ? 'View recipe' : 'Preview meal plan'),
            ),
          ],
        );
      case 'workout':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('WORKOUT ASSIGNMENT', style: Theme.of(context).textTheme.labelSmall),
            Text(payload['title'] as String, style: connectTitle(context, 26)),
            const SizedBox(height: 4),
            Text('${(payload['exercises'] as List).length} exercises'),
            if (row['decision'] case final String decision)
              Text(switch (decision) {
                'accepted' => 'Accepted',
                'declined' => 'Declined',
                _ => 'Changes requested',
              }),
            TextButton.icon(
              onPressed: () => _workout(context, payload),
              icon: const Icon(Icons.fitness_center, size: 16),
              label: const Text('Preview workout'),
            ),
          ],
        );
      case 'check_in':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('COACHING CHECK-IN', style: Theme.of(context).textTheme.labelSmall),
            Text(payload['title'] as String, style: connectTitle(context, 26)),
            for (final question in (payload['questions'] as List).cast<String>()) Text('• $question'),
            if (!own && !pending)
              TextButton(onPressed: () => _respond(context, payload), child: const Text('Respond')),
          ],
        );
      case 'check_in_response':
        final parent = findMessage('${row['reply_to'] ?? row['replyTo']}');
        final questions = (parent?['payload'] as Json?)?['questions'] as List?;
        final answers = (payload['answers'] as List).cast<String>();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Check-in response', style: connectTitle(context, 26)),
            for (final (index, entry) in answers.indexed)
              if (entry.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    '${questions != null && index < questions.length ? questions[index] : 'Question ${index + 1}'}\n$entry',
                  ),
                ),
            if (answers.every((answer) => answer.isEmpty)) const Text('No answers shared.'),
          ],
        );
      case 'nutrition_request':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nutrition guidance request', style: connectTitle(context, 24)),
            Text(payload['notes'] as String),
            if (!own && !pending && session.trainer)
              TextButton(
                onPressed: () async {
                  final plan = await composeNutrition(context, 'nutrition_plan');
                  if (plan != null) await onSend({...plan, 'replyTo': row['id']});
                },
                child: const Text('Respond with a meal plan'),
              ),
          ],
        );
      case 'exercise_reference':
        final exercise = fit.exerciseById(payload['exercise'] as String);
        return TextButton.icon(
          onPressed: exercise == null ? null : () => _showExerciseDemo(context, exercise),
          icon: const Icon(Icons.fitness_center_outlined, size: 17),
          label: Text(exercise?.name ?? 'Exercise unavailable'),
        );
      case 'progress_update':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('PROGRESS UPDATE', style: Theme.of(context).textTheme.labelSmall),
            Text(payload['title'] as String, style: connectTitle(context, 24)),
            Text(payload['notes'] as String),
          ],
        );
      case 'appointment_share':
        return TextButton.icon(
          onPressed: pending
              ? null
              : () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: const Text('Shared consultation')),
                      body: ConnectSchedule(
                        session: session,
                        room: {'id': conversation},
                        appointment: payload['appointment'] as String,
                      ),
                    ),
                  ),
                ),
          icon: const Icon(Icons.event_outlined, size: 17),
          label: const Text('View shared consultation'),
        );
      case 'form_review':
        final parent = findMessage('${row['reply_to'] ?? row['replyTo']}');
        final attachment = (parent?['attachment'] ?? row['reply_attachment']) as Json?;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Exercise form review', style: connectTitle(context, 26)),
            if ((payload['notes'] as String).isNotEmpty) Text(payload['notes'] as String),
            for (final annotation in jsonRows(payload['annotations']))
              TextButton(
                onPressed: attachment == null
                    ? null
                    : () => openConnectMedia(
                        context,
                        session.api,
                        conversation,
                        attachment,
                        start: Duration(milliseconds: ((annotation['seconds'] as num) * 1000).round()),
                      ),
                child: Text('${annotation['seconds']}s · ${annotation['note']}'),
              ),
            if (attachment == null) const Text('Load the original exercise video to open timestamps.'),
            if (_demoButton(context, payload['reference'] as String?) case final demo?)
              Row(children: [const Text('Reference demonstration'), demo]),
          ],
        );
      default:
        return const Text('Coaching message');
    }
  }
}

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/nutrition.dart';
import '../services/food_library.dart';
import '../state/fit_state.dart';
import 'connect_api.dart';
import 'connect_entry.dart';
import 'connect_session.dart';
import 'connect_workspace.dart';

Future<Json?> composeNutrition(BuildContext context, String kind) async {
  await FoodLibrary.load();
  if (!context.mounted) return null;
  if (kind == 'library_recipe') {
    final dish = await showDialog<ReadyDish>(
      context: context,
      builder: (_) => const _CatalogPicker<ReadyDish>(recipes: true),
    );
    return dish == null
        ? null
        : {
            'kind': kind,
            'payload': {'version': 1, 'recipe': dish.id},
          };
  }
  return showDialog<Json>(context: context, builder: (_) => const _NutritionForm());
}

class _CatalogPicker<T> extends StatefulWidget {
  const _CatalogPicker({required this.recipes});
  final bool recipes;

  @override
  State<_CatalogPicker<T>> createState() => _CatalogPickerState<T>();
}

class _CatalogPickerState<T> extends State<_CatalogPicker<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final List<T> choices = widget.recipes
        ? FoodLibrary.searchDishes(_query, appLanguage).take(30).cast<T>().toList()
        : FoodLibrary.foods
              .where(
                (food) =>
                    foldText('${food.nameFor(appLanguage)} ${food.nameFor('en')}').contains(foldText(_query)),
              )
              .take(30)
              .cast<T>()
              .toList();
    return AlertDialog(
      title: Text(widget.recipes ? 'YouCan recipe library' : 'YouCan food library'),
      content: SizedBox(
        width: 380,
        height: 340,
        child: Column(
          children: [
            TextField(
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search catalog'),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: choices.isEmpty
                  ? const Center(child: Text('No matching items'))
                  : ListView.builder(
                      itemCount: choices.length,
                      itemBuilder: (context, index) {
                        final item = choices[index];
                        final name = item is ReadyDish
                            ? item.nameFor(appLanguage)
                            : (item as LibraryFood).nameFor(appLanguage);
                        return ListTile(title: Text(name), onTap: () => Navigator.pop(context, item));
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

class _NutritionForm extends StatefulWidget {
  const _NutritionForm();

  @override
  State<_NutritionForm> createState() => _NutritionFormState();
}

class _NutritionFormState extends State<_NutritionForm> {
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _allergies = TextEditingController();
  final _targets = TextEditingController();
  final _substitutions = TextEditingController();
  final _items = <(LibraryFood, double, Meal)>[];
  final _form = GlobalKey<FormState>();

  Future<void> _add(Meal meal) async {
    final food = await showDialog<LibraryFood>(
      context: context,
      builder: (_) => const _CatalogPicker<LibraryFood>(recipes: false),
    );
    if (!mounted || food == null) return;
    final form = await connectFields(context, food.nameFor(appLanguage), [
      ConnectField('amount', food.liquid ? 'Amount (ml)' : 'Amount (g)', initial: '100', max: 9),
    ], action: 'Add food');
    if (!mounted || form == null) return;
    final amount = double.tryParse(form['amount']!);
    if (amount == null || !amount.isFinite || amount <= 0 || amount > 2500) {
      connectNotice(context, 'Enter an amount between 0 and 2,500.');
      return;
    }
    setState(() => _items.add((food, amount, meal)));
  }

  Future<void> _addRecipe(Meal meal) async {
    final dish = await showDialog<ReadyDish>(
      context: context,
      builder: (_) => const _CatalogPicker<ReadyDish>(recipes: true),
    );
    if (!mounted || dish == null) return;
    final values = await connectFields(context, dish.nameFor(appLanguage), [
      const ConnectField('scale', 'Portion multiplier', initial: '1', max: 8),
    ], action: 'Add recipe ingredients');
    if (!mounted || values == null) return;
    final scale = double.tryParse(values['scale']!);
    if (scale == null || !scale.isFinite || scale <= 0 || scale > 10) {
      connectNotice(context, 'Enter a portion multiplier greater than 0 and at most 10.');
      return;
    }
    final ingredients = fit.dishRecipe(dish).items;
    final added = <(LibraryFood, double, Meal)>[];
    for (final ingredient in ingredients) {
      final food = FoodLibrary.byId(ingredient.foodId);
      final amount = ingredient.shownGrams * scale;
      if (food == null || amount <= 0 || amount > 2500) {
        connectNotice(context, 'This recipe portion cannot be added with the available catalog data.');
        return;
      }
      added.add((food, amount, meal));
    }
    if (added.isEmpty || added.length != dish.items.length || _items.length + added.length > 30) {
      connectNotice(context, 'This recipe is incomplete in the catalog or would exceed 30 foods.');
      return;
    }
    setState(() => _items.addAll(added));
  }

  Future<void> _preview() async {
    if (!_form.currentState!.validate()) return;
    final payload = <String, dynamic>{
      'version': 1,
      'title': _title.text.trim(),
      'notes': _notes.text.trim(),
      'allergies': _allergies.text.trim(),
      'targets': _targets.text.trim(),
      'substitutions': _substitutions.text.trim(),
      'items': [
        for (final (food, amount, meal) in _items) {'food': food.slug, 'amount': amount, 'meal': meal.id},
      ],
    };
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_title.text.trim(), style: connectTitle(context, 32)),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ..._planNotes(payload),
            for (final (food, amount, meal) in _items)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(food.nameFor(appLanguage)),
                subtitle: Text('${meal.id} · $amount ${food.liquid ? 'ml' : 'g'}'),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep editing')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Send meal plan')),
        ],
      ),
    );
    if (mounted && send == true) Navigator.pop(context, {'kind': 'nutrition_plan', 'payload': payload});
  }

  @override
  void dispose() {
    for (final controller in [_title, _notes, _allergies, _targets, _substitutions]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Share a meal plan', style: connectTitle(context, 32)),
    scrollable: true,
    content: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Add food from the YouCan library. Ask your client about allergies and dietary needs first.',
          ),
          TextFormField(
            controller: _title,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Plan name'),
            validator: (value) => (value ?? '').trim().isEmpty ? 'Enter a plan name' : null,
          ),
          for (final (controller, label, max) in [
            (_allergies, 'Client allergies and exclusions', 500),
            (_targets, 'Proposed nutrition targets', 500),
            (_substitutions, 'Substitutions to discuss', 500),
            (_notes, 'Coaching notes', 2000),
          ])
            TextField(
              controller: controller,
              maxLength: max,
              minLines: 1,
              maxLines: 3,
              decoration: InputDecoration(labelText: '$label (optional)'),
            ),
          for (final (index, item) in _items.indexed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.$1.nameFor(appLanguage)),
              subtitle: Text('${item.$3.id} · ${item.$2} ${item.$1.liquid ? 'ml' : 'g'}'),
              trailing: IconButton(
                tooltip: 'Remove food',
                onPressed: () => setState(() => _items.removeAt(index)),
                icon: const Icon(Icons.close),
              ),
            ),
          if (_items.length < 30)
            PopupMenuButton<Meal>(
              onSelected: _add,
              itemBuilder: (_) => [
                for (final slot in kDefaultMeals) PopupMenuItem(value: slot.meal, child: Text(slot.meal.id)),
              ],
              child: const Padding(padding: EdgeInsets.all(12), child: Text('＋ Add food to a meal')),
            ),
          if (_items.length < 30)
            PopupMenuButton<Meal>(
              onSelected: _addRecipe,
              itemBuilder: (_) => [
                for (final slot in kDefaultMeals) PopupMenuItem(value: slot.meal, child: Text(slot.meal.id)),
              ],
              child: const Padding(padding: EdgeInsets.all(12), child: Text('＋ Add a catalog recipe')),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _items.isEmpty ? null : _preview, child: const Text('Preview meal plan')),
    ],
  );
}

List<Widget> _planNotes(Json payload) => [
  for (final (key, label) in [
    ('allergies', 'Client allergies and exclusions'),
    ('targets', 'Proposed targets'),
    ('substitutions', 'Substitutions'),
    ('notes', 'Coaching notes'),
  ])
    if (payload[key] case final String text when text.isNotEmpty)
      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('$label: $text')),
];

Future<void> previewNutrition(
  BuildContext context,
  Json row,
  bool own,
  Future<void> Function(String) decide,
) async {
  await FoodLibrary.load();
  if (!context.mounted) return;
  final payload = row['payload'] as Json;
  final kid = row['kind'];
  final isRecipe = kid == 'library_recipe';
  final dish = isRecipe ? FoodLibrary.dishes.where((dish) => dish.id == payload['recipe']).firstOrNull : null;
  if (isRecipe && dish == null) {
    connectNotice(context, 'This recipe is unavailable in this version of YouCan.');
    return;
  }
  final references = dish != null ? <Json>[] : jsonRows(payload['items']);
  final title = dish?.nameFor(appLanguage) ?? payload['title'] as String;
  final entries = dish == null
      ? <FoodEntry>[]
      : [
          for (final entry in fit.dishRecipe(dish).items)
            entry.copyWith(id: operationId(), meal: Meal.dinner),
        ];
  var missing = dish != null && entries.length != dish.items.length;
  for (final item in references) {
    final food = FoodLibrary.byId('$kLibraryPrefix${item['food']}');
    if (food == null) {
      missing = true;
      continue;
    }
    final amount = (item['amount'] as num).toDouble();
    entries.add(
      FoodEntry(
        id: operationId(),
        at: DateTime.now(),
        meal: Meal(item['meal'] as String),
        name: food.nameFor(appLanguage),
        foodId: food.id,
        grams: amount,
        liquid: food.liquid,
        per: food.per100 * (amount / 100),
      ),
    );
  }
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: connectTitle(context, 32)),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._planNotes(payload),
          for (final item in entries)
            Text(
              '${item.meal.id} · ${item.name} · ${item.shownGrams.toStringAsFixed(1)} ${item.liquid ? 'ml' : 'g'}',
            ),
          const SizedBox(height: 12),
          Text(
            missing
                ? 'Some foods are unavailable in your catalog.'
                : 'Check ingredients against your allergies and dietary needs. Saving does not log any food or schedule your meals.',
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        if (!isRecipe && !own)
          TextButton(onPressed: () => Navigator.pop(context, 'declined'), child: const Text('Decline')),
        if (!isRecipe && !own)
          TextButton(
            onPressed: () => Navigator.pop(context, 'changes_requested'),
            child: const Text('Request changes'),
          ),
        if (!own && !missing && entries.isNotEmpty)
          FilledButton(
            onPressed: () => Navigator.pop(context, 'accepted'),
            child: Text(isRecipe ? 'Save as meal plan' : 'Accept and save'),
          ),
      ],
    ),
  );
  if (!context.mounted || result == null) return;
  if (result == 'accepted') {
    final existing = fit.mealPlans.any(
      (plan) =>
          plan.name == title &&
          plan.items.length == entries.length &&
          plan.items.indexed.every(
            (pair) =>
                pair.$2.foodId == entries[pair.$1].foodId &&
                pair.$2.shownGrams == entries[pair.$1].shownGrams &&
                pair.$2.meal == entries[pair.$1].meal,
          ),
    );
    if (!existing) fit.saveMealPlan(MealPlan(id: '', name: title, items: entries), {});
    connectNotice(context, 'Saved to your meal plans.');
  }
  if (!isRecipe) await decide(result);
}

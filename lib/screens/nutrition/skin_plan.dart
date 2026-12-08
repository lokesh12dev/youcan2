import 'package:flutter/material.dart';

import '../../../catalog/skin_release.dart';
import '../../../l10n/l10n.dart';
import '../../../models/nutrition.dart';
import '../../../models/skin_nutrition.dart';
import '../../../services/skin_catalog.dart';
import '../../../state/fit_state.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/dialogs.dart';
import 'skin_heading.dart';
import 'skin_category.dart';

class SkinPlanScreen extends StatelessWidget {
  const SkinPlanScreen({super.key, this.planId});
  final String? planId;

  @override
  Widget build(BuildContext context) {
    final catalog = SkinCatalog.instance;
    final plans = catalog.plans.where((plan) => planId == null || plan.id == planId);
    final showLessons = planId == null && catalog.lessonsIn(SkinCategory.plans).isNotEmpty;
    return Scaffold(
      backgroundColor: context.gc.pageBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            const Align(alignment: AlignmentDirectional.centerStart, child: SkinBackButton()),
            SkinHeading(t.skinDietPlans),
            const SizedBox(height: 16),
            if (showLessons) const SkinCategoryLessonLinks(category: SkinCategory.plans),
            if (plans.isEmpty && !showLessons) Text(t.skinNoReviewedContent),
            for (final plan in plans)
              ExpansionTile(
                initiallyExpanded: planId != null,
                title: Text(plan.name),
                subtitle: Text(plan.eligibility),
                children: [for (final day in plan.days) _DayPreview(day: day)],
              ),
          ],
        ),
      ),
    );
  }
}

class _DayPreview extends StatelessWidget {
  const _DayPreview({required this.day});
  final SkinPlanDay day;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(day.label, style: Theme.of(context).textTheme.titleLarge),
          for (final item in day.items)
            ListTile(
              title: Text(item.name),
              subtitle: Text('${fit.mealLabel(item.meal)} · ${item.totalGrams.toStringAsFixed(1)} g'),
            ),
          if (day.substitutions.isNotEmpty) Text(day.substitutions),
          TextButton(
            onPressed: fit.nutritionBeta
                ? () async {
                    final save = await askConfirm(
                      context,
                      title: t.skinSavePlanTemplate,
                      body: t.skinSavePlanTemplateBody,
                      confirmLabel: t.save,
                    );
                    if (!save || !context.mounted || !fit.nutritionBeta) return;
                    fit.saveMealPlan(MealPlan(id: '', name: day.label, items: day.items), {});
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.saved)));
                  }
                : null,
            child: Text(t.skinSavePlanTemplate),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';

extension SkinCategoryTitle on SkinCategory {
  String get localizedTitle => switch (this) {
    SkinCategory.routines => t.skinDailyRoutines,
    SkinCategory.food => t.skinFoodRecipes,
    SkinCategory.drinks => t.skinGlowDrinks,
    SkinCategory.plans => t.skinDietPlans,
    SkinCategory.homemade => t.skinHomemadeFaceMasks,
    SkinCategory.commercial => t.skinCommercialFaceMasks,
    SkinCategory.products => t.skinSkincareProducts,
    SkinCategory.ingredients => t.skinIngredientLibrary,
  };
}

class SkinHeading extends StatelessWidget {
  const SkinHeading(this.title, {super.key, this.size});

  final String title;
  final double? size;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      title,
      style: AppTheme.serifHeading(
        size ?? (MediaQuery.sizeOf(context).width >= 800 ? 60 : 44),
        color: context.gc.text,
      ),
    ),
  );
}

class SkinBackButton extends StatelessWidget {
  const SkinBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final label = MaterialLocalizations.of(context).backButtonTooltip;
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: IconButton(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        onPressed: onPressed ?? () => Navigator.maybePop(context),
        icon: Semantics(label: label, child: const BackButtonIcon()),
      ),
    );
  }
}

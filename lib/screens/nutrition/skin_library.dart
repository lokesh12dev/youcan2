// Skin & Nutrition — Ingredients and Products library
// Graph links stay inside the reviewed catalog. Examples are labelled as
// representative profiles, never as brand listings or recommendations.

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../l10n/l10n.dart';
import '../../../models/skin_nutrition.dart';
import '../../../services/food_library.dart';
import '../../../services/skin_catalog.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/ui_kit.dart';
import 'skin_heading.dart';
import 'skin_category.dart';
import 'skin_lesson.dart';

class SkinIngredientIndexScreen extends StatelessWidget {
  const SkinIngredientIndexScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final ingredients = SkinCatalog.instance.ingredients.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SkinBackButton(),
                    SkinHeading(t.skinIngredientLibrary),
                    Text(t.skinIngredientLibraryNote),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SkinCategoryLessonLinks(category: SkinCategory.ingredients)),
            if (ingredients.isEmpty)
              SliverFillRemaining(hasScrollBody: false, child: _EmptyLibrary(icon: PhosphorIconsRegular.leaf))
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                sliver: SliverList.separated(
                  itemCount: ingredients.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _IngredientTile(ingredient: ingredients[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _IngredientTile extends StatelessWidget {
  const _IngredientTile({required this.ingredient});

  final IngredientNode ingredient;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final linked = ingredient.linkedLessonIds.length;
    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinIngredientScreen(ingredientId: ingredient.id))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: gc.sageSoft, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Icon(PhosphorIconsRegular.leaf, size: 21, color: gc.sage)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ingredient.name,
                    style: AppTheme.f(15.5, weight: FontWeight.w700, color: gc.text),
                  ),
                  if (ingredient.aliases.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      ingredient.aliases.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    linked == 0 ? t.skinNoLinkedGuides : '$linked ${linked == 1 ? t.guide : t.guides}',
                    style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textTertiary),
                  ),
                ],
              ),
            ),
            _RouteChip(route: ingredient.route),
            const SizedBox(width: 6),
            Icon(PhosphorIconsRegular.caretRight, size: 18, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

class SkinIngredientScreen extends StatelessWidget {
  const SkinIngredientScreen({super.key, required this.ingredientId, this.catalog});

  final String ingredientId;

  /// Test/embedding override; the app uses the loaded singleton.
  final SkinCatalog? catalog;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final activeCatalog = catalog ?? SkinCatalog.instance;
    final ingredient = activeCatalog.ingredientById(ingredientId);
    final lessons = ingredient == null
        ? const <SkinLesson>[]
        : ingredient.linkedLessonIds.map(activeCatalog.lessonById).whereType<SkinLesson>().toList();
    final products = ingredient == null
        ? const <ProductVariant>[]
        : activeCatalog.products
              .where((p) => activeCatalog.productReview(p.id)?.ingredientLinks.containsValue(ingredient.id) == true)
              .toList();

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SkinBackButton(),
                    SkinHeading(ingredient?.name ?? t.skinIngredientLibrary),
                    if (ingredient?.route.label case final String subtitle) Text(subtitle),
                  ],
                ),
              ),
            ),
            if (ingredient == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyLibrary(icon: PhosphorIconsRegular.leaf, title: t.skinIngredientNotFound),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                sliver: SliverList.list(
                  children: [
                    if (ingredient.note.isNotEmpty) _NoteCard(text: ingredient.note),
                    if (ingredient.aliases.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      _SectionTitle(t.skinAlsoKnownAs),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final alias in ingredient.aliases)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: gc.bgRaised,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: gc.border),
                              ),
                              child: Text(
                                alias,
                                style: AppTheme.f(13, weight: FontWeight.w600, color: gc.textSecondary),
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (ingredient.foodLibraryId != null) ...[
                      const SizedBox(height: 18),
                      _FoodNutritionCard(foodId: ingredient.foodLibraryId!),
                    ],
                    const SizedBox(height: 22),
                    _SectionTitle(t.skinLinkedGuides),
                    const SizedBox(height: 8),
                    if (lessons.isEmpty)
                      _InlineEmpty(text: t.skinNoLinkedGuides)
                    else
                      for (final lesson in lessons) ...[
                        _LinkedLessonTile(lesson: lesson),
                        const SizedBox(height: 8),
                      ],
                    const SizedBox(height: 14),
                    _SectionTitle(t.skinFoundInProducts),
                    const SizedBox(height: 8),
                    if (products.isEmpty)
                      _InlineEmpty(text: t.skinNoProducts)
                    else
                      for (final product in products) ...[
                        _LinkedProductTile(product: product),
                        const SizedBox(height: 8),
                      ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SkinProductShelfScreen extends StatelessWidget {
  const SkinProductShelfScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final catalog = SkinCatalog.instance;
    final products = catalog.products;

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BackButton(),
                    SkinHeading(t.skinSkincareProducts),
                     if (products.isNotEmpty) Text(t.skinProductShelfNote),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SkinCategoryLessonLinks(category: SkinCategory.products)),
             if (products.isEmpty && catalog.lessonsIn(SkinCategory.products).isEmpty)
               const SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyLibrary(icon: PhosphorIconsRegular.flask),
              )
             else if (products.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                sliver: SliverList.separated(
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (_, i) => _ProductTile(product: products[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({required this.product});

  final ProductVariant product;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinProductScreen(productId: product.id))),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: gc.accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Center(child: Icon(PhosphorIconsRegular.flask, size: 21, color: gc.accent)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: AppTheme.f(15.5, weight: FontWeight.w700, color: gc.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _productSubtitle(product),
                    style: AppTheme.f(12.5, weight: FontWeight.w500, color: gc.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.ingredients.take(3).join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
                  ),
                ],
              ),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 18, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

class SkinProductScreen extends StatelessWidget {
  const SkinProductScreen({super.key, required this.productId});

  final String productId;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final product = SkinCatalog.instance.productById(productId);

    return Scaffold(
      backgroundColor: gc.pageBg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const BackButton(),
                    SkinHeading(product?.name ?? t.skinSkincareProducts),
                    if (product != null) Text(_productSubtitle(product)),
                  ],
                ),
              ),
            ),
            if (product == null)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyLibrary(icon: PhosphorIconsRegular.flask, title: t.skinProductNotFound),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                sliver: SliverList.list(
                  children: [
                    _NoteCard(text: t.skinNotARecommendation),
                    if (product.isFragranceFree || product.isEssentialOilFree) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (product.isFragranceFree)
                            _FlagChip(label: t.skinFragranceFree, icon: PhosphorIconsRegular.flowerLotus),
                          if (product.isEssentialOilFree)
                            _FlagChip(label: t.skinEssentialOilFree, icon: PhosphorIconsRegular.drop),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    _SectionTitle(t.skinLabelIngredients),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final name in product.ingredients)
                          _IngredientChip(
                            name: name,
                            nodeId: SkinCatalog.instance.productReview(product.id)?.ingredientLinks[name],
                          ),
                      ],
                    ),
                    if (product.labelDirections?.isNotEmpty ?? false) ...[
                      const SizedBox(height: 20),
                      _SectionTitle(t.skinLabelDirections),
                      const SizedBox(height: 6),
                      Text(
                        product.labelDirections!,
                        style: AppTheme.f(14.5, weight: FontWeight.w500, color: gc.text, height: 1.45),
                      ),
                    ],
                    const SizedBox(height: 20),
                    _SectionTitle(t.skinAllergens),
                    const SizedBox(height: 6),
                    Text(
                      product.allergens.isEmpty ? t.skinNoneListed : product.allergens.join(' · '),
                      style: AppTheme.f(14, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _IngredientChip extends StatelessWidget {
  const _IngredientChip({required this.name, this.nodeId});

  final String name;
  final String? nodeId;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final match = nodeId == null ? null : SkinCatalog.instance.ingredientById(nodeId!);
    final node = match?.route == ContentRoute.product ? match : null;
    final content = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: node == null ? gc.bgRaised : gc.sageSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: node == null ? gc.border : gc.sage.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              name,
              style: AppTheme.f(
                13,
                weight: FontWeight.w600,
                color: node == null ? gc.textSecondary : gc.text,
              ),
            ),
          ),
          if (node != null) ...[
            const SizedBox(width: 5),
            Icon(PhosphorIconsRegular.caretRight, size: 13, color: gc.sage),
          ],
        ],
      ),
    );
    if (node == null) return content;
    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinIngredientScreen(ingredientId: node.id))),
      scale: 0.97,
      child: content,
    );
  }
}

String _productSubtitle(ProductVariant product) => [
  product.brand,
  if (SkinCatalog.instance.productReview(product.id) case final review?) review.region,
  _categoryLabel(product.category),
].where((label) => label.trim().isNotEmpty).join(' · ');

class _LinkedLessonTile extends StatelessWidget {
  const _LinkedLessonTile({required this.lesson});

  final SkinLesson lesson;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinLessonScreen(lessonId: lesson.id))),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Icon(lesson.category.iconName.phosphorIcon, size: 19, color: gc.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lesson.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(14.5, weight: FontWeight.w700, color: gc.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    lesson.format.label,
                    style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 17, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _LinkedProductTile extends StatelessWidget {
  const _LinkedProductTile({required this.product});

  final ProductVariant product;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Pressable(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => SkinProductScreen(productId: product.id))),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: gc.bgRaised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: gc.border),
        ),
        child: Row(
          children: [
            Icon(PhosphorIconsRegular.flask, size: 19, color: gc.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.f(14.5, weight: FontWeight.w700, color: gc.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${t.skinExampleProfile} · ${_categoryLabel(product.category)}',
                    style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(PhosphorIconsRegular.caretRight, size: 17, color: gc.textTertiary),
          ],
        ),
      ),
    );
  }
}

class _FoodNutritionCard extends StatelessWidget {
  const _FoodNutritionCard({required this.foodId});

  final String foodId;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final food = FoodLibrary.byId(foodId);
    if (food == null) return _InlineEmpty(text: t.skinNoNutritionLink);
    final macros = food.per100;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gc.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(PhosphorIconsRegular.forkKnife, size: 17, color: gc.sage),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  food.nameFor(appLanguage),
                  style: AppTheme.f(14, weight: FontWeight.w700, color: gc.text),
                ),
              ),
              Text(
                t.nutritionPer100g,
                style: AppTheme.f(11.5, weight: FontWeight.w600, color: gc.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _Macro(label: '${macros.kcal.toStringAsFixed(0)} kcal', color: gc.accent),
              const SizedBox(width: 8),
              _Macro(label: 'P ${macros.protein.toStringAsFixed(0)}', color: gc.sage),
              const SizedBox(width: 8),
              _Macro(label: 'C ${macros.carbs.toStringAsFixed(0)}', color: gc.brass),
              const SizedBox(width: 8),
              _Macro(label: 'F ${macros.fat.toStringAsFixed(0)}', color: gc.sageSoft),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t.skinNutritionSource,
            style: AppTheme.f(11.5, weight: FontWeight.w500, color: gc.textTertiary, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _Macro extends StatelessWidget {
  const _Macro({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(8)),
      child: Text(
        label,
        style: AppTheme.f(11.5, weight: FontWeight.w700, color: color),
      ),
    );
  }
}

class _RouteChip extends StatelessWidget {
  const _RouteChip({required this.route});

  final ContentRoute route;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: gc.bgRaised2, borderRadius: BorderRadius.circular(6)),
      child: Text(
        route.filterLabel,
        style: AppTheme.f(9.5, weight: FontWeight.w700, color: gc.textSecondary),
      ),
    );
  }
}

class _FlagChip extends StatelessWidget {
  const _FlagChip({required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: gc.sageSoft,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: gc.sage.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: gc.sage),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTheme.f(12, weight: FontWeight.w700, color: gc.sage),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: AppTheme.f(13, weight: FontWeight.w700, color: context.gc.textSecondary),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: gc.bgRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gc.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(PhosphorIconsRegular.info, size: 18, color: gc.info),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppTheme.f(13.5, weight: FontWeight.w500, color: gc.textSecondary, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.gc.bgRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.gc.border),
      ),
      child: Text(
        text,
        style: AppTheme.f(13, weight: FontWeight.w500, color: context.gc.textTertiary, height: 1.35),
      ),
    );
  }
}

class _EmptyLibrary extends StatelessWidget {
  const _EmptyLibrary({required this.icon, this.title});

  final IconData icon;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(color: gc.bgRaised2, shape: BoxShape.circle),
              child: Center(child: Icon(icon, size: 34, color: gc.textTertiary)),
            ),
            const SizedBox(height: 18),
            Text(
              title ?? t.skinNoGuidesYet,
              textAlign: TextAlign.center,
              style: AppTheme.f(16, weight: FontWeight.w700, color: gc.text),
            ),
          ],
        ),
      ),
    );
  }
}

String _categoryLabel(String category) => switch (category) {
  'mask' => t.skinProductMask,
  'cleanser' => t.skinProductCleanser,
  'moisturizer' => t.skinProductMoisturizer,
  'sunscreen' => t.skinProductSunscreen,
  _ => category,
};

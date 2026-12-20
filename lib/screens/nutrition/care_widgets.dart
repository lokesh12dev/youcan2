import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/care_video.dart';
import '../../../theme/app_colors.dart';
import 'care_style.dart';

/// Shared content frame for the care library: 1180 max width, centered.
class CareMaxWidth extends StatelessWidget {
  const CareMaxWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1180),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

/// Horizontal padding that keeps sliver grids aligned with the 1180 px frame.
double careSidePadding(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;
  return math.max(20, (width - 1180) / 2 + 20);
}

/// Portrait demonstration card. Every video uses the same 9:14 frame with a
/// cover-fit bundled thumbnail, a play affordance and a two-line title.
class CareVideoTile extends StatelessWidget {
  const CareVideoTile({
    super.key,
    required this.video,
    required this.onTap,
    this.saved = false,
    this.showCategory = false,
    this.resumeLabel,
    this.cacheWidth = 480,
  });

  final CareVideo video;
  final VoidCallback onTap;
  final bool saved;
  final bool showCategory;
  final String? resumeLabel;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final fallback = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [gc.bgRaised2, gc.bgRaised],
        ),
      ),
      child: Center(child: Icon(careCategoryIcon(video.categoryId), size: 30, color: gc.accentSoft)),
    );
    return Semantics(
      button: true,
      label: '${video.title}. ${video.category}.',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                video.thumb,
                fit: BoxFit.cover,
                cacheWidth: cacheWidth,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => fallback,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x12000000), Color(0x26000000), Color(0xE6000000)],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
              Positioned(
                top: 8,
                left: 8,
                right: 8,
                child: Row(
                  children: [
                    if (saved)
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(color: Color(0x99000000), shape: BoxShape.circle),
                        child: Icon(Icons.bookmark, size: 14, color: gc.accent),
                      ),
                    if (saved && resumeLabel != null) const SizedBox(width: 6),
                    if (resumeLabel != null)
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xB3000000),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            resumeLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.2,
                              color: gc.accent,
                            ),
                          ),
                        ),
                      ),
                    const Spacer(),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: const Color(0x59000000),
                        shape: BoxShape.circle,
                        border: Border.all(color: const Color(0x40FFFFFF)),
                      ),
                      child: const Icon(Icons.play_arrow_rounded, size: 16, color: Colors.white),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showCategory)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          video.category.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 8.5,
                            letterSpacing: 1.1,
                            fontWeight: FontWeight.w700,
                            color: gc.accent,
                          ),
                        ),
                      ),
                    Text(
                      video.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded search field shared by the home and category screens.
class CareSearchField extends StatelessWidget {
  const CareSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(100),
      borderSide: BorderSide(color: gc.border),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: TextStyle(fontFamily: 'Inter', fontSize: 14, color: gc.text),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontFamily: 'Inter', fontSize: 14, color: gc.textTertiary),
        prefixIcon: Icon(Icons.search_rounded, color: gc.textSecondary),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: onClear,
                icon: Icon(Icons.close_rounded, color: gc.textSecondary),
              ),
        filled: true,
        fillColor: gc.bgRaised,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: gc.accent)),
      ),
    );
  }
}

String careTimeLabel(int milliseconds) {
  final totalSeconds = milliseconds ~/ 1000;
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../connect/connect_api.dart';
import '../theme/app_colors.dart';

/// Display heading used across the authentication experience.
TextStyle authTitle(BuildContext context, [double size = 42]) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  fontWeight: FontWeight.w700,
  height: 1.04,
  letterSpacing: -size * 0.025,
  color: context.gc.text,
);

void authNotice(BuildContext context, String message) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

Future<void> openLegal(BuildContext context, String label, String value) async {
  final uri = Uri.tryParse(value);
  if (uri != null && uri.scheme == 'https') {
    if (!await launchUrl(uri) && context.mounted) authNotice(context, 'Couldn’t open $label.');
    return;
  }
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(label),
      content: Text(
        'The $label document is not published in this build. '
        'It will be available from the YouCan website before release.',
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
    ),
  );
}

class AuthLegalLinks extends StatelessWidget {
  const AuthLegalLinks({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.gc;
    final style = TextStyle(
      color: colors.textTertiary,
      fontSize: compact ? 12 : 12.5,
      fontWeight: FontWeight.w500,
      decoration: TextDecoration.none,
    );
    return Wrap(
      spacing: 10,
      runSpacing: 2,
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        TextButton(
          key: const ValueKey('auth-terms'),
          onPressed: () => openLegal(context, 'Terms of Service', connectTerms),
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: Size.zero),
          child: Text('Terms of Service', style: style),
        ),
        Text('·', style: style.copyWith(color: colors.textTertiary)),
        TextButton(
          key: const ValueKey('auth-privacy'),
          onPressed: () => openLegal(context, 'Privacy Policy', connectPrivacy),
          style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), minimumSize: Size.zero),
          child: Text('Privacy Policy', style: style),
        ),
      ],
    );
  }
}

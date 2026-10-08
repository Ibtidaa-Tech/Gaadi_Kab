import 'package:flutter/material.dart';

import '../l10n/strings.dart';

/// "Designed and developed by Ibtidaa Tech".
///
/// One widget, used on the home screen and in About, so the company name is
/// never spelled two different ways. It matches the name in the Terms, the
/// Privacy Policy and the Play listing.
class MadeBy extends StatelessWidget {
  const MadeBy({super.key, this.padding = const EdgeInsets.all(16)});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Center(
        child: Text(
          S.of(context).designedBy,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

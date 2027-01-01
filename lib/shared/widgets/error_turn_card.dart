import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';

class ErrorTurnCard extends StatelessWidget {
  const ErrorTurnCard({
    super.key,
    required this.turnId,
    required this.message,
    this.onRetry,
    this.onContinue,
    this.onSwitchModel,
    this.onCheckKey,
  });

  final String turnId;
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onContinue;
  final VoidCallback? onSwitchModel;
  final VoidCallback? onCheckKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Card(
      key: ValueKey('error_turn_$turnId'),
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.errorTurnTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onRetry != null)
                  FilledButton(
                    onPressed: onRetry,
                    child: Text(l10n.errorTurnRetry),
                  ),
                if (onContinue != null)
                  OutlinedButton(
                    onPressed: onContinue,
                    child: Text(l10n.errorTurnContinue),
                  ),
                if (onSwitchModel != null)
                  OutlinedButton(
                    onPressed: onSwitchModel,
                    child: Text(l10n.errorTurnSwitchModel),
                  ),
                if (onCheckKey != null)
                  TextButton.icon(
                    onPressed: onCheckKey,
                    icon: const Icon(Icons.key_outlined, size: 16),
                    label: Text(l10n.checkKeyAction),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

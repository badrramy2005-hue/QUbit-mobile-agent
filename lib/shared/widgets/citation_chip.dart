import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/utils/bidi.dart';

class CitationChip extends StatelessWidget {
  const CitationChip({super.key, required this.marker, this.onTap});

  final int marker;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final base = dark ? Colors.white : Colors.black;
    return Material(
      color: base.withValues(alpha: dark ? 0.12 : 0.07),
      shape: StadiumBorder(
        side: BorderSide(color: base.withValues(alpha: 0.18), width: 1),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onTap!();
              },
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(6, 2, 6, 2),
          child: Text(
            isolateBidi('[$marker]'),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.onSurface,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

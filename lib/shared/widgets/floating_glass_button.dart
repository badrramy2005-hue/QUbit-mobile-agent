import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Floating circular or pill-shaped glass control used instead of rectangular
/// AppBar / NavigationBar chrome.
class FloatingGlassButton extends StatelessWidget {
  const FloatingGlassButton({
    super.key,
    this.icon,
    this.label,
    this.onPressed,
    this.tooltip,
    this.selected = false,
    this.blur = true,
    this.size = 46,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.heroTag,
  });

  final IconData? icon;
  final String? label;
  final VoidCallback? onPressed;
  final String? tooltip;
  final bool selected;
  final bool blur;
  final double size;
  final EdgeInsetsGeometry padding;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final base = dark ? Colors.white : Colors.black;
    final radius = BorderRadius.circular(999);
    final isIconOnly = label == null || label!.isEmpty;
    Widget button = Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: radius,
        onTap: onPressed == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onPressed!();
              },
        child: Container(
          height: size,
          width: isIconOnly ? size : null,
          padding: isIconOnly ? EdgeInsets.zero : padding,
          decoration: BoxDecoration(
            color: (selected ? base.withValues(alpha: 0.16) : base.withValues(alpha: dark ? 0.08 : 0.05)),
            borderRadius: radius,
            border: Border.all(
              color: base.withValues(alpha: selected ? 0.32 : 0.12),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.35 : 0.10),
                blurRadius: 18,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: isIconOnly ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null)
                Icon(
                  icon,
                  size: isIconOnly ? 22 : 18,
                  color: scheme.onSurface.withValues(
                    alpha: onPressed == null ? 0.4 : 0.92,
                  ),
                ),
              if (!isIconOnly) ...[
                if (icon != null) const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.92),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (blur) {
      button = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: button,
        ),
      );
    }
    if (tooltip != null && tooltip!.isNotEmpty) {
      button = Tooltip(message: tooltip!, child: button);
    }
    if (heroTag != null) {
      button = Hero(tag: heroTag!, child: button);
    }
    // Keep a comfortable minimum touch target without enlarging the visual pill.
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: 48, minWidth: isIconOnly ? 48 : 48),
      child: Center(widthFactor: 1, heightFactor: 1, child: button),
    );
  }
}

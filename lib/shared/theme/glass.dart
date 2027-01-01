import 'dart:ui';

import 'package:flutter/material.dart';

/// Lightweight translucent glass surface. Blur is reserved for persistent
/// floating pills, the side drawer and modal sheets (spec §2), so [blur]
/// defaults to false for cards inside scrolling lists.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.borderRadius = 22,
    this.blur = false,
    this.blurSigma = 18,
    this.color,
    this.borderColor,
    this.width,
    this.height,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final bool blur;
  final double blurSigma;
  final Color? color;
  final Color? borderColor;
  final double? width;
  final double? height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final brightness = scheme.brightness;
    final fill =
        color ??
        (brightness == Brightness.dark
            ? Colors.white.withValues(alpha: 0.055)
            : Colors.black.withValues(alpha: 0.035));
    final stroke =
        borderColor ?? scheme.onSurface.withValues(alpha: 0.09);
    final radius = BorderRadius.circular(borderRadius);
    Widget content = Container(
      width: width,
      height: height,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: blur ? fill.withValues(alpha: fill.a * 1.6) : fill,
        borderRadius: radius,
        border: Border.all(color: stroke, width: 1),
        boxShadow: [
          BoxShadow(
            color: scheme.shadow.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
    if (blur) {
      content = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: content,
        ),
      );
    }
    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

abstract final class GlassPill {
  static BoxDecoration decoration(
    BuildContext context, {
    bool selected = false,
    bool blur = true,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final base = dark ? Colors.white : Colors.black;
    return BoxDecoration(
      color: selected
          ? (dark
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.black.withValues(alpha: 0.08))
          : base.withValues(alpha: dark ? 0.08 : 0.045),
      borderRadius: BorderRadius.circular(999),
      border: Border.all(
        color: (dark ? Colors.white : Colors.black).withValues(
          alpha: selected ? 0.28 : 0.10,
        ),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? 0.35 : 0.10),
          blurRadius: blur ? 22 : 8,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import 'floating_glass_button.dart';

/// Frameless page shell: zero rectangular AppBar/NavigationBar. Floating
/// circular/pill glass controls sit inside SafeArea over edge-to-edge content.
class GlassScaffold extends StatelessWidget {
  const GlassScaffold({
    super.key,
    required this.body,
    this.title,
    this.showMenu = true,
    this.showBack = false,
    this.actions = const [],
    this.floatingBottom,
    this.drawer,
    this.resizeToAvoidBottomInset = true,
  });

  final Widget body;
  final String? title;
  final bool showMenu;
  final bool showBack;
  final List<Widget> actions;
  final Widget? floatingBottom;
  final Widget? drawer;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      drawer: drawer,
      body: Stack(
        children: [
          // Reserve the floating header's SafeArea height so titles/actions
          // never collide with scrolling content or edge-to-edge insets.
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.only(top: 54),
                child: body,
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
                child: Row(
                  children: [
                    if (showMenu)
                      Builder(
                        builder: (ctx) => FloatingGlassButton(
                          icon: Icons.menu,
                          tooltip: l10n.openMenu,
                          onPressed: () => Scaffold.of(ctx).openDrawer(),
                        ),
                      ),
                    if (showMenu && showBack) const SizedBox(width: 6),
                    if (showBack)
                      Builder(
                        builder: (ctx) => FloatingGlassButton(
                          icon: Directionality.of(context) == TextDirection.rtl
                              ? Icons.arrow_forward
                              : Icons.arrow_back,
                          tooltip: l10n.backAction,
                          onPressed: () {
                            final navigator = Navigator.of(context);
                            if (navigator.canPop()) {
                              navigator.pop();
                            } else {
                              Navigator.of(context).maybePop();
                            }
                          },
                        ),
                      ),
                    if (showMenu || showBack) const SizedBox(width: 8),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, titleConstraints) {
                          if (titleConstraints.maxWidth < 88) {
                            return const SizedBox.shrink();
                          }
                          return Center(
                            child: Semantics(
                              header: true,
                              child: Container(
                                constraints: const BoxConstraints(maxWidth: 360),
                                padding: const EdgeInsetsDirectional.fromSTEB(
                                  14,
                                  8,
                                  14,
                                  8,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerHighest
                                      .withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: scheme.onSurface.withValues(
                                      alpha: 0.09,
                                    ),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  title!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.labelLarge,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (actions.isNotEmpty) const SizedBox(width: 8),
                    for (final action in actions) ...[
                      const SizedBox(width: 6),
                      action,
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (floatingBottom != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 12, 10),
                  child: Center(child: floatingBottom!),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact translucent floating segmented pill used for mode switching and
/// grounding selection.
class GlassSegmentedPill<T> extends StatelessWidget {
  const GlassSegmentedPill({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.iconBuilder,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final IconData Function(T value)? iconBuilder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final base = dark ? Colors.white : Colors.black;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: base.withValues(alpha: dark ? 0.08 : 0.05),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: base.withValues(alpha: 0.10),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.35 : 0.10),
            blurRadius: 22,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.center,
        children: [
          for (final option in options)
            Tooltip(
              message: option.$2,
              child: Semantics(
                selected: option.$1 == selected,
                button: true,
                child: Material(
                  color: option.$1 == selected
                      ? base.withValues(alpha: dark ? 0.18 : 0.10)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelected(option.$1),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(11, 8, 11, 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (iconBuilder != null) ...[
                            Icon(
                              iconBuilder!(option.$1),
                              size: 16,
                              color: scheme.onSurface.withValues(
                                alpha: option.$1 == selected ? 0.95 : 0.6,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            option.$2,
                            maxLines: 1,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(
                                  color: scheme.onSurface.withValues(
                                    alpha: option.$1 == selected ? 0.95 : 0.6,
                                  ),
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

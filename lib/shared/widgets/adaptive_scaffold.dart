import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import 'glass_scaffold.dart';
import 'glass_side_bar.dart';

/// Notebook workspace shell: wide three-pane layout on tablets/desktop and a
/// floating segmented mode pill over an IndexedStack on narrow phones.
class AdaptiveScaffold extends StatefulWidget {
  const AdaptiveScaffold({
    super.key,
    required this.title,
    required this.sourcesPane,
    required this.chatPane,
    required this.studioPane,
    this.actions = const [],
  });

  final String title;
  final Widget sourcesPane;
  final Widget chatPane;
  final Widget studioPane;
  final List<Widget> actions;

  @override
  State<AdaptiveScaffold> createState() => _AdaptiveScaffoldState();
}

class _AdaptiveScaffoldState extends State<AdaptiveScaffold> {
  int _index = 1;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        if (wide) {
          return GlassScaffold(
            title: widget.title,
            showBack: true,
            drawer: const GlassSideBar(),
            actions: widget.actions,
            body: Padding(
              padding: const EdgeInsets.only(top: 62),
              child: Row(
                children: [
                  SizedBox(width: 290, child: widget.sourcesPane),
                  VerticalDivider(
                    width: 1,
                    color: scheme.onSurface.withValues(alpha: 0.08),
                  ),
                  Expanded(child: widget.chatPane),
                  VerticalDivider(
                    width: 1,
                    color: scheme.onSurface.withValues(alpha: 0.08),
                  ),
                  SizedBox(width: 310, child: widget.studioPane),
                ],
              ),
            ),
          );
        }
        return GlassScaffold(
          title: widget.title,
          showBack: true,
          drawer: const GlassSideBar(),
          actions: widget.actions,
          floatingBottom: GlassSegmentedPill<int>(
            selected: _index,
            onSelected: (i) => setState(() => _index = i),
            iconBuilder: (i) => switch (i) {
              0 => Icons.description_outlined,
              1 => Icons.chat_bubble_outline,
              _ => Icons.auto_awesome_outlined,
            },
            options: [
              (0, l10n.sourcesTab),
              (1, l10n.chatTab),
              (2, l10n.studioTab),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.only(top: 62, bottom: 74),
            child: IndexedStack(
              index: _index,
              children: [widget.sourcesPane, widget.chatPane, widget.studioPane],
            ),
          ),
        );
      },
    );
  }
}

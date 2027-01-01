import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/generated/app_localizations.dart';
import '../../../shared/widgets/floating_glass_button.dart';
import '../../../shared/widgets/glass_scaffold.dart';
import '../../../shared/widgets/glass_side_bar.dart';
import '../../chat/application/chat_controller.dart';
import '../../chat/presentation/chat_pane.dart';

/// Mode A — General Assistant, default launch screen.
class AssistantPage extends ConsumerWidget {
  const AssistantPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return GlassScaffold(
      title: l10n.agentChat,
      drawer: const GlassSideBar(),
      actions: [
        FloatingGlassButton(
          icon: Icons.add_comment_outlined,
          tooltip: l10n.newChat,
          onPressed: () async {
            HapticFeedback.lightImpact();
            await ref
                .read(chatControllerProvider.notifier)
                .newGeneralSession();
          },
        ),
      ],
      body: const ChatPane(
        key: ValueKey('general_chat'),
      ),
    );
  }
}

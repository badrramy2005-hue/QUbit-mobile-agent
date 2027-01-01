import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/features/chat/domain/chat_entities.dart';
import 'package:qubit_agent/l10n/generated/app_localizations.dart';
import 'package:qubit_agent/shared/widgets/glass_markdown.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  testWidgets('renders markdown without raw asterisks or fences', (
    tester,
  ) async {
    const text =
        '## Cell biology\n\n'
        '**Mitochondria** produce energy [1].\n\n'
        '| Organelle | Role |\n'
        '| --- | --- |\n'
        '| Nucleus | DNA |\n\n'
        '```dart\n'
        'void main() {}\n'
        '```';
    await tester.pumpWidget(_wrap(const GlassMarkdown(text: text)));
    await tester.pumpAndSettle();

    expect(find.textContaining('**'), findsNothing);
    expect(find.textContaining('```'), findsNothing);
    expect(find.text('Cell biology'), findsOneWidget);
    expect(find.text('dart'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Wrap'), findsOneWidget);
    expect(find.text('Nucleus'), findsOneWidget);
    expect(find.text('DNA'), findsOneWidget);
  });

  testWidgets('renders Arabic RTL markdown and citation chip', (tester) async {
    const citation = CitationEntity(
      id: 'c1',
      messageId: 'm1',
      sourceId: 's1',
      chunkId: 'ch1',
      quoteSnippet: 'الخلايا تحتوي على نواة',
      orderIndex: 0,
    );
    await tester.pumpWidget(
      _wrap(
        GlassMarkdown(
          text: '# الخلية\n\nتحتوي الخلية على **نواة** [1].',
          citations: const [citation],
          onCitationTap: (_) {},
        ),
        locale: const Locale('ar'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('**'), findsNothing);
    expect(find.text('الخلية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

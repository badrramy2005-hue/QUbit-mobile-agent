import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/l10n/generated/app_localizations.dart';
import 'package:qubit_agent/shared/widgets/adaptive_scaffold.dart';
import 'package:qubit_agent/shared/widgets/glass_scaffold.dart';

Widget _app({
  Locale locale = const Locale('en'),
  required Widget Function() build,
}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: build(),
  );
}

Widget _scaffold() {
  return AdaptiveScaffold(
    title: 'Notebook',
    actions: [
      Builder(
        builder: (context) => IconButton(
          icon: const Icon(Icons.settings),
          onPressed: () {},
        ),
      ),
    ],
    sourcesPane: const SizedBox(child: Text('Sources pane')),
    chatPane: const SizedBox(child: Text('Chat pane')),
    studioPane: const SizedBox(child: Text('Studio pane')),
  );
}

void main() {
  testWidgets('narrow layout uses the floating segmented pill', (tester) async {
    tester.view.physicalSize = const Size(420, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(build: _scaffold));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(GlassSegmentedPill<int>), findsOneWidget);
    expect(find.byType(VerticalDivider), findsNothing);
  });

  testWidgets('wide layout renders the three-pane workspace', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(_app(build: _scaffold));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.byType(VerticalDivider), findsNWidgets(2));
    expect(find.text('Sources pane'), findsOneWidget);
    expect(find.text('Chat pane'), findsOneWidget);
    expect(find.text('Studio pane'), findsOneWidget);
  });

  testWidgets('Arabic locale applies RTL directionality', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      _app(locale: const Locale('ar'), build: _scaffold),
    );
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(Localizations.localeOf(context).languageCode, 'ar');
    expect(find.text('Notebook'), findsOneWidget);
  });
}

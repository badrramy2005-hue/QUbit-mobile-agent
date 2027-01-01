import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qubit_agent/app/app.dart';
import 'package:qubit_agent/app/di/providers.dart';
import 'package:qubit_agent/app/routing/app_router.dart';
import 'package:qubit_agent/core/database/app_database.dart';
import 'package:qubit_agent/l10n/generated/app_localizations.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('app launches on general chat', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const QubitApp(),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold).first);
    expect(find.text(AppLocalizations.of(context).agentChat), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('notebooks library shows localized empty state', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const QubitApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    container.read(routerProvider).go('/notebooks');
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold).first);
    expect(
      find.text(AppLocalizations.of(context).emptyNotebooks),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });

  testWidgets('creates a notebook from the library dialog', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const QubitApp(),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    container.read(routerProvider).go('/notebooks');
    await tester.pumpAndSettle();

    final context = tester.element(find.byType(Scaffold).first);
    final l10n = AppLocalizations.of(context);
    await tester.tap(find.widgetWithText(FilledButton, l10n.newNotebook));
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), 'Cell Biology');
    await tester.enterText(fields.at(1), 'Lecture notes');
    await tester.pump();
    await tester.tap(find.text(l10n.create));
    await tester.pumpAndSettle();

    expect(find.text('Cell Biology'), findsOneWidget);
    expect(find.text('Lecture notes'), findsOneWidget);
    expect(find.text(l10n.emptyNotebooks), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });
}

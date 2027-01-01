import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/di/providers.dart';
import 'core/database/app_database.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final database = AppDatabase(driftDatabase(name: 'qubit_agent'));
  final container = ProviderContainer(
    overrides: [databaseProvider.overrideWithValue(database)],
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const QubitApp()),
  );
}

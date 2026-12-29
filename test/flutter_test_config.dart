import 'dart:async';

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// Runs before the tests of every file.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // The opening screen loads the products, and most tests start after it.
  TestWidgetsFlutterBinding.ensureInitialized();
  await Catalog.shared();
  await testMain();
}

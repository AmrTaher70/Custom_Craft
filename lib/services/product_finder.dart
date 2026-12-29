import 'dart:typed_data';

import 'package:custom_craft/studio/catalog/catalog.dart';

/// Finds products that look like a photo. Nothing does this yet: it needs a
/// catalog on a server, so it stays an agreement until there is one.
abstract interface class ProductFinder {
  /// The best match comes first.
  Future<List<Product>> similarTo(Uint8List photo);
}

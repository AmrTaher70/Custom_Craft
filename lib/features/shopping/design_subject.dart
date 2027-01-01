import 'dart:typed_data';

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:flutter/painting.dart';

/// A finished design, as far as it is known, for what comes after designing.
class DesignSubject {
  const DesignSubject({required this.image, this.product, this.color});

  /// Its picture, with a see-through background.
  final Uint8List image;

  /// Null for old designs that are only a picture.
  final Product? product;

  /// Of the product.
  final Color? color;
}

import 'dart:typed_data';

import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/painting.dart';

/// A finished design, as far as it is known, for what comes after designing.
class DesignSubject {
  const DesignSubject({
    required this.image,
    this.product,
    this.color,
    this.name = 'Design',
    this.document,
    this.loadPhotos,
  });

  /// Its picture, with a see-through background.
  final Uint8List image;

  /// Null for old designs that are only a picture.
  final Product? product;

  /// Of the product.
  final Color? color;
  final String name;

  /// The editable design. Null when there is only a picture.
  final DesignDocument? document;

  /// Gets the photos of [document], by their files.
  final Future<Map<String, Uint8List>> Function()? loadPhotos;
}

import 'dart:typed_data';

import 'package:custom_craft/core/theme.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:flutter/material.dart';

/// The things that can be placed on a product, from bottom to top.
enum DesignLayer {
  shape('shape'),
  photo('photo'),
  icon('icon'),
  aiImage('AI picture'),
  text('text');

  const DesignLayer(this.label);

  final String label;
}

/// The design being edited: the product, its colour and its layers.
class DesignModel extends ChangeNotifier {
  DesignModel() {
    for (final position in _positions.values) {
      position.addListener(() => _hasChanges = true);
    }
  }

  bool _hasChanges = false;

  /// Starts as the first product that has the photos for it.
  late Product _product =
      Catalog.current.products.firstWhere((p) => p.photos != null);
  Product get product => _product;

  Color? _productColor;
  Color? get productColor => _productColor;

  final List<Color> _usedColors = [];
  List<Color> get usedColors => List.unmodifiable(_usedColors);

  String _text = '';
  Color _textColor = Colors.white;
  TextAlign _textAlign = TextAlign.center;
  String _font = 'Bitter';
  String get text => _text;
  Color get textColor => _textColor;
  TextAlign get textAlign => _textAlign;
  String get font => _font;

  String? _shape;
  Color _shapeColor = AppColors.primary;
  String? get shape => _shape;
  Color get shapeColor => _shapeColor;

  String? _icon;
  Color _iconColor = AppColors.primary;
  String? get icon => _icon;
  Color get iconColor => _iconColor;

  final List<Uint8List> _photos = [];
  Uint8List? _photo;
  List<Uint8List> get photos => List.unmodifiable(_photos);
  Uint8List? get photo => _photo;

  Uint8List? _aiImage;
  Uint8List? get aiImage => _aiImage;

  DesignLayer? _activeLayer;

  /// The layer that moves when the user drags on the product.
  DesignLayer? get activeLayer => _activeLayer;

  final Map<DesignLayer, TransformationController> _positions = {
    for (final layer in DesignLayer.values) layer: TransformationController(),
  };

  /// Where a layer sits on the product, and how large it is.
  TransformationController positionOf(DesignLayer layer) => _positions[layer]!;

  List<DesignLayer> get layers => [
        for (final layer in DesignLayer.values)
          if (_has(layer)) layer
      ];

  bool _has(DesignLayer layer) => switch (layer) {
        DesignLayer.shape => _shape != null,
        DesignLayer.photo => _photo != null,
        DesignLayer.icon => _icon != null,
        DesignLayer.aiImage => _aiImage != null,
        DesignLayer.text => _text.isNotEmpty,
      };

  /// Starts a new design. Choosing the same product again keeps the current one.
  void startWith(Product product) {
    if (product == _product) return;
    clear();
    _product = product;
    notifyListeners();
  }

  void clear() {
    _productColor = null;
    _usedColors.clear();
    _text = '';
    _textColor = Colors.white;
    _textAlign = TextAlign.center;
    _font = 'Bitter';
    _shape = null;
    _shapeColor = AppColors.primary;
    _icon = null;
    _iconColor = AppColors.primary;
    _photos.clear();
    _photo = null;
    _aiImage = null;
    _activeLayer = null;
    for (final position in _positions.values) {
      position.value = Matrix4.identity();
    }
    _hasChanges = false;
    notifyListeners();
  }

  /// Whether something would be lost with this design.
  bool get hasUnsavedWork =>
      _hasChanges && (_productColor != null || layers.isNotEmpty);

  void markSaved() {
    _hasChanges = false;
    notifyListeners();
  }

  void _changed() {
    _hasChanges = true;
    notifyListeners();
  }

  void setProductColor(Color color) {
    _productColor = color;
    if (!_usedColors.contains(color)) _usedColors.add(color);
    _changed();
  }

  void setText({
    required String text,
    required Color color,
    required TextAlign align,
    required String font,
  }) {
    _text = text.trim();
    _textColor = color;
    _textAlign = align;
    _font = font;
    _layerChanged(DesignLayer.text);
  }

  void setShape(String? shape) {
    _shape = shape;
    _layerChanged(DesignLayer.shape);
  }

  void setShapeColor(Color color) {
    _shapeColor = color;
    _changed();
  }

  void setIcon(String? icon) {
    _icon = icon;
    _layerChanged(DesignLayer.icon);
  }

  void setIconColor(Color color) {
    _iconColor = color;
    _changed();
  }

  void addPhoto(Uint8List photo) {
    _photos.add(photo);
    setPhoto(photo);
  }

  void setPhoto(Uint8List? photo) {
    _photo = photo;
    _layerChanged(DesignLayer.photo);
  }

  void setAiImage(Uint8List? image) {
    _aiImage = image;
    _layerChanged(DesignLayer.aiImage);
  }

  void selectLayer(DesignLayer layer) {
    _activeLayer = layer;
    notifyListeners();
  }

  void removeLayer(DesignLayer layer) {
    switch (layer) {
      case DesignLayer.shape:
        _shape = null;
      case DesignLayer.photo:
        _photo = null;
      case DesignLayer.icon:
        _icon = null;
      case DesignLayer.aiImage:
        _aiImage = null;
      case DesignLayer.text:
        _text = '';
    }
    _layerChanged(layer);
  }

  /// Makes a new layer the active one. A removed layer loses its position and
  /// hands over to the top remaining layer.
  void _layerChanged(DesignLayer layer) {
    if (_has(layer)) {
      _activeLayer = layer;
    } else {
      _positions[layer]!.value = Matrix4.identity();
      if (_activeLayer == layer) _activeLayer = layers.lastOrNull;
    }
    _changed();
  }

  @override
  void dispose() {
    for (final position in _positions.values) {
      position.dispose();
    }
    super.dispose();
  }
}

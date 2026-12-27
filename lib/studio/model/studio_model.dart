import 'package:crypto/crypto.dart';
import 'package:custom_craft/studio/catalog/catalog.dart';
import 'package:custom_craft/studio/model/design_document.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The 3D design being edited.
class StudioModel extends ChangeNotifier {
  DesignDocument? _design;

  /// Only read this after [start] or [open].
  DesignDocument get design => _design!;

  String? _selectedId;
  DesignElement? get selected =>
      _design?.elements.where((e) => e.id == _selectedId).firstOrNull;

  final Map<String, Uint8List> _images = {};
  bool _isSaved = false;
  int _lastId = 0;

  /// The photos of the design, by [ImageContent.file].
  Map<String, Uint8List> get images =>
      {for (final file in design.imageFiles) file: _images[file]!};

  Uint8List? image(String file) => _images[file];

  /// Starts a new design. Choosing the same product again keeps a design that
  /// was not saved yet.
  void start(StudioProduct product) {
    if (_design?.productId == product.id && !_isSaved) return;
    final now = DateTime.now();
    _images.clear();
    _selectedId = null;
    _isSaved = false;
    _design = DesignDocument(
      id: now.microsecondsSinceEpoch.toString(),
      name: product.name,
      createdAt: now,
      updatedAt: now,
      productId: product.id,
      modelVersion: product.modelVersion,
      color: product.colors.first,
      fabric: product.fabrics.first.id,
    );
    notifyListeners();
  }

  /// Continues a saved design.
  void open(DesignDocument design, Map<String, Uint8List> images) {
    _design = design;
    _images
      ..clear()
      ..addAll(images);
    _selectedId = null;
    _isSaved = true;
    notifyListeners();
  }

  /// Forgets everything, for whoever uses the app next.
  void clear() {
    _design = null;
    _images.clear();
    _selectedId = null;
    _isSaved = false;
  }

  void markSaved() => _isSaved = true;

  /// Keeps [bytes] for the design. The same picture is kept once.
  ImageContent addImage(Uint8List bytes) {
    final file = sha256.convert(bytes).toString();
    _images[file] = bytes;
    return ImageContent(file);
  }

  String _newId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    _lastId = now > _lastId ? now : _lastId + 1;
    return _lastId.toRadixString(36);
  }

  void add(ElementContent content, Anchor anchor, double width) {
    final element = DesignElement(
      id: _newId(),
      name: nameOf(content),
      content: content,
      anchor: anchor,
      width: width.clamp(DesignElement.minWidth, DesignElement.maxWidth),
    );
    _selectedId = element.id;
    _change(design.copyWith(elements: [...design.elements, element]));
  }

  static String nameOf(ElementContent content) => switch (content) {
        TextContent(:final text) => text.replaceAll('\n', ' '),
        ImageContent() => 'Photo',
        PictureContent(type: 'shape') => 'Shape',
        PictureContent() => 'Icon',
      };

  void select(String? id) {
    if (id == _selectedId) return;
    _selectedId = id;
    notifyListeners();
  }

  void update(DesignElement element) => _change(
        design.copyWith(
          elements: [
            for (final other in design.elements)
              if (other.id == element.id) element else other,
          ],
        ),
      );

  /// Puts a copy on top, a little to the side of the original.
  void duplicate(DesignElement element, Anchor anchor) {
    final copy = element.copyWith(id: _newId(), anchor: anchor);
    _selectedId = copy.id;
    _change(design.copyWith(elements: [...design.elements, copy]));
  }

  void remove(DesignElement element) {
    _change(
      design.copyWith(
        elements: [
          for (final other in design.elements)
            if (other.id != element.id) other,
        ],
      ),
    );
  }

  bool canMove(DesignElement element, int by) {
    final index = design.elements.indexWhere((e) => e.id == element.id) + by;
    return index >= 0 && index < design.elements.length;
  }

  /// Moves [element] up (1) or down (-1) in the stack.
  void moveLayer(DesignElement element, int by) {
    if (!canMove(element, by)) return;
    final elements = [...design.elements];
    final index = elements.indexWhere((e) => e.id == element.id);
    elements.insert(index + by, elements.removeAt(index));
    _change(design.copyWith(elements: elements));
  }

  void setColor(Color color) => _change(design.copyWith(color: color));

  void setFabric(String fabric) => _change(design.copyWith(fabric: fabric));

  void _change(DesignDocument design) {
    _design = design.copyWith(updatedAt: DateTime.now());
    _isSaved = false;
    notifyListeners();
  }
}

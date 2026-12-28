import 'dart:convert';

import 'package:custom_craft/studio/model/design_document.dart';

/// One state of the design, and in words what led to it.
class HistoryStep {
  const HistoryStep(this.label, this.design);

  final String label;
  final DesignDocument design;
}

/// The states of a design, to go back and forth between. They share all
/// elements that did not change, so they take little memory.
class History {
  static const maxSteps = 200;

  /// Changes of the same kind that follow each other this fast are one step,
  /// such as the colours that are passed on the way to the right one.
  static const _pause = Duration(milliseconds: 400);

  final List<HistoryStep> _steps = [];
  int _current = 0;
  bool _isHeld = false;
  bool _isOpen = false;
  DateTime _lastChange = DateTime(0);

  List<HistoryStep> get steps => List.unmodifiable(_steps);
  int get length => _steps.length;
  int get current => _current;
  bool get canUndo => _current > 0;
  bool get canRedo => _current < _steps.length - 1;

  /// While something is dragged, all changes are one step.
  set isHeld(bool value) {
    _isHeld = value;
    // Dragging something and putting it back is no change.
    if (_isOpen &&
        _current > 0 &&
        _isSame(_steps[_current - 1].design, _steps[_current].design)) {
      _steps.removeAt(_current--);
    }
    _isOpen = false;
  }

  void restart(DesignDocument design) {
    _steps
      ..clear()
      ..add(HistoryStep('Start', design));
    _current = 0;
    _isOpen = false;
  }

  void add(DesignDocument design) {
    final now = DateTime.now();
    final isQuick = now.difference(_lastChange) < _pause;
    _lastChange = now;
    if (_isOpen && _current > 0) {
      final latest = _steps[_current];
      final isMore = describeChange(latest.design, design) == latest.label;
      if (_isHeld || isQuick && isMore && _passesValues(latest.label)) {
        final before = _steps[_current - 1].design;
        _steps[_current] = HistoryStep(describeChange(before, design), design);
        return;
      }
    }
    final before = _steps[_current].design;
    if (_isSame(before, design)) return;
    _steps.removeRange(_current + 1, _steps.length);
    _steps.add(HistoryStep(describeChange(before, design), design));
    if (_steps.length > maxSteps) _steps.removeAt(0);
    _current = _steps.length - 1;
    _isOpen = true;
  }

  bool _passesValues(String label) =>
      label.startsWith('Color') || label.startsWith('Effects');

  DesignDocument goTo(int step) {
    _current = step;
    _isOpen = false;
    return _steps[step].design;
  }
}

/// Whether [a] and [b] look the same. The time of the last change is no part
/// of that.
bool _isSame(DesignDocument a, DesignDocument b) =>
    _isSameProduct(a, b) &&
    a.elements.length == b.elements.length &&
    a.elements.indexed.every((e) => _isSameElement(e.$2, b.elements[e.$1]));

bool _isSameProduct(DesignDocument a, DesignDocument b) =>
    a.style == b.style &&
    a.color == b.color &&
    a.fabric == b.fabric &&
    a.size == b.size;

bool _isSameElement(DesignElement a, DesignElement b) =>
    identical(a, b) ||
    _isSameAnchor(a.anchor, b.anchor) &&
        a.width == b.width &&
        a.opacity == b.opacity &&
        a.name == b.name &&
        a.visible == b.visible &&
        a.locked == b.locked &&
        a.print == b.print &&
        a.group == b.group &&
        _isSameEffects(a, b) &&
        _isSameContent(a, b);

bool _isSameAnchor(Anchor a, Anchor b) =>
    a.turn == b.turn && a.position.distanceTo(b.position) < 1e-6;

bool _isSameEffects(DesignElement a, DesignElement b) =>
    identical(a.effects, b.effects) ||
    jsonEncode(a.effects.toJson()) == jsonEncode(b.effects.toJson());

// Drawings can be long, so they are only looked through when they are not the
// very same.
bool _isSameContent(DesignElement a, DesignElement b) =>
    identical(a.content, b.content) ||
    a.content.type == b.content.type &&
        jsonEncode(a.content.toJson()) == jsonEncode(b.content.toJson());

/// Says in a few words how [after] differs from [before].
String describeChange(DesignDocument before, DesignDocument after) {
  if (before.style != after.style) return 'Product style';
  if (before.color != after.color) return 'Color of the product';
  if (before.fabric != after.fabric) return 'Fabric';
  if (before.size != after.size) return 'Size';

  final old = {for (final element in before.elements) element.id: element};
  final now = {for (final element in after.elements) element.id: element};
  String nameOf(List<DesignElement> elements) =>
      elements.length == 1 ? elements.single.name : '${elements.length} layers';

  final added = [
    for (final element in after.elements)
      if (!old.containsKey(element.id)) element,
  ];
  if (added.isNotEmpty) return 'Add ${nameOf(added)}';
  final gone = [
    for (final element in before.elements)
      if (!now.containsKey(element.id)) element,
  ];
  if (gone.isNotEmpty) return 'Delete ${nameOf(gone)}';

  final changed = [
    for (final element in after.elements)
      if (!_isSameElement(old[element.id]!, element)) element,
  ];
  if (changed.isEmpty) return 'Order of layers';
  final (a, b) = (old[changed.first.id]!, changed.first);
  return '${_verb(a, b)} ${nameOf(changed)}';
}

String _verb(DesignElement a, DesignElement b) {
  if (a.group != b.group) return b.group == null ? 'Ungroup' : 'Group';
  if (a.visible != b.visible) return b.visible ? 'Show' : 'Hide';
  if (a.locked != b.locked) return b.locked ? 'Lock' : 'Unlock';
  if (!_isSameContent(a, b)) {
    return switch ((a.content, b.content)) {
      (
        PictureContent(asset: final before),
        PictureContent(asset: final after),
      )
          when before == after =>
        'Color of',
      _ => 'Edit',
    };
  }
  if (!_isSameEffects(a, b)) return 'Effects of';
  if (a.opacity != b.opacity) return 'Opacity of';
  if (a.print != b.print) return 'Print of';
  if (a.anchor.position.distanceTo(b.anchor.position) >= 1e-6) return 'Move';
  if (a.width != b.width) return 'Resize';
  if (a.anchor.turn != b.anchor.turn) return 'Turn';
  if (a.name != b.name) return 'Rename';
  return 'Change';
}

import 'package:flutter/material.dart';

/// Asks for a name. Null when it was cancelled or left empty.
Future<String?> askName(
  BuildContext context, {
  required String title,
  required String action,
  String name = '',
}) async {
  final answer = await showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(title: title, action: action, name: name),
  );
  final trimmed = answer?.trim() ?? '';
  return trimmed.isEmpty ? null : trimmed;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.action,
    required this.name,
  });

  final String title;
  final String action;
  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  // Everything is selected, so typing replaces the old name.
  late final _name = TextEditingController.fromValue(
    TextEditingValue(
      text: widget.name,
      selection: TextSelection(baseOffset: 0, extentOffset: widget.name.length),
    ),
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _name,
          autofocus: true,
          maxLength: 40,
          onSubmitted: (name) => Navigator.pop(context, name),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _name.text),
            child: Text(widget.action),
          ),
        ],
      );
}

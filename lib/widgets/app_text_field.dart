import 'package:custom_craft/core/theme.dart';
import 'package:flutter/material.dart';

/// A form field in the app's style. Password fields get a show/hide button.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.validator,
    this.icon,
    this.isPassword = false,
    this.keyboardType,
    this.maxLines = 1,
    this.help,
    this.autofillHints,
    this.onSubmitted,
  });

  final String label;
  final TextEditingController controller;
  final String? Function(String?)? validator;
  final IconData? icon;
  final bool isPassword;
  final TextInputType? keyboardType;
  final int maxLines;

  /// What the field accepts, shown under it.
  final String? help;
  final Iterable<String>? autofillHints;

  /// Runs on the "done" key. Without it, the key goes to the next field.
  final VoidCallback? onSubmitted;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _isHidden = true;

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color),
      );

  Widget? get _suffix {
    if (widget.isPassword) {
      return IconButton(
        tooltip: _isHidden ? 'Show password' : 'Hide password',
        onPressed: () => setState(() => _isHidden = !_isHidden),
        icon: Icon(
          _isHidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
      );
    }
    return widget.icon == null ? null : Icon(widget.icon);
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      validator: widget.validator,
      obscureText: widget.isPassword && _isHidden,
      keyboardType: widget.keyboardType,
      maxLines: widget.maxLines,
      autofillHints: widget.autofillHints,
      textInputAction: widget.maxLines > 1
          ? null
          : widget.onSubmitted == null
              ? TextInputAction.next
              : TextInputAction.done,
      onFieldSubmitted:
          widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
      style: const TextStyle(color: AppColors.icon),
      decoration: InputDecoration(
        labelText: widget.label,
        alignLabelWithHint: true,
        labelStyle: const TextStyle(color: AppColors.mutedText),
        floatingLabelStyle: const TextStyle(color: AppColors.primary),
        helperText: widget.help,
        helperMaxLines: 3,
        errorMaxLines: 3,
        filled: true,
        fillColor: AppColors.field,
        border: _border(AppColors.divider),
        enabledBorder: _border(AppColors.divider),
        focusedBorder: _border(AppColors.primary),
        suffixIcon: _suffix,
        suffixIconColor: AppColors.mutedText,
      ),
    );
  }
}

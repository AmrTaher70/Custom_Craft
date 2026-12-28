/// Form checks. Each returns an error message, or null when the value is fine.
abstract final class Validators {
  static String? Function(String?) required(String name) =>
      (value) => (value ?? '').trim().isEmpty ? '$name is required' : null;

  static String? email(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Email is required';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)) {
      return 'Invalid email format';
    }
    return null;
  }

  static const passwordRule =
      'A capital letter, a number and a special character';

  static String? newPassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Password is required';
    if (!text.contains(RegExp('[A-Z]'))) {
      return 'Password must contain at least one capital letter';
    }
    if (!text.contains(RegExp(r'[^A-Za-z0-9\s]'))) {
      return 'Password must contain at least one special character';
    }
    if (!text.contains(RegExp('[0-9]'))) {
      return 'Password must contain at least one number';
    }
    return null;
  }

  static String? Function(String?) matches(String Function() password) =>
      (value) {
        if ((value ?? '').isEmpty) return 'Confirm your password';
        return value == password() ? null : 'Passwords do not match';
      };
}

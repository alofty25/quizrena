class AuthValidators {
  static String? validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email';
    }

    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Please enter a valid email';
    }

    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your password';
    }

    if (value.length < 6) {
      return 'Password must at least be 6 characters';
    }

    return null;
  }

  static String? validateNickname(String? value) {
    final nickname = value?.trim() ?? '';

    if (nickname.isEmpty) {
      return 'Please enter a nickname';
    }

    if (nickname.length > 15 || nickname.length < 3) {
      return 'Nickame should be between 3 and 15 characters';
    }

    if (!RegExp(r'^[A-Za-z0-9_]+$').hasMatch(nickname)) {
      return 'Use English letters, numbers, and underscores only';
    }

    return null;
  }
}

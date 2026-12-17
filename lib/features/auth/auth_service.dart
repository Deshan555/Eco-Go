import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where logging in and creating an account will reach the council's server.
/// Replace [DemoAuthService] with a real implementation; the screens only know this interface.
abstract class AuthService {
  /// Returns true when the number and password are accepted.
  Future<bool> signIn({required String mobile, required String password});

  /// Returns true when the account was created.
  Future<bool> signUp({
    required String name,
    required String mobile,
    required String nic,
    required String email,
    required String password,
  });
}

/// No server yet: accepts anything that passed the form's checks. Nothing is sent or stored here,
/// and the password is never kept.
class DemoAuthService implements AuthService {
  const DemoAuthService();
  static const _wait = Duration(milliseconds: 500);

  @override
  Future<bool> signIn({required String mobile, required String password}) => Future.delayed(_wait, () => true);

  @override
  Future<bool> signUp({
    required String name,
    required String mobile,
    required String nic,
    required String email,
    required String password,
  }) => Future.delayed(_wait, () => true);
}

final authServiceProvider = Provider<AuthService>((ref) => const DemoAuthService());

/// A Sri Lankan mobile number as its nine digits after +94 (7x xxx xxxx), or null when it isn't one.
/// Accepts "0771234567", "771234567", "+94 77 123 4567".
String? normaliseMobile(String input) {
  var d = input.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('94') && d.length == 11) d = d.substring(2);
  if (d.startsWith('0') && d.length == 10) d = d.substring(1);
  return RegExp(r'^7\d{8}$').hasMatch(d) ? d : null;
}

/// "+94 77 123 4567" from the nine digits.
String formatMobile(String nine) => '+94 ${nine.substring(0, 2)} ${nine.substring(2, 5)} ${nine.substring(5)}';

/// Old NICs are nine digits and V or X; new ones are twelve digits.
bool validNic(String input) => RegExp(r'^(\d{9}[VvXx]|\d{12})$').hasMatch(input.trim());

bool validEmail(String input) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(input.trim());

const minPasswordLength = 8;

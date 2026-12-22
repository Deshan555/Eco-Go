import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/stores/stores.dart' show profileProvider;

/// What the council's server says about a mobile number and the code typed for it.
enum CodeResult {
  wrong, // not the code that was sent, or it is too old
  existing, // the number has an account: signed in
  newNumber, // the number is confirmed, and has no account yet: account set-up follows
}

/// Where signing in and creating an account will reach the council's server.
/// Replace [DemoAuthService] with a real implementation; the screens only know this interface.
/// Numbers are the nine digits after +94, as [normaliseMobile] returns them.
abstract class AuthService {
  /// Texts a [codeLength]-digit code to the number. Returns true when it was sent.
  Future<bool> sendCode({required String mobile});

  Future<CodeResult> verifyCode({required String mobile, required String code});

  /// Creates the account of a number that [verifyCode] confirmed, once the terms are agreed to.
  /// Returns true when it was created.
  Future<bool> signUp({
    required String mobile,
    required String firstName,
    required String lastName,
    required String email, // empty when not given
    required String locale,
  });
}

/// No server yet: no message is sent, and the code is always [code], which the code screen shows.
/// The only account it knows is the profile saved on this phone.
class DemoAuthService implements AuthService {
  const DemoAuthService(this._savedPhone);
  final String Function() _savedPhone;

  static const code = '123456';
  static const _wait = Duration(milliseconds: 500);

  @override
  Future<bool> sendCode({required String mobile}) => Future.delayed(_wait, () => true);

  @override
  Future<CodeResult> verifyCode({required String mobile, required String code}) => Future.delayed(
    _wait,
    () => code != DemoAuthService.code
        ? CodeResult.wrong
        : normaliseMobile(_savedPhone()) == mobile
        ? CodeResult.existing
        : CodeResult.newNumber,
  );

  @override
  Future<bool> signUp({
    required String mobile,
    required String firstName,
    required String lastName,
    required String email,
    required String locale,
  }) => Future.delayed(_wait, () => true);
}

final authServiceProvider = Provider<AuthService>((ref) => DemoAuthService(() => ref.read(profileProvider).phone));

const codeLength = 6;

/// How long before another code can be asked for.
const resendAfter = Duration(seconds: 30);

/// A sign-in or sign-up in progress: the number, whether its code was right, and the sign-up details.
/// Kept in memory only: closing the app half way starts again from the mobile number.
class SignupDraft {
  const SignupDraft({this.mobile, this.verified = false, this.firstName = '', this.lastName = '', this.email = ''});
  final String? mobile;
  final bool verified;
  final String firstName, lastName, email;

  /// The sign-up form was filled in.
  bool get hasDetails => firstName.isNotEmpty;
}

class SignupStore extends Notifier<SignupDraft> {
  @override
  SignupDraft build() => const SignupDraft();

  /// Sign in: a code was sent to [mobile].
  void start(String mobile) => state = SignupDraft(mobile: mobile);

  /// Sign up: the form is filled in. The number stays confirmed only while it is the same one.
  void setDetails({
    required String mobile,
    required String firstName,
    required String lastName,
    required String email,
  }) => state = SignupDraft(
    mobile: mobile,
    verified: state.verified && state.mobile == mobile,
    firstName: firstName,
    lastName: lastName,
    email: email,
  );

  /// The code was right, and the number is new.
  void verified() => state = SignupDraft(
    mobile: state.mobile,
    verified: true,
    firstName: state.firstName,
    lastName: state.lastName,
    email: state.email,
  );

  void clear() => state = const SignupDraft();
}

final signupProvider = NotifierProvider<SignupStore, SignupDraft>(SignupStore.new);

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

bool validEmail(String input) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(input.trim());

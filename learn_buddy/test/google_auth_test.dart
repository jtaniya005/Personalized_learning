import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:learn_buddy_app/services/auth_service.dart';

class _CancelledGoogleSignIn extends Fake implements GoogleSignIn {
  @override
  Future<GoogleSignInAccount?> signIn() async => null;
}

class _MissingClientIdGoogleSignIn extends Fake implements GoogleSignIn {
  @override
  Future<GoogleSignInAccount?> signIn() async {
    throw AssertionError(
      'ClientID not set. Either set it on a <meta name="google-signin-client_id" content="CLIENT_ID" /> tag, or pass clientId when initializing GoogleSignIn',
    );
  }
}

class _FakeGoogleAuth extends Fake implements GoogleSignInAuthentication {
  @override
  final String? idToken;
  @override
  final String? accessToken;

  _FakeGoogleAuth({this.idToken, this.accessToken});
}

class _FakeGoogleAccount extends Fake implements GoogleSignInAccount {
  final GoogleSignInAuthentication _auth;
  _FakeGoogleAccount(this._auth);

  @override
  Future<GoogleSignInAuthentication> get authentication async => _auth;
}

class _NoTokenGoogleSignIn extends Fake implements GoogleSignIn {
  @override
  Future<GoogleSignInAccount?> signIn() async =>
      _FakeGoogleAccount(_FakeGoogleAuth(idToken: null, accessToken: null));
}

void main() {
  test('signInWithGoogle returns cancelled=true when user dismisses picker', () async {
    final res = await AuthService.signInWithGoogle(
      googleSignInOverride: _CancelledGoogleSignIn(),
    );
    expect(res['success'], isFalse);
    expect(res['cancelled'], isTrue);
  });

  test('signInWithGoogle formats missing Web Client ID AssertionError cleanly', () async {
    final res = await AuthService.signInWithGoogle(
      googleSignInOverride: _MissingClientIdGoogleSignIn(),
    );
    expect(res['success'], isFalse);
    expect(res['cancelled'], isNot(isTrue));
    expect(
      res['message'].toString(),
      contains('GOOGLE_SERVER_CLIENT_ID'),
    );
    expect(res['message'].toString(), isNot(contains('file:///')));
  });

  test('signInWithGoogle reports missing token clearly', () async {
    final res = await AuthService.signInWithGoogle(
      googleSignInOverride: _NoTokenGoogleSignIn(),
    );
    expect(res['success'], isFalse);
    expect(res['message'].toString(), contains('ID token'));
  });
}

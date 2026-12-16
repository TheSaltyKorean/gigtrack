import 'package:google_sign_in/google_sign_in.dart';

/// Google sign-in limited to the `drive.appdata` scope: the app can reach its
/// own hidden folder and nothing else in the user's Drive.
abstract class DriveAuth {
  /// False when this build has no OAuth client (forks, CI): sync stays off.
  bool get configured;

  /// Interactive sign-in and consent. Call from a button press.
  Future<void> signIn();

  /// A fresh access token for the signed-in account; throws if signed out.
  Future<String> accessToken();

  Future<void> signOut();
}

class GoogleDriveAuth implements DriveAuth {
  GoogleDriveAuth();

  static const scope = 'https://www.googleapis.com/auth/drive.appdata';

  /// The OAuth *web* client ID, passed at build time with
  /// `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`. Never committed.
  static const serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  Future<void>? _init;

  @override
  bool get configured => serverClientId.isNotEmpty;

  Future<GoogleSignIn> _signIn() async {
    final g = GoogleSignIn.instance;
    await (_init ??= g.initialize(serverClientId: serverClientId));
    return g;
  }

  @override
  Future<void> signIn() async {
    final g = await _signIn();
    final account = await g.authenticate(scopeHint: [scope]);
    await account.authorizationClient.authorizeScopes([scope]);
  }

  @override
  Future<String> accessToken() async {
    final g = await _signIn();
    final account = await g.attemptLightweightAuthentication();
    if (account == null) throw StateError('Signed out of Google.');
    final auth = await account.authorizationClient.authorizationForScopes([
      scope,
    ]);
    if (auth == null) throw StateError('Drive access was not granted.');
    return auth.accessToken;
  }

  @override
  Future<void> signOut() async => (await _signIn()).signOut();
}

import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;
import 'package:virtus_app/models/auth_user.dart';
import 'package:virtus_app/repositories/auth_repository.dart';

class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository({GoTrueClient? auth})
    : _auth = auth ?? Supabase.instance.client.auth;

  final GoTrueClient _auth;

  @override
  bool get isConfigured => true;

  @override
  AuthUser? get currentUser => _toAppUser(_auth.currentUser);

  @override
  Stream<AuthUser?> authStateChanges() {
    return _auth.onAuthStateChange.map(
      (state) => _toAppUser(state.session?.user),
    );
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    try {
      await _auth.signUp(email: email, password: password);
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithPassword(email: email, password: password);
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    }
  }

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _auth.resetPasswordForEmail(email.trim());
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'delete-account',
      );
      if (response.status != 200) {
        throw const AuthFailure('Could not delete your account. Try again.');
      }
    } on AuthFailure {
      rethrow;
    } catch (error) {
      throw AuthFailure(authErrorMessage(error));
    }
  }

  AuthUser? _toAppUser(User? user) {
    if (user == null) return null;
    return AuthUser(id: user.id, email: user.email);
  }
}

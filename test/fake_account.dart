import 'package:pawfolio/repositories/account_repository.dart';

/// Records what is asked of the account, or fails with [error].
class FakeAccount implements AccountRepository {
  FakeAccount({this.error});

  Object? error;

  @override
  String? googleFirstName;

  @override
  bool hasPassword = true;

  final calls = <String>[];

  Future<void> _record(String call) async {
    calls.add(call);
    if (error case final error?) throw error;
  }

  @override
  Future<void> setFirstName(String firstName) => _record('prénom $firstName');

  @override
  Future<void> finishOnboarding() => _record('accueil terminé');

  @override
  Future<void> setPassword(String password) => _record('mot de passe $password');

  @override
  Future<void> signOut() => _record('déconnexion');

  @override
  Future<void> delete() => _record('suppression');
}

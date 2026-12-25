import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../error_message.dart';
import '../problems.dart';
import '../repositories/problem_reports_repository.dart';
import 'app_version_provider.dart';

final problemReportsRepositoryProvider = Provider(
  (ref) => ProblemReportsRepository(Supabase.instance.client),
);

const _prefsKey = 'sends_problems';

/// Whether the app may tell by itself what goes wrong. The user can refuse.
class SendsProblemsNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(_prefsKey) ?? true;

  Future<void> change(bool allowed) async {
    state = AsyncData(allowed);
    await (await SharedPreferences.getInstance()).setBool(_prefsKey, allowed);
  }
}

final sendsProblemsProvider = AsyncNotifierProvider<SendsProblemsNotifier, bool>(
  SendsProblemsNotifier.new,
);

/// Notes what goes wrong while the app is open, and tells whoever looks after it: a crash
/// on someone else's phone would go unnoticed.
class ProblemRecorder {
  ProblemRecorder(this._ref);

  final Ref _ref;

  /// Past that, more of them say nothing new.
  static const _mostSent = 5;
  static const _mostNoted = 20;

  /// How many go with a message of the user.
  static const _latest = 3;

  final _noted = <String>{};

  /// The last things that went wrong. Null when nothing did.
  String? get latest => _noted.isEmpty
      ? null
      : _noted.skip(_noted.length > _latest ? _noted.length - _latest : 0).join('\n\n');

  Future<void> record(Object error, [StackTrace? stack]) async {
    // Nothing to fix in the app.
    if (isUnreachable(error)) return;
    // The same one comes back each time its page is drawn.
    if (_noted.length >= _mostNoted || !_noted.add(describeProblem(error, stack))) return;
    final problem = _noted.last;
    if (_noted.length > _mostSent) return;
    try {
      final reports = _ref.read(problemReportsRepositoryProvider);
      if (!reports.canSend || !await _ref.read(sendsProblemsProvider.future)) return;
      await reports.send(
        details: problem,
        version: await _ref.read(appVersionProvider.future),
        platform: platformLabel,
      );
    } catch (failure) {
      debugPrint('Could not report a problem: $failure');
    }
  }

  /// What the user has to say, with the last things that went wrong.
  Future<void> tell(String message) async => _ref
      .read(problemReportsRepositoryProvider)
      .send(
        message: message,
        details: latest,
        version: await _ref.read(appVersionProvider.future),
        platform: platformLabel,
      );
}

final problemRecorderProvider = Provider(ProblemRecorder.new);

/// From now on, [recorder] hears of every error, those of the framework and those the app
/// has no words for.
void recordProblems(ProblemRecorder recorder) {
  onUnexpectedError = recorder.record;
  final present = FlutterError.onError;
  FlutterError.onError = (details) {
    present?.call(details);
    // Of no consequence, such as a picture that can't be loaded.
    if (!details.silent) recorder.record(details.exception, details.stack);
  };
}

import 'package:pawfolio/repositories/problem_reports_repository.dart';

typedef ProblemReport = ({String? message, String? details, String version, String platform});

/// Keeps what is sent.
class FakeProblemReports implements ProblemReportsRepository {
  final sent = <ProblemReport>[];

  Object? failure;

  @override
  bool canSend = true;

  @override
  Future<void> send({
    String? message,
    String? details,
    required String version,
    required String platform,
  }) async {
    if (failure case final failure?) throw failure;
    sent.add((message: message, details: details, version: version, platform: platform));
  }
}

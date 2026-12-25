import 'dart:io' show FileSystemException;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:pawfolio/error_message.dart';
import 'package:pawfolio/problems.dart';
import 'package:pawfolio/providers/app_version_provider.dart';
import 'package:pawfolio/providers/problems_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, StorageException;

import 'fake_problem_reports.dart';

void main() {
  group('a problem is described', () {
    test('with where it happened', () {
      final problem = describeProblem(
        StateError('No element'),
        StackTrace.fromString(
          '#0      List.first (dart:core)\n'
          '#1      PetTiles.build (package:pawfolio/screens/pet_detail/widgets/pet_tiles.dart:40:5)',
        ),
      );
      expect(problem, startsWith('StateError: Bad state: No element\n#0'));
      expect(problem, contains('pet_tiles.dart:40:5'));
    });

    test('in a browser too, whatever the address of the page', () {
      final problem = describeProblem(
        StateError('No element'),
        StackTrace.fromString('main.dart.js 12:34 a\nhttps://camille.example/x/main.dart.js 56:78 b'),
      );
      expect(problem, endsWith('main.dart.js 12:34 a\nmain.dart.js 56:78 b'));
    });

    test('without what the user wrote', () {
      String of(Object error) => describeProblem(error, StackTrace.empty);

      expect(
        of(
          const PostgrestException(
            message: 'new row violates check constraint "pets_name_check"',
            code: '23514',
            details: 'Failing row contains (Rex, Poulet).',
            hint: 'Rex',
          ),
        ),
        'PostgrestException 23514: new row violates check constraint "pets_name_check"',
      );
      expect(
        of(
          const PostgrestException(
            message: 'invalid input syntax for type numeric: "Rex"',
            code: '22P02',
          ),
        ),
        'PostgrestException 22P02: invalid input syntax for type numeric',
      );
      expect(
        of(const StorageException('Object not found', statusCode: '404')),
        'StorageException 404: Object not found',
      );
      expect(
        of(const FormatException('Invalid date format', 'Rex est né hier')),
        'FormatException: Invalid date format',
      );
      expect(of(ArgumentError.value('Rex', 'name', 'Too short')), 'ArgumentError name: Too short');
      expect(
        of(PlatformException(code: 'photo_access_denied', message: 'No access', details: 'Rex')),
        'PlatformException photo_access_denied: No access',
      );
      expect(
        of(
          const FileSystemException('Cannot open file', '/data/user/0/app/Radio de Rex.jpg'),
        ),
        "FileSystemException: FileSystemException: Cannot open file, path = [fichier]",
      );
      expect(
        of(Exception('GET https://example.com/u1/Rex.jpg?token=abc for camille@example.com')),
        '_Exception: Exception: GET https://example.com for [adresse]',
      );
      expect(of(Exception('Missing /data/user/0/Rex.jpg')), endsWith('Missing [fichier]'));
    });

    test('in a few lines', () {
      final problem = describeProblem(
        Exception('x' * 5000),
        StackTrace.fromString([for (var i = 0; i < 200; i++) '#$i call'].join('\n')),
      );
      expect(problem.length, lessThanOrEqualTo(2500));
    });
  });

  group('the recorder', () {
    late FakeProblemReports reports;
    late ProblemRecorder recorder;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      reports = FakeProblemReports();
      final container = ProviderContainer(
        overrides: [
          problemReportsRepositoryProvider.overrideWithValue(reports),
          appVersionProvider.overrideWith((ref) async => '1.6.0'),
        ],
      );
      addTearDown(container.dispose);
      recorder = container.read(problemRecorderProvider);
    });

    test('tells what goes wrong, once', () async {
      await recorder.record(StateError('first'), StackTrace.empty);
      await recorder.record(StateError('first'), StackTrace.empty);
      expect(reports.sent.single, (
        message: null,
        details: 'StateError: Bad state: first',
        version: '1.6.0',
        platform: 'android',
      ));
    });

    test('says nothing of a server out of reach', () async {
      await recorder.record(ClientException('down'));
      expect(reports.sent, isEmpty);
      expect(recorder.latest, isNull);
    });

    test('stops after a few, but the last ones go with a message', () async {
      for (var i = 1; i <= 8; i++) {
        await recorder.record(StateError('$i'), StackTrace.empty);
      }
      expect(reports.sent, hasLength(5));

      await recorder.tell('Plus rien ne marche');
      expect(reports.sent.last.message, 'Plus rien ne marche');
      expect(
        reports.sent.last.details,
        'StateError: Bad state: 6\n\nStateError: Bad state: 7\n\nStateError: Bad state: 8',
      );
    });

    test('sends nothing by itself once refused, nor without an account', () async {
      SharedPreferences.setMockInitialValues({'sends_problems': false});
      await recorder.record(StateError('refused'));
      expect(reports.sent, isEmpty);

      reports.canSend = false;
      await recorder.record(StateError('signed out'));
      expect(reports.sent, isEmpty);
    });

    test('fails quietly by itself, but not with a message', () async {
      reports.failure = ClientException('down');
      await recorder.record(StateError('lost'));
      await expectLater(recorder.tell('Bonjour'), throwsA(isA<ClientException>()));
    });

    test('hears of the errors of the framework, and of those without words', () async {
      final before = FlutterError.onError;
      final shown = <Object>[];
      FlutterError.onError = (details) => shown.add(details.exception);
      addTearDown(() {
        FlutterError.onError = before;
        onUnexpectedError = null;
      });
      recordProblems(recorder);

      FlutterError.reportError(FlutterErrorDetails(exception: StateError('drawing')));
      FlutterError.reportError(
        FlutterErrorDetails(exception: StateError('a picture'), silent: true),
      );
      expect(errorMessage(StateError('saving')), 'Une erreur est survenue, réessaie.');
      errorMessage(ClientException('down'));
      await pumpEventQueue();

      expect(shown, hasLength(2));
      expect(reports.sent.map((report) => report.details!.split('\n').first), [
        'StateError: Bad state: drawing',
        'StateError: Bad state: saving',
      ]);
    });
  });
}

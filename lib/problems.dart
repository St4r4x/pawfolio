import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, StorageException;

/// Enough to find the line at fault.
const _maxCalls = 20;
const _maxLength = 2500;

/// What to know about [error] to fix it, without what the user wrote: an error can quote
/// the value it refused, or the name of a file.
String describeProblem(Object error, [StackTrace? stack]) {
  final what = switch (error) {
    // The values are in its details, except when they are of the wrong type.
    PostgrestException(:final code, :final message) =>
      'PostgrestException $code: '
          '${(code?.startsWith('22') ?? false) ? message.split(':').first : message}',
    StorageException(:final statusCode, :final message) => 'StorageException $statusCode: $message',
    PlatformException(:final code, :final message) => 'PlatformException $code: $message',
    FormatException(:final message) => 'FormatException: $message',
    RangeError() => '$error',
    ArgumentError(:final name, :final message) => 'ArgumentError $name: $message',
    _ => '${error.runtimeType}: $error',
  };
  final calls = '${stack ?? (error is Error ? error.stackTrace : null) ?? ''}'
      .trim()
      .split('\n')
      .take(_maxCalls)
      // In a browser, the code comes from the address of the page.
      .map((call) => call.trim().replaceAll(RegExp(r'https?://\S*/'), ''))
      .join('\n');
  final problem = '${_withoutNames(what)}\n$calls'.trim();
  return problem.length > _maxLength ? problem.substring(0, _maxLength) : problem;
}

String _withoutNames(String text) => text
    .replaceAllMapped(RegExp(r'(https?://[^/\s]+)\S*'), (match) => match[1]!)
    .replaceAll(RegExp(r'[^\s@]+@[^\s@]+\.\w+'), '[adresse]')
    // Quoted first: the name of a file can have spaces.
    .replaceAll(RegExp(r"'[^'\n]*/[^'\n]*'"), '[fichier]')
    .replaceAll(RegExp(r'(?<![\w:/])(/[^\s/]+){2,}'), '[fichier]');

/// "android", or "web, iOS" in a browser.
String get platformLabel =>
    kIsWeb ? 'web, ${defaultTargetPlatform.name}' : defaultTargetPlatform.name;

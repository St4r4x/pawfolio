import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells what time it is. The reference pictures of the home screen set it:
/// they show the date.
///
/// Another one each time it is invalidated, for what shows a date to be drawn again:
/// `DateTime.now` itself would always be the same.
final clockProvider = Provider<DateTime Function()>((ref) => () => DateTime.now());

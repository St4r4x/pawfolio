import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tells what time it is. The reference pictures of the home screen set it:
/// they show the date.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'load_error.dart';

/// A list that comes from the server: a spinner while it loads, a message with
/// a retry when it fails, [empty] when there is nothing, [builder] otherwise.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    required this.value,
    required this.onRetry,
    required this.empty,
    required this.builder,
    super.key,
  });

  final AsyncValue<List<T>> value;
  final VoidCallback onRetry;
  final Widget empty;
  final Widget Function(List<T> items) builder;

  @override
  Widget build(BuildContext context) => value.when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, _) => LoadError(error: error, onRetry: onRetry),
    data: (items) => items.isEmpty ? empty : builder(items),
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'load_error.dart';
import 'skeleton.dart';

/// A list that comes from the server: its outline while it loads, a message
/// with a retry when it fails, [empty] when there is nothing, [builder]
/// otherwise.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    required this.value,
    required this.onRetry,
    required this.empty,
    required this.builder,
    this.loading,
    super.key,
  });

  final AsyncValue<List<T>> value;
  final VoidCallback onRetry;
  final Widget empty;
  final Widget Function(List<T> items) builder;

  /// Defaults to the outline of a page of records.
  final Widget? loading;

  @override
  Widget build(BuildContext context) => value.when(
    loading: () =>
        loading ??
        const SkeletonPage(),
    error: (error, _) => LoadError(error: error, onRetry: onRetry),
    data: (items) => items.isEmpty ? _Pullable(child: empty) : builder(items),
  );
}

/// A page without anything to scroll, that can still be pulled down to be refreshed: someone
/// else in the household may have added the first record.
class _Pullable extends StatelessWidget {
  const _Pullable({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) => SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(height: constraints.maxHeight, child: child),
    ),
  );
}

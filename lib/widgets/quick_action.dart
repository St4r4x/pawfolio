import 'package:flutter/widgets.dart';

/// Something to do right away, from a line slid sideways or held down. It is always a
/// button somewhere else too: not everyone finds gestures, nor can make them.
class QuickAction {
  const QuickAction(this.icon, this.label, VoidCallback this._start, {this.destructive = false})
    : clear = null;

  /// One that takes the line it is about off its list.
  const QuickAction.clearing(
    this.icon,
    this.label,
    Future<bool> Function() this.clear, {
    this.destructive = false,
  }) : _start = null;

  final IconData icon;
  final String label;

  /// Whether something is lost, which its color says.
  final bool destructive;

  final VoidCallback? _start;

  /// Returns whether the line is on its way out. When it isn't, the user was told why.
  final Future<bool> Function()? clear;

  void run() => (_start ?? clear!)();
}

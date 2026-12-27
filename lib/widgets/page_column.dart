import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Keeps a page readable on a computer: beyond [maxWidth], it stays in the middle. Lines
/// would otherwise go from one edge of the window to the other, their buttons far from what
/// they are about.
class PageColumn extends StatelessWidget {
  const PageColumn({required this.child, super.key});

  /// As wide as the forms, which open over it.
  static const maxWidth = 640.0;

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: _Column(child: child),
  );
}

class _Column extends SingleChildRenderObjectWidget {
  const _Column({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderColumn();
}

class _RenderColumn extends RenderShiftedBox {
  _RenderColumn() : super(null);

  @override
  void performLayout() {
    size = constraints.biggest;
    final width = min(size.width, PageColumn.maxWidth);
    child!.layout(BoxConstraints.tightFor(width: width, height: size.height));
    (child!.parentData! as BoxParentData).offset = Offset((size.width - width) / 2, 0);
  }

  /// What is done on either side counts as done on the closest edge of the page: turning the
  /// wheel scrolls it from anywhere in the window. Nothing can be tapped that close to it.
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final left = (child!.parentData! as BoxParentData).offset.dx;
    return super.hitTestChildren(
      result,
      position: Offset(
        position.dx.clamp(left + 1, left + child!.size.width - 1),
        position.dy,
      ),
    );
  }
}

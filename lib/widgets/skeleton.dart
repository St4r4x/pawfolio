import 'package:flutter/material.dart';

import 'record_tile.dart';

/// The grey shape of something still loading.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({this.width, this.height = 14, this.radius = 7, super.key});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.outlineVariant,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Makes the [SkeletonBox]es inside [child] breathe gently, so that loading
/// looks alive. They stay still when animations are turned off.
class Skeleton extends StatefulWidget {
  const Skeleton({required this.child, super.key});

  /// A list of [lines] records, as in [TileCard].
  Skeleton.list({int lines = 3, super.key})
    : child = TileCard(
        tiles: [
          for (var i = 0; i < lines; i++)
            const ListTile(
              leading: SkeletonBox(width: 40, height: 40, radius: 20),
              title: Align(alignment: Alignment.centerLeft, child: SkeletonBox(width: 120)),
              subtitle: Padding(
                padding: EdgeInsets.only(top: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SkeletonBox(width: 180, height: 10),
                ),
              ),
            ),
        ],
      );

  final Widget child;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.45,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath.value = 1;
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Chargement',
    child: ExcludeSemantics(
      child: FadeTransition(opacity: _breath, child: widget.child),
    ),
  );
}

/// The outline of a page of records.
class SkeletonPage extends StatelessWidget {
  const SkeletonPage({super.key});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    // Cut short on a small screen, rather than overflowing.
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.all(20),
    child: Skeleton.list(),
  );
}

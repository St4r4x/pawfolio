import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'line_end.dart';
import 'record_tile.dart';

/// The way to what pets may eat, from wherever it is asked.
class FoodsTile extends StatelessWidget {
  const FoodsTile({this.path = '/aliments', super.key});

  final String path;

  @override
  Widget build(BuildContext context) => TileCard(
    tiles: [
      ListTile(
        leading: const Icon(Icons.restaurant_outlined),
        title: const Text('Peut-il en manger ?'),
        subtitle: const Text('Cherche un aliment ou une plante.'),
        trailing: const LineEnd.page(),
        onTap: () => context.push(path),
      ),
    ],
  );
}

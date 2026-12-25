import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/tips.dart';
import '../../models/pet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/favorite_tips_provider.dart';
import '../../providers/pets_provider.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/foods_tile.dart';

/// The tip of the day, then every tip about the user's pets, theme by theme.
class TipsScreen extends ConsumerStatefulWidget {
  const TipsScreen({super.key});

  @override
  ConsumerState<TipsScreen> createState() => _TipsScreenState();
}

class _TipsScreenState extends ConsumerState<TipsScreen> {
  /// Null for the favorites.
  late TipTheme? _theme = _today.theme;

  Set<String> get _species => livingSpecies(ref.read(petsProvider).value ?? const []);

  Tip get _today => tipOfTheDay(ref.read(clockProvider)(), _species);

  @override
  Widget build(BuildContext context) {
    ref.watch(petsProvider);
    final text = Theme.of(context).textTheme;
    final today = _today;
    final favorites = ref.watch(favoriteTipsProvider);
    final day = ref.read(clockProvider)();
    return Scaffold(
      appBar: AppBar(title: const Text('Conseils')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Text('Conseil du jour', style: text.titleLarge),
          const SizedBox(height: 12),
          _TipCard(today),
          const SizedBox(height: 12),
          const FoodsTile(),
          const SizedBox(height: 28),
          Text('Tous les conseils', style: text.titleLarge),
          const SizedBox(height: 8),
          ChoiceChips(
            options: {
              for (final theme in TipTheme.values) theme: theme.label,
              if (favorites.isNotEmpty || _theme == null) null: 'Favoris',
            },
            value: _theme,
            onChanged: (theme) => setState(() => _theme = theme),
          ),
          // What the season calls for comes first.
          for (final inSeason in [true, false])
            for (final tip in tips)
              if (tip.inSeason(day) == inSeason &&
                  (_theme == null
                      ? favorites.contains(tip.title)
                      : tip != today && tip.theme == _theme && tip.suits(_species)))
                Padding(padding: const EdgeInsets.only(top: 12), child: _TipCard(tip)),
          if (_theme == null && favorites.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Text('Touche le cœur d\'un conseil pour le retrouver ici.'),
            ),
          const SizedBox(height: 20),
          Text(
            "Ces conseils sont généraux et ne remplacent pas l'avis de ton véto.",
            style: text.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _TipCard extends ConsumerWidget {
  const _TipCard(this.tip);

  final Tip tip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final favorite = ref.watch(favoriteTipsProvider).contains(tip.title);
    return Card(
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 4, bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 16, right: 14),
              child: Icon(tip.icon, size: 24, semanticLabel: tip.theme.label),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(tip.title, style: theme.textTheme.titleMedium),
                    Text(tip.text, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ),
            IconButton(
              icon: Icon(
                favorite ? Icons.favorite : Icons.favorite_border,
                size: 20,
                color: favorite ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant,
              ),
              tooltip: favorite
                  ? 'Retirer « ${tip.title} » des favoris'
                  : 'Garder « ${tip.title} » en favori',
              onPressed: () => ref.read(favoriteTipsProvider.notifier).toggle(tip),
            ),
          ],
        ),
      ),
    );
  }
}

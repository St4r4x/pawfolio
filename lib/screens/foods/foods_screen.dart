import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/foods.dart';
import '../../models/pet.dart';
import '../../providers/pets_provider.dart';
import '../../reminders.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/line_end.dart';
import '../../widgets/record_tile.dart';
import '../../widgets/status_pill.dart';

/// Whether a pet may eat something, by species. What is not known is said as such: silence
/// would pass for a yes.
class FoodsScreen extends ConsumerStatefulWidget {
  const FoodsScreen({this.species, this.swallowedPath, super.key});

  /// The one asked about, when it is known. Any other can be chosen.
  final String? species;

  /// Whom to call, for whoever has no account. Null for the household's own page, which knows
  /// its vets.
  final String? swallowedPath;

  @override
  ConsumerState<FoodsScreen> createState() => _FoodsScreenState();
}

class _FoodsScreenState extends ConsumerState<FoodsScreen> {
  static const _unknown = "Dans le doute, n'en donne pas et demande à ton véto.";

  final _query = TextEditingController();
  late final _known = foodSpecies.contains(widget.species) ? widget.species : null;
  late String? _species = _known;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final owned = widget.swallowedPath == null
        ? livingSpecies(ref.watch(petsProvider).value ?? const [])
        : {?_known};
    // Those of the user first, but a neighbour's rabbit may come for the holidays.
    final species = [
      for (final mine in [true, false])
        for (final one in speciesLabels.keys)
          if (foodSpecies.contains(one) && owned.contains(one) == mine) one,
    ];
    final chosen = _species ?? species.first;

    final query = _query.text;
    final found = searchFoods(query);
    final known = [for (final food in found) if (food.answers.containsKey(chosen)) food];
    // Without a search, a list of what is not known would only be in the way.
    final unknown = [
      if (query.trim().isNotEmpty)
        for (final food in found)
          if (!food.answers.containsKey(chosen)) food,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Peut-il en manger ?')),
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            sliver: SliverList.list(
              children: [
                TextField(
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    labelText: 'Un aliment ou une plante',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Effacer',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(_query.clear),
                          ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
                ChoiceChips(
                  options: {for (final one in species) one: speciesLabel(one)},
                  value: chosen,
                  onChanged: (one) => setState(() => _species = one),
                ),
                const SizedBox(height: 16),
                TileCard(
                  tiles: [
                    ListTile(
                      leading: const Icon(Icons.emergency_outlined),
                      title: const Text('Il en a déjà avalé ?'),
                      subtitle: const Text("N'attends pas les signes : appelle."),
                      trailing: const LineEnd.page(),
                      onTap: () => context.push(widget.swallowedPath ?? '/urgence'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.separated(
              itemCount: known.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (_, index) => _FoodCard(known[index], known[index].answers[chosen]!),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            sliver: SliverList.list(
              children: [
                if (unknown.isNotEmpty)
                  _Doubt(
                    '${[for (final food in unknown) food.name].join(' · ')} : on ne sait pas.',
                    '${speciesLabel(chosen)} : aucune source sûre. $_unknown',
                  )
                else if (found.isEmpty)
                  _Doubt('« ${query.trim()} » n\'est pas dans la liste.', _unknown),
                const SizedBox(height: 12),
                Text(
                  'Réponses vérifiées en $foodsCheckedOn auprès de : '
                  '${[for (final source in FoodSource.values) source.label].join(', ')}. '
                  "Elles sont générales et ne remplacent pas l'avis de ton véto.",
                  style: text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard(this.food, this.answer);

  final Food food;
  final FoodAnswer answer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(food.name, style: text.titleMedium),
                  StatusPill(
                    urgency: switch (answer.verdict) {
                      FoodVerdict.fine => ReminderUrgency.later,
                      FoodVerdict.avoid => ReminderUrgency.soon,
                      FoodVerdict.dangerous => ReminderUrgency.overdue,
                    },
                    label: food.labelOf(answer.verdict),
                  ),
                ],
              ),
              Text(answer.text),
              Text('Source : ${answer.source.label}', style: text.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _Doubt extends StatelessWidget {
  const _Doubt(this.title, this.message);

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          Text(message),
        ],
      ),
    ),
  );
}

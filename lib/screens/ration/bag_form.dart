import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../food_bags.dart';
import '../../formatting.dart';
import '../../models/expense.dart';
import '../../models/food_bag.dart';
import '../../models/pet.dart';
import '../../providers/clock_provider.dart';
import '../../providers/expenses_provider.dart';
import '../../providers/food_bags_provider.dart';
import '../../providers/pets_provider.dart';
import '../../providers/rations_provider.dart';
import '../../weights.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/date_field.dart';
import '../../widgets/delete_record_button.dart';
import '../../widgets/labeled_field.dart';
import '../../widgets/price_field.dart';
import '../../widgets/weight_field.dart';

/// "12", as a field shows [grams] in kilograms.
String _kilograms(int grams) => decimal((grams / 100).round() / 10);

/// How long [supply] lasts, below what was typed.
class _Lasts extends StatelessWidget {
  const _Lasts(this.supply, {required this.now, this.start = 'De quoi tenir'});

  final FoodSupply supply;
  final DateTime now;
  final String start;

  @override
  Widget build(BuildContext context) => switch (supply.emptyOn) {
    final emptyOn? when daysUntil(emptyOn, now: now) > 0 => NoticeLine(
      '$start environ ${switch (daysUntil(emptyOn, now: now)) {
        1 => 'un jour',
        final days => '$days jours',
      }}, jusque vers le ${dayMonth(emptyOn)}',
      icon: Icons.inventory_2_outlined,
    ),
    _ => const SizedBox.shrink(),
  };
}

/// What a bag weighs, what is left of it, and who eats from it.
class BagForm extends ConsumerStatefulWidget {
  const BagForm({required this.petId, this.existing, super.key});

  /// The pet it was bought for.
  final String petId;
  final FoodSupply? existing;

  @override
  ConsumerState<BagForm> createState() => _BagFormState();
}

class _BagFormState extends ConsumerState<BagForm> {
  static const _mostLeft = 200000;

  late final _now = ref.read(clockProvider)();
  late final _size = TextEditingController(
    text: switch (widget.existing) {
      final it? => _kilograms(it.bag.bagGrams),
      null => null,
    },
  );

  /// What there was left when this form opened.
  late final _counted = switch (widget.existing) {
    final it? => _kilograms(it.leftGrams(now: _now)),
    null => '',
  };
  late final _left = TextEditingController(text: _counted);
  late final _others = {...?widget.existing?.bag.others};

  @override
  void dispose() {
    _size.dispose();
    _left.dispose();
    super.dispose();
  }

  /// What was typed. Null when something is missing, or wrong.
  FoodBag? get _bag {
    final size = parseFood(_size.text);
    if (size == null) return null;
    final others = _others.toList();
    if (widget.existing case final existing? when _left.text == _counted) {
      return existing.counted(now: _now, size: size, others: others);
    }
    // One that isn't started yet is full.
    final left = _left.text.trim().isEmpty
        ? size
        : parseFood(_left.text, min: 0, max: _mostLeft);
    if (left == null) return null;
    return FoodBag(
      petId: widget.petId,
      others: others,
      bagGrams: size,
      leftGrams: left,
      countedOn: DateTime(_now.year, _now.month, _now.day),
    );
  }

  /// Those that could eat from it as well: no dog is given a cat's.
  List<Pet> _similarPets(List<Pet> pets) {
    final species = pets.where((pet) => pet.id == widget.petId).firstOrNull?.species;
    final taken = [
      for (final bag in ref.watch(foodBagsProvider).value ?? const <FoodBag>[])
        if (bag.petId != widget.petId) bag,
    ];
    return [
      for (final pet in pets)
        if (pet.id != widget.petId &&
            pet.species == species &&
            !pet.isInMemory &&
            !taken.any((bag) => bag.feeds(pet.id)))
          pet,
    ];
  }

  Future<void> _save(ProviderContainer container) async {
    await container.read(foodBagsRepositoryProvider).save(_bag!);
    container.invalidate(foodBagsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.existing;
    final pets = ref.watch(petsProvider).value ?? const <Pet>[];
    int gramsOf(Pet pet) => ref.watch(dryGramsProvider(pet.id)).value ?? 0;
    final similar = _similarPets(pets);
    final eaters = [
      for (final pet in [...pets.where((pet) => pet.id == widget.petId), ...similar])
        if (gramsOf(pet) case final grams when grams > 0) (pet: pet, grams: grams),
    ];
    final others = [
      for (final (:pet, grams: _) in eaters)
        if (pet.id != widget.petId) pet,
    ];
    final unknown = [
      for (final pet in similar)
        if (ref.watch(rationProvider(pet.id)) case AsyncData(value: null)) pet.name,
    ];
    return AppFormSheet(
      title: existing == null ? 'Son sac de croquettes' : 'Corriger le sac',
      petId: widget.petId,
      validate: () => switch (parseFood(_size.text)) {
        null => 'Indique ce que pèse un sac plein, par exemple 12.',
        _ when _bag == null => 'Vérifie ce qu\'il en reste, par exemple 3,5.',
        _ => null,
      },
      onSave: _save,
      footer: existing == null
          ? null
          : DeleteRecordButton(
              Deletion(
                label: 'Ne plus suivre ce sac',
                done: 'Sac oublié',
                delete: (container) =>
                    container.read(foodBagsRepositoryProvider).delete(existing.bag.petId),
                restore: (container) =>
                    container.read(foodBagsRepositoryProvider).save(existing.bag),
                refreshes: [foodBagsProvider],
                destructive: false,
              ),
            ),
      fields: [
        WeightField(
          label: 'Un sac plein pèse',
          unit: WeightUnit.kilograms,
          controller: _size,
        ),
        WeightField(
          label: existing == null ? "Il en reste, s'il est entamé (facultatif)" : 'Il en reste',
          unit: WeightUnit.kilograms,
          controller: _left,
        ),
        if (others.isNotEmpty || unknown.isNotEmpty)
          LabeledField(
            label: 'En mangent aussi',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final Pet(:id, :name) in others)
                      FilterChip(
                        label: Text(name),
                        // The theme only knows about the other kind of chip.
                        labelStyle: _others.contains(id)
                            ? Theme.of(context).chipTheme.secondaryLabelStyle
                            : null,
                        selected: _others.contains(id),
                        onSelected: (selected) =>
                            setState(() => selected ? _others.add(id) : _others.remove(id)),
                      ),
                  ],
                ),
                if (unknown.isNotEmpty)
                  NoticeLine(
                    '${listLabel(unknown)} : calcule d\'abord '
                    '${unknown.length == 1 ? 'sa ration' : 'leurs rations'}',
                    icon: Icons.scale_outlined,
                  ),
              ],
            ),
          ),
        ListenableBuilder(
          listenable: Listenable.merge([_size, _left]),
          builder: (context, _) => switch (_bag) {
            final bag? => _Lasts(
              FoodSupply(bag, [
                for (final eater in eaters)
                  if (bag.feeds(eater.pet.id)) eater,
              ]),
              now: _now,
            ),
            null => const SizedBox.shrink(),
          },
        ),
      ],
    );
  }
}

/// Adds what was bought to what is left, and what it cost to what is spent.
class BagBoughtForm extends ConsumerStatefulWidget {
  const BagBoughtForm(this.supply, {super.key});

  final FoodSupply supply;

  @override
  ConsumerState<BagBoughtForm> createState() => _BagBoughtFormState();
}

class _BagBoughtFormState extends ConsumerState<BagBoughtForm> {
  late final _now = ref.read(clockProvider)();

  /// The same as last time, most often.
  late final _bought = TextEditingController(text: _kilograms(widget.supply.bag.bagGrams));
  final _price = TextEditingController();
  final _expenseId = const Uuid().v4();

  late final _petId = widget.supply.eaters.firstOrNull?.pet.id ?? widget.supply.bag.petId;

  @override
  void dispose() {
    _bought.dispose();
    _price.dispose();
    super.dispose();
  }

  FoodBag? get _bag => switch (parseFood(_bought.text)) {
    final bought? => widget.supply.counted(now: _now, size: bought, bought: bought),
    null => null,
  };

  Future<void> _save(ProviderContainer container) async {
    final bag = _bag!;
    // Counted from what there was when this form opened: tried again, it isn't added twice.
    await container.read(foodBagsRepositoryProvider).save(bag);
    container.invalidate(foodBagsProvider);
    final price = parsePrice(_price.text);
    if (price == null || price == 0) return;
    await container
        .read(expensesRepositoryProvider)
        .create(
          Expense(
            id: _expenseId,
            petId: _petId,
            date: _now,
            kind: ExpenseKind.food,
            price: price,
            label: 'Croquettes ${foodLabel(bag.bagGrams)}',
          ),
        );
    container.invalidate(expensesProvider(_petId));
  }

  @override
  Widget build(BuildContext context) => AppFormSheet(
    title: 'Croquettes rachetées',
    petId: _petId,
    validate: () => _bag == null
        ? 'Indique combien tu en as racheté, par exemple 12.'
        : PriceField.problemWith(_price),
    onSave: _save,
    fields: [
      ListenableBuilder(
        listenable: _bought,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WeightField(
              label: "J'en ai racheté",
              unit: WeightUnit.kilograms,
              controller: _bought,
            ),
            if (_bag case final bag?)
              _Lasts(
                FoodSupply(bag, widget.supply.eaters),
                now: _now,
                start: widget.supply.leftGrams(now: _now) == 0
                    ? 'De quoi tenir'
                    : 'Avec ce qui reste, de quoi tenir',
              ),
          ],
        ),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PriceField(_price),
          const NoticeLine('Compté aussi dans ses dépenses', icon: Icons.savings_outlined),
        ],
      ),
    ],
  );
}

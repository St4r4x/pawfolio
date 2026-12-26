import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../formatting.dart';
import '../../models/expense.dart';
import '../../models/treatment.dart';
import '../../models/vaccination.dart';
import '../../models/vet_visit.dart';
import '../../providers/clock_provider.dart';
import '../../providers/pet_records_provider.dart';
import '../../spending.dart';
import '../../widgets/app_form_sheet.dart';
import '../../widgets/async_body.dart';
import '../../widgets/choice_chips.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/record_tile.dart';
import 'expense_form.dart';
import 'records_scaffold.dart';
import 'treatment_form.dart';
import 'vaccination_form.dart';
import 'vet_visit_form.dart';

/// What a pet costs, year by year: what was noted here, and the price of its visits,
/// vaccinations and treatments.
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({required this.petId, super.key});

  final String petId;

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen> {
  /// Null for the last one there is something for.
  int? _year;

  @override
  Widget build(BuildContext context) {
    final petId = widget.petId;
    final now = ref.watch(clockProvider)();
    return RecordsScaffold(
      title: 'Dépenses',
      petId: petId,
      onAdd: () => showFormSheet(context, ExpenseForm(petId: petId)),
      body: AsyncBody(
        value: ref
            .watch(petRecordsProvider(petId))
            .whenData((records) => spendingOf(records, now: now)),
        onRetry: () => refreshPetRecords(ref, petId),
        empty: const EmptyState(
          illustration: Icon(Icons.savings_outlined, size: 64),
          title: 'Aucune dépense',
          subtitle:
              "Croquettes, assurance, toilettage : note-les ici. Le prix d'un rendez-vous, d'un "
              "vaccin ou d'un traitement s'y ajoute tout seul.",
        ),
        builder: (spending) {
          final years = {for (final it in spending) it.date.year}.toList();
          // Its last expense may have been deleted since it was chosen.
          final year = years.contains(_year) ? _year! : years.first;
          final ofYear = [
            for (final it in spending)
              if (it.date.year == year) it,
          ];
          final byMonth = <String, List<Spending>>{};
          for (final it in ofYear) {
            byMonth.putIfAbsent(capitalized(monthLabel(it.date)), () => []).add(it);
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (years.length > 1) ...[
                ChoiceChips(
                  options: {for (final year in years) year: '$year'},
                  value: year,
                  onChanged: (year) => setState(() => _year = year),
                ),
                const SizedBox(height: 12),
              ],
              _Total(year, ofYear),
              const SizedBox(height: 24),
              for (final MapEntry(key: month, value: ofMonth) in byMonth.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    month,
                    style: Theme.of(context).textTheme.labelMedium!.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TileCard(tiles: [for (final it in ofMonth) _SpendingTile(petId, it)]),
                const SizedBox(height: 20),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// What the year cost, and what for.
class _Total extends StatelessWidget {
  const _Total(this.year, this.spending);

  final int year;
  final List<Spending> spending;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = totalOf([for (final it in spending) it.price]);
    final kinds = byKind(spending);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('En $year', style: text.bodySmall),
            Text(priceLabel(total), style: text.headlineMedium),
            if (kinds.length > 1)
              for (final (kind, price) in kinds) _Share(kind, price, of: total),
          ],
        ),
      ),
    );
  }
}

/// How much of the total went to one [kind].
class _Share extends StatelessWidget {
  const _Share(this.kind, this.price, {required this.of});

  final ExpenseKind kind;
  final double price;
  final double of;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(kind.label)),
                const SizedBox(width: 12),
                Text(priceLabel(price)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: ColoredBox(
                color: colors.surfaceContainerHighest,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  heightFactor: 1,
                  child: FractionallySizedBox(
                    widthFactor: price / of,
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of them. Tapping it opens the record its price comes from.
class _SpendingTile extends StatelessWidget {
  const _SpendingTile(this.petId, this.spending);

  final String petId;
  final Spending spending;

  @override
  Widget build(BuildContext context) {
    final (:kind, :date, :title, :price, :record) = spending;
    return RecordTile(
      icon: switch (kind) {
        ExpenseKind.visit => Icons.medical_services_outlined,
        ExpenseKind.vaccination => Icons.vaccines_outlined,
        ExpenseKind.treatment => Icons.medication_outlined,
        ExpenseKind.food => Icons.restaurant_outlined,
        ExpenseKind.insurance => Icons.shield_outlined,
        ExpenseKind.grooming => Icons.content_cut,
        ExpenseKind.sitting => Icons.home_outlined,
        ExpenseKind.training => Icons.school_outlined,
        ExpenseKind.gear => Icons.shopping_bag_outlined,
        ExpenseKind.other => Icons.receipt_long_outlined,
      },
      title: title,
      details: [if (title != kind.label && kind != ExpenseKind.other) kind.label, dayMonth(date)],
      date: priceLabel(price),
      onEdit: () => showFormSheet(context, switch (record) {
        final VetVisit visit => VetVisitForm(petId: petId, existing: visit),
        final Vaccination vaccination => VaccinationForm(petId: petId, existing: vaccination),
        final Treatment treatment => TreatmentForm(petId: petId, existing: treatment),
        final expense => ExpenseForm(petId: petId, existing: expense as Expense),
      }),
    );
  }
}

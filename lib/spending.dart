import 'formatting.dart';
import 'models/expense.dart';
import 'providers/pet_records_provider.dart';

/// Something paid for a pet, whichever [record] says so.
typedef Spending = ({
  ExpenseKind kind,
  DateTime date,
  String title,
  double price,

  /// By the insurance. Zero as long as nothing came back.
  double reimbursed,
  Object record,
});

/// Everything paid for a pet, the most recent first. What is still to come isn't paid yet,
/// and what is free isn't spending.
List<Spending> spendingOf(PetRecords records, {DateTime? now}) => <Spending>[
  for (final visit in records.vetVisits)
    if (visit.price case final price? when visit.isOver(now: now))
      (
        kind: ExpenseKind.visit,
        date: visit.visitDate,
        title: visit.reason,
        price: price,
        reimbursed: visit.reimbursed ?? 0,
        record: visit,
      ),
  for (final vaccination in records.vaccinations)
    if (vaccination.price case final price?)
      (
        kind: ExpenseKind.vaccination,
        date: vaccination.dateAdministered,
        title: vaccination.name,
        price: price,
        reimbursed: vaccination.reimbursed ?? 0,
        record: vaccination,
      ),
  for (final treatment in records.treatments)
    if (treatment.price case final price?)
      (
        kind: ExpenseKind.treatment,
        date: treatment.dateGiven,
        title: treatment.name,
        price: price,
        reimbursed: treatment.reimbursed ?? 0,
        record: treatment,
      ),
  for (final expense in records.expenses)
    (
      kind: expense.kind,
      date: expense.date,
      title: expense.label ?? expense.kind.label,
      price: expense.price,
      reimbursed: expense.reimbursed ?? 0,
      record: expense,
    ),
].where((it) => it.price > 0 && daysUntil(it.date, now: now) <= 0).toList()
  ..sort((a, b) => b.date.compareTo(a.date));

/// What [prices] add up to, counted in cents: 0.1 and 0.2 don't make 0.3 otherwise.
double totalOf(Iterable<double> prices) =>
    prices.fold(0, (cents, price) => cents + (price * 100).round()) / 100;

/// What each kind of [spending] adds up to, the most expensive first.
List<(ExpenseKind, double)> byKind(Iterable<Spending> spending) {
  final prices = <ExpenseKind, List<double>>{};
  for (final it in spending) {
    prices.putIfAbsent(it.kind, () => []).add(it.price);
  }
  return [for (final MapEntry(:key, :value) in prices.entries) (key, totalOf(value))]
    ..sort((a, b) => b.$2.compareTo(a.$2));
}

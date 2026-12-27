// Dates, ages and weights as people read them. For the database and exports,
// see date_only.dart.

import 'package:flutter/material.dart' show TimeOfDay;

const _shortMonths = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', //
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
];
const _months = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', //
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

String _day(DateTime date) => date.day == 1 ? '1er' : '${date.day}';

/// "2 déc."
String dayMonth(DateTime date) => '${_day(date)} ${_shortMonths[date.month - 1]}';

/// "12 avr. 2027"
String shortDate(DateTime date) => '${dayMonth(date)} ${date.year}';

/// "9 h 05", or "14 h"
String timeLabel(TimeOfDay time) => time.minute == 0
    ? '${time.hour} h'
    : '${time.hour} h ${'${time.minute}'.padLeft(2, '0')}';

/// "Demain", followed by " à 8 h 30" when the [time] is known.
String withTime(String day, TimeOfDay? time) => time == null ? day : '$day à ${timeLabel(time)}';

/// "aujourd'hui à 8 h 30", "hier", or "le 22 déc.", for a day that has passed.
String pastDayLabel(DateTime day, {TimeOfDay? time, DateTime? now}) => withTime(
  switch (daysUntil(day, now: now)) {
    0 => "aujourd'hui",
    -1 => 'hier',
    > -300 => 'le ${dayMonth(day)}',
    _ => 'le ${shortDate(day)}',
  },
  time,
);

/// "il y a 8 mois", "hier", "dans 12 jours": how far away [day] is, in the largest unit that
/// says enough.
String fromNowLabel(DateTime day, {DateTime? now}) {
  final days = daysUntil(day, now: now);
  final length = switch (days.abs()) {
    < 45 && final days => '$days jours',
    > 350 && < 381 => '1 an',
    < 700 && final days => '${(days / 30.4).round()} mois',
    final days => '${(days / 365.25).round()} ans',
  };
  return switch (days) {
    0 => "aujourd'hui",
    1 => 'demain',
    -1 => 'hier',
    < 0 => 'il y a $length',
    _ => 'dans $length',
  };
}

/// "Rex, Mia et Noisette"
String listLabel(List<String> labels) => labels.length < 2
    ? labels.join()
    : '${labels.sublist(0, labels.length - 1).join(', ')} et ${labels.last}';

/// "Amoxicilline, 1 comprimé", or the name alone when nothing says how much to give.
String withAmount(String name, String? amount) => amount == null ? name : '$name, $amount';

/// "19 novembre 2025"
String fullDate(DateTime date) => '${_day(date)} ${_months[date.month - 1]} ${date.year}';

/// "novembre"
String monthName(DateTime date) => _months[date.month - 1];

/// "novembre 2025"
String monthLabel(DateTime date) => '${_months[date.month - 1]} ${date.year}';

/// "19 novembre 2025", or "Aujourd'hui, 24 décembre".
String longDate(DateTime date, {DateTime? now}) {
  return daysUntil(date, now: now) == 0
      ? "Aujourd'hui, ${_day(date)} ${_months[date.month - 1]}"
      : fullDate(date);
}

/// From Monday, as [DateTime.weekday] counts them.
const weekdayNames = ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];

/// "jeudi 24 décembre"
String weekdayDate(DateTime date) =>
    '${weekdayNames[date.weekday - 1]} ${_day(date)} ${_months[date.month - 1]}';

/// "jeu. 24 déc.", for several in a row.
String shortWeekdayDate(DateTime date) =>
    '${weekdayNames[date.weekday - 1].substring(0, 3)}. ${dayMonth(date)}';

/// "Jeudi 24 décembre", for a text that starts with it.
String capitalized(String text) => text[0].toUpperCase() + text.substring(1);

/// "dans 4 jours", for a text that goes on with it.
String uncapitalized(String text) => text[0].toLowerCase() + text.substring(1);

/// Whole calendar days from [now] to [date], negative once it has passed.
/// Counted in UTC because local days last 23 or 25 hours around clock changes.
int daysUntil(DateTime date, {DateTime? now}) {
  final today = now ?? DateTime.now();
  return DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
}

/// Whole months from [birthDate] to today.
int ageInMonths(DateTime birthDate, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final months = (today.year - birthDate.year) * 12 + today.month - birthDate.month;
  return today.day < birthDate.day ? months - 1 : months;
}

/// "5 ans", "8 mois", or "moins d'un mois". With [approximate], "environ 5 ans".
String ageLabel(DateTime birthDate, {DateTime? now, bool approximate = false}) {
  final months = ageInMonths(birthDate, now: now);
  if (months < 1) return "moins d'un mois";
  final years = months ~/ 12;
  final age = switch (years) {
    0 => '$months\u00a0mois',
    1 => '1\u00a0an',
    _ => '$years\u00a0ans',
  };
  return approximate ? 'environ $age' : age;
}

/// How old someone born on [birthDate] turns today, or null on any other day.
int? birthdayToday(DateTime birthDate, {DateTime? now}) {
  final years = (now ?? DateTime.now()).year - birthDate.year;
  if (years < 1) return null;
  // Born on 29 February: on the 28th, most years.
  return daysUntil(addMonths(birthDate, years * 12), now: now) == 0 ? years : null;
}

/// "32,4", as a number is written in French.
String decimal(double value) =>
    value.toString().replaceFirst(RegExp(r'\.0$'), '').replaceFirst('.', ',');

/// "45 €", or "45,50 €". Without the [unit], what the price field shows.
String priceLabel(double euros, {bool unit = true}) {
  final amount = euros == euros.roundToDouble()
      ? '${euros.round()}'
      : euros.toStringAsFixed(2).replaceFirst('.', ',');
  return unit ? '$amount\u00a0€' : amount;
}

/// "30 € remboursés"
String refundLabel(double euros) =>
    '${priceLabel(euros)} ${euros < 2 ? 'remboursé' : 'remboursés'}';

/// What something cost: "45 €", or "45 €, dont 30 € remboursés".
String paidLabel(double price, double? reimbursed) => [
  priceLabel(price),
  if (reimbursed != null && reimbursed > 0) 'dont ${refundLabel(reimbursed)}',
].join(', ');

/// The amount typed in a field, with a comma or a dot, and maybe "€". Null when it isn't
/// one.
double? parsePrice(String text) {
  final euros = double.tryParse(text.replaceAll(RegExp(r'[\s€]'), '').replaceAll(',', '.'));
  // More than any visit costs, and as much as the database can hold.
  if (euros == null || !(euros >= 0 && euros < 999999.995)) return null;
  return (euros * 100).round() / 100;
}

/// The same day [months] later, or the last day of that month when it is
/// shorter: 31 January + 1 month is 28 February, not 3 March.
DateTime addMonths(DateTime date, int months) {
  final lastDay = DateTime(date.year, date.month + months + 1, 0).day;
  return DateTime(date.year, date.month + months, date.day < lastDay ? date.day : lastDay);
}

const _accents = {
  'à': 'a',
  'â': 'a',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'î': 'i',
  'ï': 'i',
  'ô': 'o',
  'œ': 'oe',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
};

/// [text] in small letters, without accents: what names are searched and sorted by.
String plainText(String text) =>
    text.toLowerCase().replaceAllMapped(RegExp('[${_accents.keys.join()}]'), (letter) => _accents[letter[0]]!);

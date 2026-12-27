import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../formatting.dart';
import 'choice_chips.dart';
import 'date_field.dart';
import 'labeled_field.dart';

/// When a pet was born, or a date worked out from its age when that is all its people
/// know, as after an adoption.
typedef Birth = ({DateTime date, bool approximate});

/// A pet's date of birth or, without it, its age. Shared by the pet form and onboarding.
class BirthField extends StatefulWidget {
  const BirthField({required this.birth, required this.onChanged, super.key});

  final Birth? birth;

  /// Receives null once the age is erased. Going from one way of answering to the other
  /// changes nothing by itself.
  final ValueChanged<Birth?> onChanged;

  @override
  State<BirthField> createState() => _BirthFieldState();
}

class _BirthFieldState extends State<BirthField> {
  late bool _byAge = widget.birth?.approximate ?? false;
  late bool _inYears = switch (widget.birth) {
    (:final date, approximate: _) => ageInMonths(date) >= 12,
    null => true,
  };
  late final _age = TextEditingController(
    text: switch (widget.birth) {
      (:final date, approximate: _) => '${ageInMonths(date) ~/ (_inYears ? 12 : 1)}',
      null => null,
    },
  );

  @override
  void dispose() {
    _age.dispose();
    super.dispose();
  }

  void _report() {
    final age = int.tryParse(_age.text);
    widget.onChanged(
      age == null
          ? null
          : (date: addMonths(DateTime.now(), -age * (_inYears ? 12 : 1)), approximate: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final birth = widget.birth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_byAge)
          LabeledField(
            label: 'Âge approximatif',
            isOptional: true,
            child: Row(
              spacing: 12,
              children: [
                SizedBox(
                  width: 96,
                  child: TextField(
                    controller: _age,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(2),
                    ],
                    onChanged: (_) => _report(),
                  ),
                ),
                Expanded(
                  child: ChoiceChips(
                    options: const {false: 'mois', true: 'ans'},
                    value: _inYears,
                    onChanged: (inYears) {
                      if (inYears == _inYears) return;
                      setState(() => _inYears = inYears);
                      _report();
                    },
                  ),
                ),
              ],
            ),
          )
        else
          DateField(
            label: 'Date de naissance',
            isOptional: true,
            // One worked out from an age would look exact here.
            date: birth == null || birth.approximate ? null : birth.date,
            // Some birds outlive their people.
            firstDate: DateTime(1920),
            lastDate: DateTime.now(),
            onChanged: (date) => widget.onChanged((date: date, approximate: false)),
          ),
        TextButton(
          // In line with the field above.
          style: TextButton.styleFrom(padding: const EdgeInsets.only(right: 12)),
          onPressed: () => setState(() => _byAge = !_byAge),
          child: Text(_byAge ? 'Je connais la date exacte' : 'Je ne connais que son âge'),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

/// The name of a part of a page, and what can be done with all of it.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {this.action, super.key});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: action == null ? 28 : 16, bottom: action == null ? 12 : 0),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(text, style: Theme.of(context).textTheme.titleLarge),
          ),
        ),
        ?action,
      ],
    ),
  );
}

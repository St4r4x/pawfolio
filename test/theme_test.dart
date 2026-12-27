import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/theme.dart';

/// WCAG contrast ratio.
double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

void main() {
  for (final (name, theme) in [('light', pawfolioTheme), ('dark', pawfolioDarkTheme)]) {
    final colors = theme.colorScheme;
    final status = theme.extension<StatusColors>()!;

    // Surfaces Flutter picks by itself for cards, sheets, dialogs, menus and
    // the navigation bar. Generated from the brand color, they were pink.
    test('$name: every surface is one of the neutral ones', () {
      final neutrals = {
        colors.surface,
        theme.cardTheme.color,
        // Behind an icon, or a block of text.
        colors.surfaceContainerHighest,
      };
      expect(neutrals, {
        colors.surfaceDim,
        colors.surfaceBright,
        colors.surfaceContainerLowest,
        colors.surfaceContainerLow,
        colors.surfaceContainer,
        colors.surfaceContainerHigh,
        colors.surfaceContainerHighest,
      });
      for (final neutral in neutrals) {
        expect(HSVColor.fromColor(neutral!).saturation, lessThan(0.25), reason: '$neutral');
      }
      expect(colors.surfaceTint, Colors.transparent);
    });

    test('$name: text is readable on what it sits on', () {
      final card = colors.surfaceContainer;
      final field = colors.surfaceContainerHighest;
      final pairs = {
        for (final background in [colors.surface, card, field]) ...{
          (colors.onSurface, background),
          (colors.onSurfaceVariant, background),
          (colors.onPrimaryContainer, background),
        },
        for (final background in [colors.surface, card]) (colors.primary, background),
        (colors.onPrimary, colors.primary),
        (colors.onPrimaryContainer, colors.primaryContainer),
        (colors.onError, colors.error),
        (colors.onInverseSurface, colors.inverseSurface),
        (colors.inversePrimary, colors.inverseSurface),
        for (final tone in [status.late, status.soon, status.onTrack]) ...{
          (tone.strong, tone.soft),
          (tone.strong, card),
        },
      };
      for (final (text, background) in pairs) {
        expect(
          _contrast(text, background),
          greaterThanOrEqualTo(4.5),
          reason: '$text on $background',
        );
      }
    });

    test('$name: a field stands out, on a page as in a form', () {
      final field = theme.inputDecorationTheme;
      final edge = field.enabledBorder!.borderSide.color;
      for (final behind in [colors.surface, theme.bottomSheetTheme.backgroundColor!, field.fillColor!]) {
        expect(_contrast(edge, behind), greaterThanOrEqualTo(3), reason: '$edge on $behind');
      }
    });
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:pawfolio/data/vaccines.dart';

void main() {
  test('offers what the pet already had first, once each', () {
    expect(suggestedVaccines('cat', ['Rage', 'typhus-coryza ', 'Rage']), [
      'Rage',
      'typhus-coryza',
      'Leucose',
      'Chlamydiose',
    ]);
  });

  test('has nothing to offer for another species, or before knowing it', () {
    expect(suggestedVaccines('other', []), isEmpty);
    expect(suggestedVaccines(null, []), isEmpty);
  });
}

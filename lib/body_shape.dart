import 'formatting.dart';
import 'models/pet.dart';

/// What the hands and the eyes say about a pet's weight, which the scales alone don't. Vets
/// use 9 steps, or 5 for a rabbit: three are enough to know when to call them, and nobody
/// takes one for the next. The signs come from the charts of the WSAVA for dogs and cats, and
/// of the Rabbit Welfare Association.
///
/// - https://wsava.org/global-guidelines/global-nutrition-guidelines/
/// - https://www.msdvetmanual.com/multimedia/table/body-condition-score-scales-for-dogs-and-cats
/// - https://rabbitwelfare.co.uk/body-condition-score/
enum BodyShape {
  thin('Trop maigre'),
  ideal('Bien'),
  round('Trop rond');

  const BodyShape(this.label);

  final String label;

  /// Null for one that only a newer version of the app knows.
  static BodyShape? fromJson(Object? name) =>
      values.where((shape) => shape.name == name).firstOrNull;
}

/// How a pet was the last time someone checked.
typedef BodyCheck = ({BodyShape shape, DateTime on});

/// Whether the app knows what to look at. Not on a bird, whose feathers hide everything.
bool hasBodyShape(Pet pet) =>
    !pet.isInMemory && const {'dog', 'cat', 'rabbit'}.contains(pet.species);

/// How to check, before the three shapes to choose from.
String howToCheck(Pet pet) => [
  'Passe tes mains à plat sur ses côtes, sans appuyer, puis regarde ${pet.name} de dessus.',
  'Avec un poil long, fie-toi à tes doigts.',
].join(' ');

/// How to tell that a [species] is of this [shape].
String signsOf(BodyShape shape, String species) => switch ((species, shape)) {
  ('rabbit', BodyShape.thin) =>
    'Ses côtes, sa colonne et ses hanches sont pointues sous les doigts. Sa croupe est creuse.',
  ('rabbit', BodyShape.ideal) =>
    'Ses côtes et ses hanches se sentent, sans être pointues. Sa croupe est plate.',
  ('rabbit', BodyShape.round) =>
    'Il faut appuyer pour sentir ses côtes. Sa croupe est ronde.',
  (_, BodyShape.thin) => 'Ses côtes et ses hanches se voient. Sa taille est très creusée.',
  ('cat', BodyShape.ideal) =>
    'Ses côtes se sentent sans appuyer. Sa taille se voit derrière elles. Un peu de peau qui '
        'pend sous le ventre est normal.',
  (_, BodyShape.ideal) =>
    'Ses côtes se sentent sans appuyer. Sa taille se creuse derrière elles, et son ventre '
        'remonte.',
  (_, BodyShape.round) => 'Il faut appuyer pour sentir ses côtes. Sa taille ne se voit plus.',
};

/// What to do about it, or null when all is well. Neither a diet nor a diagnosis: that is for
/// a vet.
String? adviceFor(BodyShape shape, Pet pet) => switch (shape) {
  BodyShape.ideal => null,
  BodyShape.thin =>
    'Montre ${pet.name} à ton véto, vite si sa maigreur est récente ou si son appétit a changé.',
  BodyShape.round when pet.species == 'cat' =>
    'Demande à ton véto combien lui faire perdre, et à quel rythme. Un chat qui se met à manger '
        "beaucoup moins d'un coup peut tomber malade.",
  BodyShape.round => 'Demande à ton véto combien lui faire perdre, et à quel rythme.',
};

/// "Trop rond, le 3 déc. 2026"
String checkLabel(BodyCheck check) => '${check.shape.label}, le ${shortDate(check.on)}';

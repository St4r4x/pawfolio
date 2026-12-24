import '../formatting.dart';

enum TipTheme {
  travel('Voyage'),
  food('Alimentation'),
  wellbeing('Bien-être');

  const TipTheme(this.label);

  final String label;
}

/// A piece of general advice, never a diagnosis or a dose. Whatever is about
/// health here has to be common ground among vets.
class Tip {
  const Tip(this.title, this.text, {required this.theme, this.species, this.months});

  final String title;
  final String text;
  final TipTheme theme;

  /// Which pets it is about, or null for all.
  final Set<String>? species;

  /// When it makes sense as the tip of the day, or null for all year round.
  final Set<int>? months;

  /// Anything goes for someone without a pet yet.
  bool suits(Set<String> ownedSpecies) =>
      species == null || ownedSpecies.isEmpty || species!.any(ownedSpecies.contains);
}

/// The tip shown on [day] to someone who owns these [species]: a different
/// theme each day, and the same tip all day long.
Tip tipOfTheDay(DateTime day, Set<String> species) {
  final count = daysUntil(day, now: DateTime(2026));
  final theme = TipTheme.values[count % TipTheme.values.length];
  final candidates = [
    for (final tip in tips)
      if (tip.theme == theme && tip.suits(species) && (tip.months?.contains(day.month) ?? true))
        tip,
  ];
  return candidates[count ~/ TipTheme.values.length % candidates.length];
}

const _dog = {'dog'};
const _cat = {'cat'};
const _other = {'other'};
const _dogOrCat = {'dog', 'cat'};
const _warmMonths = {5, 6, 7, 8, 9};

const tips = [
  // Voyage
  Tip(
    'Un passeport pour l\'Europe',
    'Pour voyager dans l\'Union européenne, il lui faut une puce, un passeport européen et un '
        'vaccin contre la rage. Compte au moins 21 jours après la première injection, et '
        'vérifie les règles du pays sur service-public.gouv.fr.',
    theme: TipTheme.travel,
    species: _dogOrCat,
  ),
  Tip(
    'Hors d\'Europe, anticipe',
    'Certains pays demandent une prise de sang, un certificat ou une quarantaine. Renseigne-toi '
        'plusieurs mois avant auprès de ton véto et de l\'ambassade.',
    theme: TipTheme.travel,
    species: _dogOrCat,
  ),
  Tip(
    'Jamais seul dans la voiture',
    'Même à l\'ombre et vitres entrouvertes, l\'habitacle chauffe en quelques minutes, y compris '
        'quand il fait doux dehors. Emmène-le avec toi ou laisse-le à la maison.',
    theme: TipTheme.travel,
  ),
  Tip(
    'Bien installé en voiture',
    'Fais-le voyager dans une caisse, derrière une grille ou avec un harnais attaché : au moindre '
        'freinage, c\'est plus sûr pour lui et pour toi.',
    theme: TipTheme.travel,
    species: _dogOrCat,
  ),
  Tip(
    'Habitue-le à sa caisse',
    'Laisse la caisse de transport ouverte toute l\'année, avec une couverture et quelques '
        'friandises. Le jour du départ, elle lui sera familière.',
    theme: TipTheme.travel,
    species: _cat,
  ),
  Tip(
    'Une pause toutes les deux heures',
    'Sur la route, arrête-toi régulièrement pour le faire boire et marcher. Mets-lui sa laisse '
        'avant d\'ouvrir la portière.',
    theme: TipTheme.travel,
    species: _dog,
  ),
  Tip(
    'Malade en voiture ?',
    'Évite un gros repas dans les heures qui précèdent le départ. S\'il bave ou vomit à chaque '
        'trajet, parles-en à ton véto : il existe des traitements.',
    theme: TipTheme.travel,
    species: _dogOrCat,
  ),
  Tip(
    'Cap au sud',
    'Autour de la Méditerranée, les phlébotomes transmettent la leishmaniose et les moustiques, le '
        'ver du cœur. Parle de ta destination à ton véto avant de partir : il existe des '
        'protections.',
    theme: TipTheme.travel,
    species: _dog,
  ),
  Tip(
    'Des coordonnées à jour',
    'S\'il se perd, sa puce ne mène à toi que si ton adresse et ton téléphone sont à jour. '
        'Vérifie-les avant les vacances sur i-cad.fr : c\'est gratuit.',
    theme: TipTheme.travel,
    species: _dogOrCat,
  ),
  Tip(
    'Sa trousse de voyage',
    'Emporte son carnet de santé, ses traitements en cours et le numéro d\'un véto sur place. '
        'L\'export PDF de sa fiche résume tout son suivi.',
    theme: TipTheme.travel,
  ),
  Tip(
    'Pendant ton absence',
    'Un chat vit souvent mieux ton absence chez lui que dans un lieu inconnu. Prévois une visite '
        'par jour pour l\'eau, la gamelle, la litière et un peu de compagnie.',
    theme: TipTheme.travel,
    species: _cat,
  ),
  Tip(
    'Un trajet tout doux',
    'Un petit animal voyage mieux dans une caisse solide, garnie d\'une serviette ou de foin, à '
        'l\'abri du soleil et du bruit.',
    theme: TipTheme.travel,
    species: _other,
  ),

  // Alimentation
  Tip(
    'Le chocolat est un poison',
    'Plus il est noir, plus il est dangereux. S\'il en a mangé, appelle tout de suite ton véto ou '
        'un centre antipoison vétérinaire, sans essayer de le faire vomir.',
    theme: TipTheme.food,
    species: _dogOrCat,
  ),
  Tip(
    'Jamais de raisin',
    'Frais ou secs, les raisins peuvent abîmer les reins d\'un chien, et la dose dangereuse est '
        'imprévisible. Attention aux cakes et aux brioches.',
    theme: TipTheme.food,
    species: _dog,
  ),
  Tip(
    'Ni oignon, ni ail',
    'Crus, cuits ou en poudre, ils s\'attaquent aux globules rouges des chiens et surtout des '
        'chats. Méfie-toi des restes de plats en sauce.',
    theme: TipTheme.food,
    species: _dogOrCat,
  ),
  Tip(
    'Le piège du xylitol',
    'Cet édulcorant se cache dans des chewing-gums, des bonbons et certains beurres de cacahuète. '
        'Chez le chien, il fait chuter le sucre dans le sang : c\'est une urgence.',
    theme: TipTheme.food,
    species: _dog,
  ),
  Tip(
    'Change ses croquettes en douceur',
    'Étale le passage à un nouvel aliment sur une semaine environ, en augmentant sa part chaque '
        'jour. Son ventre te remerciera.',
    theme: TipTheme.food,
    species: _dogOrCat,
  ),
  Tip(
    'Pèse sa ration',
    'Une balance de cuisine est bien plus précise qu\'un verre doseur. Compte aussi les '
        'friandises : pas plus d\'un dixième de ce qu\'il mange.',
    theme: TipTheme.food,
    species: _dogOrCat,
  ),
  Tip(
    'Un chat boit peu',
    'Place plusieurs bols d\'eau fraîche loin de la gamelle et de la litière, ou essaie une '
        'fontaine. La pâtée, très riche en eau, aide aussi.',
    theme: TipTheme.food,
    species: _cat,
  ),
  Tip(
    'Un chat ne doit pas jeûner',
    'S\'il ne mange plus rien depuis une journée, appelle ton véto : son foie peut vite en '
        'souffrir, surtout s\'il est en surpoids.',
    theme: TipTheme.food,
    species: _cat,
  ),
  Tip(
    'Pas d\'os cuits',
    'Ils se cassent en éclats pointus qui peuvent blesser sa gorge ou ses intestins. Préfère un '
        'jouet à mâcher adapté à sa taille.',
    theme: TipTheme.food,
    species: _dog,
  ),
  Tip(
    'Le lait n\'est pas pour lui',
    'Beaucoup de chats adultes digèrent mal le lait de vache, qui leur donne la diarrhée. De l\'eau '
        'fraîche lui suffit.',
    theme: TipTheme.food,
    species: _cat,
  ),
  Tip(
    'Doucement sur la gamelle',
    'Un grand chien qui avale tout très vite risque davantage une torsion de l\'estomac. Donne-lui '
        'deux repas plutôt qu\'un, dans une gamelle anti-glouton, puis du calme.',
    theme: TipTheme.food,
    species: _dog,
  ),
  Tip(
    'Du foin à volonté',
    'Lapins et cochons d\'Inde doivent pouvoir en manger toute la journée : il use leurs dents, qui '
        'poussent sans cesse, et fait travailler leur ventre.',
    theme: TipTheme.food,
    species: _other,
  ),
  Tip(
    'Un cochon d\'Inde ? Vitamine C',
    'Comme nous, il n\'en fabrique pas. Donne-lui chaque jour des légumes frais qui en sont riches, '
        'comme le poivron.',
    theme: TipTheme.food,
    species: _other,
  ),

  // Bien-être
  Tip(
    'Le test du trottoir',
    'Pose le dos de ta main sur le bitume : si tu ne tiens pas cinq secondes, il est trop chaud '
        'pour ses coussinets. Sors-le tôt le matin ou tard le soir.',
    theme: TipTheme.wellbeing,
    species: _dog,
    months: _warmMonths,
  ),
  Tip(
    'Coup de chaleur : agis vite',
    'S\'il halète très fort, bave ou titube, mets-le à l\'ombre, mouille-le aussitôt à l\'eau '
        'fraîche en l\'éventant, et appelle un véto.',
    theme: TipTheme.wellbeing,
    species: _dogOrCat,
    months: _warmMonths,
  ),
  Tip(
    'Gare aux épillets',
    'Ces herbes sèches se glissent dans les oreilles, le nez et entre les doigts. Inspecte-le après '
        'chaque balade dans les herbes hautes.',
    theme: TipTheme.wellbeing,
    species: _dog,
    months: _warmMonths,
  ),
  Tip(
    'La chasse aux tiques',
    'Après une sortie, passe les doigts dans son pelage, surtout autour des oreilles et du cou. Une '
        'tique se retire avec un crochet, en tournant, sans éther ni huile.',
    theme: TipTheme.wellbeing,
    species: _dogOrCat,
    months: {3, 4, 5, 6, 7, 8, 9, 10, 11},
  ),
  Tip(
    'Du sel sur les pattes',
    'L\'hiver, rince ses pattes à l\'eau tiède en rentrant : le sel de déneigement irrite ses '
        'coussinets, et il l\'avale en se léchant.',
    theme: TipTheme.wellbeing,
    species: _dog,
    months: {12, 1, 2},
  ),
  Tip(
    'Brosse-lui les dents',
    'Plusieurs fois par semaine, avec un dentifrice pour animaux, tu ralentis le tartre. Jamais avec '
        'le tien : il peut être toxique pour lui.',
    theme: TipTheme.wellbeing,
    species: _dogOrCat,
  ),
  Tip(
    'Fais-le chasser',
    'Deux ou trois courtes séances de jeu par jour, avec une canne à plumes, le gardent en forme. '
        'Termine en le laissant attraper sa proie.',
    theme: TipTheme.wellbeing,
    species: _cat,
  ),
  Tip(
    'Griffer est un besoin',
    'Un griffoir haut et stable, près de l\'endroit où il dort, épargne le canapé : un chat adore '
        's\'étirer et griffer au réveil.',
    theme: TipTheme.wellbeing,
    species: _cat,
  ),
  Tip(
    'Une litière de plus',
    'Prévois un bac de plus que de chats, dans des coins calmes, et nettoie-les chaque jour. Un chat '
        'qui se retient ou va ailleurs a peut-être un souci de santé.',
    theme: TipTheme.wellbeing,
    species: _cat,
  ),
  Tip(
    'Laisse-le renifler',
    'Suivre une odeur occupe sa tête et l\'apaise. Garde dans chaque balade un moment où c\'est lui '
        'qui choisit le chemin.',
    theme: TipTheme.wellbeing,
    species: _dog,
  ),
  Tip(
    'Pas de médicament humain',
    'Le paracétamol peut tuer un chat, et l\'ibuprofène empoisonner un chien. Ne lui donne rien sans '
        'l\'avis de ton véto.',
    theme: TipTheme.wellbeing,
    species: _dogOrCat,
  ),
  Tip(
    'Le lys, mortel pour un chat',
    'Une feuille, un peu de pollen ou l\'eau du vase peuvent suffire. N\'en garde pas chez toi, même '
        'en hauteur, et appelle un véto au moindre doute.',
    theme: TipTheme.wellbeing,
    species: _cat,
  ),
  Tip(
    'Une pesée par mois',
    'Un poids qui change est souvent le premier signe d\'un souci. Monte sur la balance avec lui, '
        'puis sans lui, et note la différence dans sa fiche.',
    theme: TipTheme.wellbeing,
    species: _dogOrCat,
  ),
  Tip(
    'Feux d\'artifice et pétards',
    'Prépare-lui une pièce calme, volets fermés, avec une musique douce et sa couverture. S\'il '
        'panique à chaque fois, parles-en à ton véto bien à l\'avance.',
    theme: TipTheme.wellbeing,
    species: _dogOrCat,
    months: {12, 6, 7},
  ),
  Tip(
    'Trouve un véto pour NAC',
    'Lapins, rongeurs, oiseaux et reptiles demandent des soins particuliers. Vérifie que ton véto '
        'les suit avant d\'en avoir besoin en urgence.',
    theme: TipTheme.wellbeing,
    species: _other,
  ),
  Tip(
    'Ni soleil, ni courant d\'air',
    'Place sa cage à l\'écart des fenêtres et des radiateurs. Lapins et rongeurs souffrent de la '
        'chaleur dès 25 °C environ.',
    theme: TipTheme.wellbeing,
    species: _other,
  ),
];

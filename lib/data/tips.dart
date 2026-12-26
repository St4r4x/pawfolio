import 'package:flutter/material.dart' show IconData, Icons;

import '../formatting.dart';
import '../models/pet.dart';

enum TipTheme {
  travel('Voyage'),
  food('Alimentation'),
  wellbeing('Bien-être'),
  health('Santé'),
  season('Saison');

  const TipTheme(this.label);

  final String label;
}

/// What tells which tips are about a pet.
typedef TipSubject = ({String species, LifeStage? stage});

/// The pets there are still to look after.
Set<TipSubject> tipSubjects(Iterable<Pet> pets, {DateTime? now}) => {
  for (final pet in pets)
    if (!pet.isInMemory) (species: pet.species, stage: pet.lifeStage(now: now)),
};

/// "Chiot", "Chaton", or "Chiot et chaton", for the young; "Senior" for the others.
String stageLabel(LifeStage stage, Set<TipSubject> subjects) => switch (stage) {
  LifeStage.senior => 'Senior',
  LifeStage.young =>
    [
      if (subjects.contains((species: 'dog', stage: stage))) 'chiot',
      if (subjects.contains((species: 'cat', stage: stage))) 'chaton',
    ].join(' et ').replaceFirst('c', 'C'),
};

/// A piece of general advice, never a diagnosis or a dose. Whatever is about
/// health here has to be common ground among vets.
class Tip {
  const Tip(
    this.title,
    this.text, {
    required this.theme,
    required this.icon,
    this.species,
    this.stage,
    this.months,
  });

  final String title;
  final String text;
  final TipTheme theme;

  /// What it is about: with the theme's, every card of a page would look the same.
  final IconData icon;

  /// Which pets it is about, or null for all.
  final Set<String>? species;

  /// The age it is about, or null for all. Its [species] then have to be known.
  final LifeStage? stage;

  /// When it makes sense as the tip of the day, or null for all year round. Each
  /// month needs one about the season for every species.
  final Set<int>? months;

  bool inSeason(DateTime day) => months?.contains(day.month) ?? true;

  /// Anything goes for someone without a pet yet.
  bool suits(Set<TipSubject> subjects) =>
      subjects.isEmpty ||
      subjects.any(
        (subject) =>
            (species?.contains(subject.species) ?? true) &&
            (stage == null || stage == subject.stage),
      );
}

/// The tip shown on [day] to someone whose pets are these [subjects]: a different
/// theme each day, and the same tip all day long.
Tip tipOfTheDay(DateTime day, Set<TipSubject> subjects) {
  final count = daysUntil(day, now: DateTime(2026));
  final theme = TipTheme.values[count % TipTheme.values.length];
  final round = count ~/ TipTheme.values.length;
  final candidates = [
    for (final tip in tips)
      if (tip.theme == theme && tip.suits(subjects) && tip.inSeason(day)) tip,
  ];
  final aboutAge = [
    for (final tip in candidates)
      if (tip.stage != null) tip,
  ];
  if (subjects.isEmpty || aboutAge.isEmpty) return candidates[round % candidates.length];
  // A puppy won't stay one until every other tip had its day: one time out of two for these.
  final chosen = round.isEven
      ? aboutAge
      : [
          for (final tip in candidates)
            if (tip.stage == null) tip,
        ];
  return chosen[round ~/ 2 % chosen.length];
}

const _dog = {'dog'};
const _cat = {'cat'};
const _rabbit = {'rabbit'};
const _rodent = {'rodent'};
const _bird = {'bird'};
const _other = {'other'};
const _rabbitOrRodent = {'rabbit', 'rodent'};

/// Those that vets call "NAC". A pet of any of them has something to read every day.
const _small = {'rabbit', 'rodent', 'bird', 'other'};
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
    icon: Icons.badge_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Hors d\'Europe, anticipe',
    'Certains pays demandent une prise de sang, un certificat ou une quarantaine. Renseigne-toi '
        'plusieurs mois avant auprès de ton véto et de l\'ambassade.',
    theme: TipTheme.travel,
    icon: Icons.public_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Jamais seul dans la voiture',
    'Même à l\'ombre et vitres entrouvertes, l\'habitacle chauffe en quelques minutes, y compris '
        'quand il fait doux dehors. Emmène-le avec toi ou laisse-le à la maison.',
    theme: TipTheme.travel,
    icon: Icons.no_transfer_outlined,
  ),
  Tip(
    'Bien installé en voiture',
    'Fais-le voyager dans une caisse, derrière une grille ou avec un harnais attaché : au moindre '
        'freinage, c\'est plus sûr pour lui et pour toi.',
    theme: TipTheme.travel,
    icon: Icons.directions_car_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Habitue-le à sa caisse',
    'Laisse la caisse de transport ouverte toute l\'année, avec une couverture et quelques '
        'friandises. Le jour du départ, elle lui sera familière.',
    theme: TipTheme.travel,
    icon: Icons.inventory_2_outlined,
    species: _cat,
  ),
  Tip(
    'Une pause toutes les deux heures',
    'Sur la route, arrête-toi régulièrement pour le faire boire et marcher. Mets-lui sa laisse '
        'avant d\'ouvrir la portière.',
    theme: TipTheme.travel,
    icon: Icons.local_cafe_outlined,
    species: _dog,
  ),
  Tip(
    'Malade en voiture ?',
    'Évite un gros repas dans les heures qui précèdent le départ. S\'il bave ou vomit à chaque '
        'trajet, parles-en à ton véto : il existe des traitements.',
    theme: TipTheme.travel,
    icon: Icons.sick_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Cap au sud',
    'Autour de la Méditerranée, les phlébotomes transmettent la leishmaniose et les moustiques, le '
        'ver du cœur. Parle de ta destination à ton véto avant de partir : il existe des '
        'protections.',
    theme: TipTheme.travel,
    icon: Icons.beach_access_outlined,
    species: _dog,
  ),
  Tip(
    'Des coordonnées à jour',
    'S\'il se perd, sa puce ne mène à toi que si ton adresse et ton téléphone sont à jour. '
        'Vérifie-les avant les vacances sur i-cad.fr : c\'est gratuit.',
    theme: TipTheme.travel,
    icon: Icons.contact_phone_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Sa trousse de voyage',
    'Emporte son carnet de santé, ses traitements en cours et le numéro d\'un véto sur place. '
        'L\'export PDF de sa fiche résume tout son suivi.',
    theme: TipTheme.travel,
    icon: Icons.luggage_outlined,
  ),
  Tip(
    'Pendant ton absence',
    'Un chat vit souvent mieux ton absence chez lui que dans un lieu inconnu. Prévois une visite '
        'par jour pour l\'eau, la gamelle, la litière et un peu de compagnie.',
    theme: TipTheme.travel,
    icon: Icons.key_outlined,
    species: _cat,
  ),
  Tip(
    'Un trajet tout doux',
    'Un petit animal voyage mieux dans une caisse solide, garnie d\'une serviette ou de foin, à '
        'l\'abri du soleil et du bruit.',
    theme: TipTheme.travel,
    icon: Icons.inventory_2_outlined,
    species: _small,
  ),
  Tip(
    'Trop jeune pour l\'étranger',
    'Un chiot ou un chaton ne se vaccine contre la rage qu\'à partir de 12 semaines, puis il faut '
        'attendre 21 jours. La plupart des pays d\'Europe, dont la France, le refusent avant : '
        'vérifie l\'âge demandé sur service-public.gouv.fr.',
    theme: TipTheme.travel,
    icon: Icons.child_care_outlined,
    species: _dogOrCat,
    stage: LifeStage.young,
  ),
  Tip(
    'Voyager quand on vieillit',
    'Un animal âgé supporte moins bien les changements. Prévois plus de pauses, son couchage, et '
        'ses repas comme ses médicaments à l\'heure habituelle. Avant un long trajet, fais le '
        'point avec ton véto.',
    theme: TipTheme.travel,
    icon: Icons.airline_seat_recline_extra_outlined,
    species: _dogOrCat,
    stage: LifeStage.senior,
  ),

  // Alimentation
  Tip(
    'Le chocolat est un poison',
    'Plus il est noir, plus il est dangereux. S\'il en a mangé, appelle tout de suite ton véto ou '
        'un centre antipoison vétérinaire, sans essayer de le faire vomir.',
    theme: TipTheme.food,
    icon: Icons.dangerous_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Jamais de raisin',
    'Frais ou secs, les raisins peuvent abîmer les reins d\'un chien, et la dose dangereuse est '
        'imprévisible. Attention aux cakes et aux brioches.',
    theme: TipTheme.food,
    icon: Icons.cake_outlined,
    species: _dog,
  ),
  Tip(
    'Ni oignon, ni ail',
    'Crus, cuits ou en poudre, ils s\'attaquent aux globules rouges des chiens et surtout des '
        'chats. Méfie-toi des restes de plats en sauce.',
    theme: TipTheme.food,
    icon: Icons.soup_kitchen_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Le piège du xylitol',
    'Cet édulcorant se cache dans des chewing-gums, des bonbons et certains beurres de cacahuète. '
        'Chez le chien, il fait chuter le sucre dans le sang : c\'est une urgence.',
    theme: TipTheme.food,
    icon: Icons.icecream_outlined,
    species: _dog,
  ),
  Tip(
    'Change ses croquettes en douceur',
    'Étale le passage à un nouvel aliment sur une semaine environ, en augmentant sa part chaque '
        'jour. Son ventre te remerciera.',
    theme: TipTheme.food,
    icon: Icons.sync_alt_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Pèse sa ration',
    'Une balance de cuisine est bien plus précise qu\'un verre doseur. Compte aussi les '
        'friandises : pas plus d\'un dixième de ce qu\'il mange.',
    theme: TipTheme.food,
    icon: Icons.scale_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Un chat boit peu',
    'Place plusieurs bols d\'eau fraîche loin de la gamelle et de la litière, ou essaie une '
        'fontaine. La pâtée, très riche en eau, aide aussi.',
    theme: TipTheme.food,
    icon: Icons.water_drop_outlined,
    species: _cat,
  ),
  Tip(
    'Un chat ne doit pas jeûner',
    'S\'il ne mange plus rien depuis une journée, appelle ton véto : son foie peut vite en '
        'souffrir, surtout s\'il est en surpoids.',
    theme: TipTheme.food,
    icon: Icons.no_meals_outlined,
    species: _cat,
  ),
  Tip(
    'Pas d\'os cuits',
    'Ils se cassent en éclats pointus qui peuvent blesser sa gorge ou ses intestins. Préfère un '
        'jouet à mâcher adapté à sa taille.',
    theme: TipTheme.food,
    icon: Icons.dinner_dining_outlined,
    species: _dog,
  ),
  Tip(
    'Le lait n\'est pas pour lui',
    'Beaucoup de chats adultes digèrent mal le lait de vache, qui leur donne la diarrhée. De l\'eau '
        'fraîche lui suffit.',
    theme: TipTheme.food,
    icon: Icons.local_drink_outlined,
    species: _cat,
  ),
  Tip(
    'Doucement sur la gamelle',
    'Un grand chien qui avale tout très vite risque davantage une torsion de l\'estomac. Donne-lui '
        'deux repas plutôt qu\'un, dans une gamelle anti-glouton, puis du calme.',
    theme: TipTheme.food,
    icon: Icons.timer_outlined,
    species: _dog,
  ),
  Tip(
    'Du foin à volonté',
    'Lapins et cochons d\'Inde doivent pouvoir en manger toute la journée : il use leurs dents, qui '
        'poussent sans cesse, et fait travailler leur ventre.',
    theme: TipTheme.food,
    icon: Icons.grass_outlined,
    species: _rabbitOrRodent,
  ),
  Tip(
    'Un cochon d\'Inde ? Vitamine C',
    'Comme nous, il n\'en fabrique pas. Donne-lui chaque jour des légumes frais qui en sont riches, '
        'comme le poivron.',
    theme: TipTheme.food,
    icon: Icons.eco_outlined,
    species: _rodent,
  ),
  Tip(
    'Une eau toujours fraîche',
    'Change-la chaque jour, et rince bien la gamelle ou le biberon. Vérifie aussi que la '
        'bille du biberon ne se bloque pas.',
    theme: TipTheme.food,
    icon: Icons.water_drop_outlined,
    species: _small,
  ),
  Tip(
    'Plus que des graines',
    'Rien que des graines, c\'est trop gras, et il y manque des vitamines. Habitue-le peu à '
        'peu aux granulés, avec un peu de légumes frais.',
    theme: TipTheme.food,
    icon: Icons.eco_outlined,
    species: _bird,
  ),
  Tip(
    'Jamais d\'avocat',
    'Il est toxique pour les oiseaux, tout comme le chocolat. Avant de partager ton assiette, '
        'vérifie que l\'aliment est sans danger.',
    theme: TipTheme.food,
    icon: Icons.no_food_outlined,
    species: _bird,
  ),
  Tip(
    'À chacun son menu',
    'Un furet, une tortue et un gecko n\'ont rien en commun à table. Demande à un véto qui '
        'connaît son espèce quoi lui donner, et combien.',
    theme: TipTheme.food,
    icon: Icons.restaurant_menu_outlined,
    species: _other,
  ),
  Tip(
    'Des repas de petit',
    'Un chiot ou un chaton grandit vite avec un petit ventre. Donne-lui un aliment pour son âge, en '
        'plusieurs petits repas par jour, puis de moins en moins en grandissant.',
    theme: TipTheme.food,
    icon: Icons.schedule_outlined,
    species: _dogOrCat,
    stage: LifeStage.young,
  ),
  Tip(
    'Un grand chien grandit lentement',
    'Trop nourri, un chiot de grande race grandit trop vite, et ses os en souffrent. Prends un '
        'aliment pour chiots de grande race, et demande à ton véto quand passer à celui des '
        'adultes : souvent après un an.',
    theme: TipTheme.food,
    icon: Icons.trending_up_outlined,
    species: _dog,
    stage: LifeStage.young,
  ),
  Tip(
    'Sa gamelle quand il vieillit',
    'Un animal âgé qui bouge moins grossit vite, et un autre maigrit sans bruit. Pèse-le chaque '
        'mois, et demande à ton véto avant de passer à un aliment pour senior : tout dépend de sa '
        'santé.',
    theme: TipTheme.food,
    icon: Icons.balance_outlined,
    species: _dogOrCat,
    stage: LifeStage.senior,
  ),

  // Bien-être
  Tip(
    'Fais-le chasser',
    'Deux ou trois courtes séances de jeu par jour, avec une canne à plumes, le gardent en forme. '
        'Termine en le laissant attraper sa proie.',
    theme: TipTheme.wellbeing,
    icon: Icons.sports_baseball_outlined,
    species: _cat,
  ),
  Tip(
    'Griffer est un besoin',
    'Un griffoir haut et stable, près de l\'endroit où il dort, épargne le canapé : un chat adore '
        's\'étirer et griffer au réveil.',
    theme: TipTheme.wellbeing,
    icon: Icons.weekend_outlined,
    species: _cat,
  ),
  Tip(
    'Une litière de plus',
    'Prévois un bac de plus que de chats, dans des coins calmes, et nettoie-les chaque jour. Un chat '
        'qui se retient ou va ailleurs a peut-être un souci de santé.',
    theme: TipTheme.wellbeing,
    icon: Icons.cleaning_services_outlined,
    species: _cat,
  ),
  Tip(
    'Laisse-le renifler',
    'Suivre une odeur occupe sa tête et l\'apaise. Garde dans chaque balade un moment où c\'est lui '
        'qui choisit le chemin.',
    theme: TipTheme.wellbeing,
    icon: Icons.air_outlined,
    species: _dog,
  ),
  Tip(
    'Ni soleil, ni courant d\'air',
    'Place sa cage à l\'écart des fenêtres et des radiateurs. Lapins et rongeurs souffrent de la '
        'chaleur dès 25 °C environ.',
    theme: TipTheme.wellbeing,
    icon: Icons.wb_sunny_outlined,
    species: _rabbitOrRodent,
  ),
  Tip(
    'Seul à la maison',
    'Habitue-le à rester seul par petites étapes, et pars sans en faire toute une histoire. Un '
        'jouet à mâcher l\'aide à patienter.',
    theme: TipTheme.wellbeing,
    icon: Icons.home_outlined,
    species: _dog,
  ),
  Tip(
    'Un coin rien qu\'à lui',
    'Un chien adulte dort une bonne moitié de la journée, un chiot bien plus. Offre-lui un '
        'endroit calme où personne ne vient le déranger.',
    theme: TipTheme.wellbeing,
    icon: Icons.bed_outlined,
    species: _dog,
  ),
  Tip(
    'Une chasse au trésor',
    'Cache quelques croquettes dans la maison ou dans un tapis de fouille. Les jours de pluie, '
        'dix minutes de recherche le dépensent vraiment.',
    theme: TipTheme.wellbeing,
    icon: Icons.search,
    species: _dog,
  ),
  Tip(
    'À deux, c\'est mieux',
    'Lapins et cochons d\'Inde sont faits pour vivre à plusieurs. Renseigne-toi sur les bonnes '
        'associations avant de lui trouver un compagnon. Un hamster, lui, vit seul.',
    theme: TipTheme.wellbeing,
    icon: Icons.favorite_outline,
    species: _rabbitOrRodent,
  ),
  Tip(
    'Dehors tous les jours',
    'Sors-le de sa cage plusieurs heures par jour, dans une pièce sans câble électrique ni '
        'plante toxique à portée de dents.',
    theme: TipTheme.wellbeing,
    icon: Icons.open_in_full,
    species: _rabbitOrRodent,
  ),
  Tip(
    'Une cachette rien qu\'à lui',
    'Un petit animal qui peut se cacher se sent en sécurité. Prévois-lui un abri loin du '
        'bruit, et laisse-le en sortir quand il veut.',
    theme: TipTheme.wellbeing,
    icon: Icons.cottage_outlined,
    species: {'rabbit', 'rodent', 'other'},
  ),
  Tip(
    'De quoi s\'occuper',
    'Un oiseau s\'ennuie vite. Change ses jouets, donne-lui du bois ou du carton à '
        'déchiqueter, et cache un peu de sa nourriture.',
    theme: TipTheme.wellbeing,
    icon: Icons.toys_outlined,
    species: _bird,
  ),
  Tip(
    'Des nuits complètes',
    'Il lui faut dix à douze heures de calme dans le noir. Un voile posé sur la cage peut '
        'aider, à condition de laisser passer l\'air.',
    theme: TipTheme.wellbeing,
    icon: Icons.bedtime_outlined,
    species: _bird,
  ),
  Tip(
    'L\'heure du bain',
    'Propose-lui une coupelle d\'eau tiède, ou une brume légère : se baigner entretient ses '
        'plumes.',
    theme: TipTheme.wellbeing,
    icon: Icons.bathtub_outlined,
    species: _bird,
  ),
  Tip(
    'Un chiot découvre le monde',
    'Ses trois premiers mois comptent le plus. Fais-lui rencontrer des gens, des bruits et des chiens '
        'bien vaccinés, sans jamais le forcer. Ton véto te dira où l\'emmener avant la fin de ses '
        'vaccins.',
    theme: TipTheme.wellbeing,
    icon: Icons.emoji_people_outlined,
    species: _dog,
    stage: LifeStage.young,
  ),
  Tip(
    'Un chiot propre, pas à pas',
    'Sors-le au réveil, après chaque repas et après le jeu, puis félicite-le dehors. Un accident dans '
        'le salon ? Nettoie sans le gronder : cela prend souvent plusieurs mois.',
    theme: TipTheme.wellbeing,
    icon: Icons.door_front_door_outlined,
    species: _dog,
    stage: LifeStage.young,
  ),
  Tip(
    'Un chiot qui mâchouille tout',
    'Il perd ses dents de lait entre trois et six mois environ, et mâcher le soulage. Donne-lui des '
        'jouets assez souples pour garder la marque de ton ongle, et range les chaussures et les '
        'câbles.',
    theme: TipTheme.wellbeing,
    icon: Icons.extension_outlined,
    species: _dog,
    stage: LifeStage.young,
  ),
  Tip(
    'Tes mains ne sont pas des jouets',
    'Un chaton qui attaque tes doigts fait sourire. Un chat adulte, beaucoup moins. Joue toujours '
        'avec une canne à plumes ou une balle, et ne bouge plus s\'il attrape ta main.',
    theme: TipTheme.wellbeing,
    icon: Icons.pan_tool_outlined,
    species: _cat,
    stage: LifeStage.young,
  ),
  Tip(
    'Une maison pour un vieux chat',
    'Une litière à rebord bas, une marche vers sa place préférée, et ses gamelles au même étage que '
        'son lit : moins il a à sauter, mieux il vit.',
    theme: TipTheme.wellbeing,
    icon: Icons.stairs_outlined,
    species: _cat,
    stage: LifeStage.senior,
  ),
  Tip(
    'Un vieux chien qui glisse',
    'Carrelage et parquet deviennent difficiles pour lui. Pose des tapis antidérapants là où il se '
        'lève, et une rampe stable pour monter en voiture.',
    theme: TipTheme.wellbeing,
    icon: Icons.layers_outlined,
    species: _dog,
    stage: LifeStage.senior,
  ),
  Tip(
    'Plus court, mais plus souvent',
    'Un chien âgé a encore besoin de bouger. Remplace la grande balade par plusieurs petites, à son '
        'rythme, et parle à ton véto s\'il traîne ou s\'il boite.',
    theme: TipTheme.wellbeing,
    icon: Icons.directions_walk_outlined,
    species: _dog,
    stage: LifeStage.senior,
  ),

  // Santé
  Tip(
    'Brosse-lui les dents',
    'Plusieurs fois par semaine, avec un dentifrice pour animaux, tu ralentis le tartre. Jamais avec '
        'le tien : il peut être toxique pour lui.',
    theme: TipTheme.health,
    icon: Icons.clean_hands_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Pas de médicament humain',
    'Le paracétamol peut tuer un chat, et l\'ibuprofène empoisonner un chien. Ne lui donne rien sans '
        'l\'avis de ton véto.',
    theme: TipTheme.health,
    icon: Icons.medication_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Le lys, mortel pour un chat',
    'Une feuille, un peu de pollen ou l\'eau du vase peuvent suffire. N\'en garde pas chez toi, même '
        'en hauteur, et appelle un véto au moindre doute.',
    theme: TipTheme.health,
    icon: Icons.local_florist_outlined,
    species: _cat,
  ),
  Tip(
    'Une pesée par mois',
    'Un poids qui change est souvent le premier signe d\'un souci. Monte sur la balance avec lui, '
        'puis sans lui, et note la différence dans sa fiche.',
    theme: TipTheme.health,
    icon: Icons.monitor_weight_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Trouve un véto pour NAC',
    'Lapins, rongeurs, oiseaux et reptiles demandent des soins particuliers. Vérifie que ton véto '
        'les suit avant d\'en avoir besoin en urgence.',
    theme: TipTheme.health,
    icon: Icons.medical_services_outlined,
    species: _small,
  ),
  Tip(
    'Le véto, même en pleine forme',
    'Une visite par an permet de faire ses rappels et de repérer un souci tôt. Quand il '
        'vieillit, demande à ton véto s\'il en faut deux.',
    theme: TipTheme.health,
    icon: Icons.event_available_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Il boit plus que d\'habitude ?',
    'Une soif qui augmente peut venir des reins, d\'un diabète ou d\'une hormone. Parles-en à '
        'ton véto sans attendre la prochaine visite.',
    theme: TipTheme.health,
    icon: Icons.water_drop_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Il force dans sa litière',
    'Un chat, surtout un mâle, qui va et vient sans réussir à uriner est en danger. Appelle un '
        'véto tout de suite, même la nuit.',
    theme: TipTheme.health,
    icon: Icons.emergency_outlined,
    species: _cat,
  ),
  Tip(
    'Un ventre qui gonfle',
    'Un grand chien au ventre gonflé, qui essaie de vomir sans y arriver, doit voir un véto au '
        'plus vite : son estomac s\'est peut-être tordu.',
    theme: TipTheme.health,
    icon: Icons.emergency_outlined,
    species: _dog,
  ),
  Tip(
    'Des puces ? Traite aussi la maison',
    'Leurs œufs et leurs larves vivent dans les tapis, les paniers et le parquet. Aspire '
        'partout, lave ses couvertures et protège tous les animaux du foyer.',
    theme: TipTheme.health,
    icon: Icons.bug_report_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Vermifuger, mais à quel rythme ?',
    'Cela dépend de son âge, de ses sorties et des enfants à la maison. Demande à ton véto, '
        'puis note la date ici : Pawfolio te rappellera la suivante.',
    theme: TipTheme.health,
    icon: Icons.event_repeat_outlined,
    species: _dogOrCat,
  ),
  Tip(
    'Le numéro des urgences',
    'Repère dès maintenant le véto de garde le plus proche et enregistre son numéro. Le jour '
        'où il le faudra, tu gagneras du temps.',
    theme: TipTheme.health,
    icon: Icons.phone_in_talk_outlined,
  ),
  Tip(
    'Il cache sa douleur',
    'Un lapin ou un rongeur qui ne mange plus, reste prostré ou fait moins de crottes doit '
        'voir un véto dans la journée.',
    theme: TipTheme.health,
    icon: Icons.visibility_outlined,
    species: _rabbitOrRodent,
  ),
  Tip(
    'Surveille ses dents',
    'Celles des lapins et des rongeurs poussent toute la vie. S\'il bave, trie sa nourriture '
        'ou maigrit, fais vérifier sa bouche.',
    theme: TipTheme.health,
    icon: Icons.monitor_heart_outlined,
    species: _rabbitOrRodent,
  ),
  Tip(
    'Plumes gonflées, prudence',
    'Un oiseau malade le cache longtemps. S\'il reste en boule au fond de sa cage, ne mange '
        'plus ou respire mal, appelle un véto le jour même.',
    theme: TipTheme.health,
    icon: Icons.sick_outlined,
    species: _bird,
  ),
  Tip(
    'Loin des poêles antiadhésives',
    'Trop chauffées, elles dégagent des vapeurs qui peuvent tuer un oiseau en quelques '
        'minutes. Garde-le loin de la cuisine, et aère.',
    theme: TipTheme.health,
    icon: Icons.soup_kitchen_outlined,
    species: _bird,
  ),
  Tip(
    'Ses premiers vaccins vont en série',
    'Un chiot ou un chaton en reçoit plusieurs, à quelques semaines d\'intervalle : il n\'est bien '
        'protégé qu\'à la fin. Note la date du prochain dans sa fiche pour ne pas la laisser passer.',
    theme: TipTheme.health,
    icon: Icons.vaccines_outlined,
    species: _dogOrCat,
    stage: LifeStage.young,
  ),
  Tip(
    'Petit, on vermifuge plus souvent',
    'Chiots et chatons attrapent des vers très tôt. Les vétos conseillent un vermifuge par mois '
        'jusqu\'à six mois, puis selon son mode de vie. Le tien te dira lequel, et combien.',
    theme: TipTheme.health,
    icon: Icons.calendar_month_outlined,
    species: _dogOrCat,
    stage: LifeStage.young,
  ),
  Tip(
    'Sa puce est obligatoire',
    'En France, un chien doit être identifié avant quatre mois, et un chat avant sept mois. C\'est '
        'aussi ce qui permet de te le rendre s\'il se perd.',
    theme: TipTheme.health,
    icon: Icons.qr_code_2_outlined,
    species: _dogOrCat,
    stage: LifeStage.young,
  ),
  Tip(
    'Un chaton grandit vite',
    'Les premières chaleurs peuvent arriver dès quatre mois. Parle de la stérilisation à ton véto à '
        'cet âge-là, pour une femelle comme pour un mâle.',
    theme: TipTheme.health,
    icon: Icons.hourglass_bottom_outlined,
    species: _cat,
    stage: LifeStage.young,
  ),
  Tip(
    'Range les fils et les élastiques',
    'Ficelle, laine, ruban : avalés par un chaton, ils peuvent bloquer son intestin. S\'il en '
        'dépasse un bout, ne tire pas dessus et appelle un véto tout de suite.',
    theme: TipTheme.health,
    icon: Icons.gesture_outlined,
    species: _cat,
    stage: LifeStage.young,
  ),
  Tip(
    'Avec l\'âge, deux visites par an',
    'Pour un chien ou un chat âgé, beaucoup de vétos conseillent un bilan tous les six mois : une '
        'année est longue à son âge, et un souci trouvé tôt se soigne mieux.',
    theme: TipTheme.health,
    icon: Icons.event_note_outlined,
    species: _dogOrCat,
    stage: LifeStage.senior,
  ),
  Tip(
    'Il a l\'air perdu la nuit ?',
    'Un animal âgé qui tourne en rond, appelle la nuit ou se perd chez toi ne fait pas de caprice. '
        'Parles-en à ton véto : cela se soulage souvent, et une douleur peut se cacher derrière.',
    theme: TipTheme.health,
    icon: Icons.explore_outlined,
    species: _dogOrCat,
    stage: LifeStage.senior,
  ),
  Tip(
    'Un vieux chat qui ne saute plus',
    'Il hésite, choisit des endroits plus bas, se toilette moins ? Ce n\'est pas seulement l\'âge : '
        'il a peut-être mal. Filme-le chez toi, et montre la vidéo à ton véto.',
    theme: TipTheme.health,
    icon: Icons.videocam_outlined,
    species: _cat,
    stage: LifeStage.senior,
  ),
  Tip(
    'Il mange bien, mais il maigrit',
    'Chez un chat âgé, ce n\'est jamais normal. Prends rendez-vous sans attendre : une prise de sang '
        'aide souvent à trouver pourquoi.',
    theme: TipTheme.health,
    icon: Icons.trending_down_outlined,
    species: _cat,
    stage: LifeStage.senior,
  ),
  Tip(
    'Regarde ses griffes',
    'Un vieux chat les use et les rentre moins bien. Trop longues, elles peuvent s\'enfoncer dans ses '
        'coussinets : jette un œil chaque semaine, et demande à ton véto de te montrer comment les '
        'couper.',
    theme: TipTheme.health,
    icon: Icons.content_cut_outlined,
    species: _cat,
    stage: LifeStage.senior,
  ),

  // Saison
  Tip(
    'Le test du trottoir',
    'Pose le dos de ta main sur le bitume : si tu ne tiens pas cinq secondes, il est trop chaud '
        'pour ses coussinets. Sors-le tôt le matin ou tard le soir.',
    theme: TipTheme.season,
    icon: Icons.back_hand_outlined,
    species: _dog,
    months: _warmMonths,
  ),
  Tip(
    'Coup de chaleur : agis vite',
    'S\'il halète très fort, bave ou titube, mets-le à l\'ombre, mouille-le aussitôt à l\'eau '
        'fraîche en l\'éventant, et appelle un véto.',
    theme: TipTheme.season,
    icon: Icons.thermostat_outlined,
    species: _dogOrCat,
    months: _warmMonths,
  ),
  Tip(
    'Gare aux épillets',
    'Ces herbes sèches se glissent dans les oreilles, le nez et entre les doigts. Inspecte-le après '
        'chaque balade dans les herbes hautes.',
    theme: TipTheme.season,
    icon: Icons.grass_outlined,
    species: _dog,
    months: _warmMonths,
  ),
  Tip(
    'La chasse aux tiques',
    'Après une sortie, passe les doigts dans son pelage, surtout autour des oreilles et du cou. Une '
        'tique se retire avec un crochet, en tournant, sans éther ni huile.',
    theme: TipTheme.season,
    icon: Icons.bug_report_outlined,
    species: _dogOrCat,
    months: {3, 4, 5, 6, 7, 8, 9, 10, 11},
  ),
  Tip(
    'Du sel sur les pattes',
    'L\'hiver, rince ses pattes à l\'eau tiède en rentrant : le sel de déneigement irrite ses '
        'coussinets, et il l\'avale en se léchant.',
    theme: TipTheme.season,
    icon: Icons.ac_unit_outlined,
    species: _dog,
    months: {12, 1, 2},
  ),
  Tip(
    'Feux d\'artifice et pétards',
    'Prépare-lui une pièce calme, volets fermés, avec une musique douce et sa couverture. S\'il '
        'panique à chaque fois, parles-en à ton véto bien à l\'avance.',
    theme: TipTheme.season,
    icon: Icons.celebration_outlined,
    species: _dogOrCat,
    months: {12, 6, 7},
  ),
  Tip(
    'La saison de la mue',
    'Au printemps et à l\'automne, brosse-le presque chaque jour : il avale moins de poils, et '
        'le canapé s\'en porte mieux.',
    theme: TipTheme.season,
    icon: Icons.brush_outlined,
    species: _dogOrCat,
    months: {3, 4, 5, 9, 10, 11},
  ),
  Tip(
    'Les chenilles processionnaires',
    'À la fin de l\'hiver et au printemps, elles descendent des pins en file. Leurs poils '
        'brûlent la langue : s\'il y a touché, rince à l\'eau sans frotter et file chez le '
        'véto.',
    theme: TipTheme.season,
    icon: Icons.forest_outlined,
    species: _dog,
    months: {1, 2, 3, 4, 5},
  ),
  Tip(
    'Fenêtres ouvertes, chat en danger',
    'Aux beaux jours, les chutes se multiplient, même du premier étage. Pose un filet au '
        'balcon, et méfie-toi des fenêtres basculantes.',
    theme: TipTheme.season,
    icon: Icons.window_outlined,
    species: _cat,
    months: {4, 5, 6, 7, 8, 9},
  ),
  Tip(
    'L\'antigel, un poison sucré',
    'Son goût peut les attirer, et une petite quantité suffit à les tuer. Essuie la moindre '
        'flaque au garage, et appelle un véto aussitôt s\'il en a léché.',
    theme: TipTheme.season,
    icon: Icons.dangerous_outlined,
    species: _dogOrCat,
    months: {11, 12, 1, 2},
  ),
  Tip(
    'Tape sur le capot',
    'Quand il fait froid, des chats se glissent près du moteur encore chaud. Un petit coup sur '
        'le capot avant de démarrer leur laisse le temps de filer.',
    theme: TipTheme.season,
    icon: Icons.directions_car_outlined,
    species: _cat,
    months: {11, 12, 1, 2},
  ),
  Tip(
    'La table des fêtes',
    'Chocolat, os de volaille, raisins secs, sauce à l\'oignon : mets les restes et la '
        'poubelle hors de sa portée, et préviens tes invités.',
    theme: TipTheme.season,
    icon: Icons.dinner_dining_outlined,
    species: _dogOrCat,
    months: {12, 1},
  ),
  Tip(
    'Un sapin sans danger',
    'Une guirlande ou une ficelle avalée peut bloquer l\'intestin. Accroche les décorations en '
        'hauteur, et cale bien le pied du sapin.',
    theme: TipTheme.season,
    icon: Icons.park_outlined,
    species: _dogOrCat,
    months: {12, 1},
  ),
  Tip(
    'Gare aux mouches',
    'L\'été, des mouches peuvent pondre dans le pelage souillé d\'un lapin. Vérifie son '
        'arrière-train chaque jour et garde sa litière propre.',
    theme: TipTheme.season,
    icon: Icons.bug_report_outlined,
    species: _rabbit,
    months: {5, 6, 7, 8, 9},
  ),
  Tip(
    'Un lapin en pleine mue',
    'Au printemps et à l\'automne, brosse-le souvent : il ne peut pas vomir les poils qu\'il '
        'avale. Du foin à volonté aide à les évacuer.',
    theme: TipTheme.season,
    icon: Icons.brush_outlined,
    species: _rabbit,
    months: {3, 4, 5, 9, 10, 11},
  ),
  Tip(
    'L\'hiver au clapier',
    'Un lapin craint plus l\'humidité et le vent que le froid. Isole son clapier, double la '
        'paille et vérifie que son eau n\'a pas gelé.',
    theme: TipTheme.season,
    icon: Icons.ac_unit_outlined,
    species: _rabbit,
    months: {11, 12, 1, 2},
  ),
  Tip(
    'De l\'ombre toute la journée',
    'Le soleil tourne, et une cage en plein soleil devient vite un four. Vérifie qu\'il lui '
        'reste toujours de l\'ombre et de l\'eau.',
    theme: TipTheme.season,
    icon: Icons.wb_sunny_outlined,
    species: _small,
    months: _warmMonths,
  ),
  Tip(
    'À l\'abri des courants d\'air',
    'Quand le chauffage reprend, éloigne sa cage des fenêtres, des portes et des radiateurs : '
        'les écarts de température le fatiguent.',
    theme: TipTheme.season,
    icon: Icons.air_outlined,
    species: _small,
    months: {10, 11, 12, 1, 2, 3, 4},
  ),
  Tip(
    'Une tortue qui hiberne',
    'Fais-la examiner à l\'automne : une tortue malade ou trop maigre ne doit pas hiberner. '
        'Le véto te dira aussi quand arrêter de la nourrir.',
    theme: TipTheme.season,
    icon: Icons.nights_stay_outlined,
    species: _other,
    months: {9, 10, 11},
  ),
];

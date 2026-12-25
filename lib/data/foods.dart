/// Who says so. Every answer below has one: nothing here comes from memory, and what no
/// source could settle is left out.
enum FoodSource {
  msd('Manuel vétérinaire MSD'),
  aspca('ASPCA'),
  akc('American Kennel Club'),
  vca('VCA Animal Hospitals'),
  petMd('PetMD'),
  catsProtection('Cats Protection'),
  pdsa('PDSA'),
  rspca('RSPCA'),
  woodgreen('Woodgreen'),
  rabbitWelfare('Rabbit Welfare Association');

  const FoodSource(this.label);

  final String label;
}

/// When these answers were last compared with their sources.
const foodsCheckedOn = 'décembre 2026';

enum FoodVerdict {
  fine(food: 'Oui, un peu', plant: 'Sans danger'),
  avoid(food: 'À éviter', plant: 'À éviter'),
  dangerous(food: 'Dangereux', plant: 'Toxique');

  const FoodVerdict({required this.food, required this.plant});

  final String food;
  final String plant;
}

/// What eating it does to one species, never how much would be needed for that: such a
/// number would be taken as a permission.
class FoodAnswer {
  const FoodAnswer.fine(this.source, this.text) : verdict = FoodVerdict.fine;
  const FoodAnswer.avoid(this.source, this.text) : verdict = FoodVerdict.avoid;
  const FoodAnswer.dangerous(this.source, this.text) : verdict = FoodVerdict.dangerous;

  final FoodVerdict verdict;
  final FoodSource source;
  final String text;
}

/// Something a pet may put its teeth in, and what is known of it.
class Food {
  const Food(this.name, this.answers, {this.isPlant = false, this.alsoCalled = ''});

  final String name;

  /// By species. One that is missing is not known to be safe: no source was found.
  final Map<String, FoodAnswer> answers;

  /// At home or in the garden, rather than on a plate.
  final bool isPlant;

  /// Other words to find it by.
  final String alsoCalled;

  String labelOf(FoodVerdict verdict) => isPlant ? verdict.plant : verdict.food;

  /// Whether every word of [query] starts one of its names, whatever the accents and the
  /// plural. "ail" must not find "volaille".
  bool matches(String query) {
    final names = _words('$name $alsoCalled');
    final wanted = _words(query).where((word) => !_articles.contains(word));
    return wanted.isNotEmpty &&
        wanted.every((word) => names.any((name) => name.startsWith(_singular(word))));
  }
}

const _articles = {'le', 'la', 'les', 'l', 'un', 'une', 'du', 'de', 'des', 'd', 'a', 'au', 'aux'};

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

List<String> _words(String text) =>
    plainText(text).split(RegExp('[^a-z0-9]+')).where((word) => word.isNotEmpty).toList();

String _singular(String word) =>
    word.length > 3 && (word.endsWith('s') || word.endsWith('x'))
        ? word.substring(0, word.length - 1)
        : word;

/// Those that answer [query], or all of them without one, in alphabetical order.
List<Food> searchFoods(String query) {
  final found = [
    for (final food in foods)
      if (query.trim().isEmpty || food.matches(query)) food,
  ];
  return found..sort((a, b) => plainText(a.name).compareTo(plainText(b.name)));
}

/// The species there are answers for. "Autre" can be anything from a snake to a hen.
const foodSpecies = {'dog', 'cat', 'rabbit', 'rodent', 'bird'};

const _msd = FoodSource.msd;
const _aspca = FoodSource.aspca;
const _akc = FoodSource.akc;
const _vca = FoodSource.vca;
const _petMd = FoodSource.petMd;
const _cats = FoodSource.catsProtection;
const _pdsa = FoodSource.pdsa;
const _rspca = FoodSource.rspca;
const _woodgreen = FoodSource.woodgreen;
const _rabbits = FoodSource.rabbitWelfare;

const foods = [
  // What is dangerous to at least one of them.
  Food('Chocolat', alsoCalled: 'cacao', {
    'dog': .dangerous(_msd, 'Plus il est noir, plus il est dangereux.'),
    'cat': .dangerous(_cats, 'Un tout petit morceau peut déjà le rendre très malade.'),
    'rabbit': .dangerous(_msd, 'Toxique pour lui, comme pour les chiens et les chats.'),
    'rodent': .dangerous(_rspca, 'Toxique pour les rongeurs : il peut donner des convulsions.'),
    'bird': .dangerous(_vca, 'À ne jamais lui donner, quelle que soit la quantité.'),
  }),
  Food('Raisin', alsoCalled: 'raisins secs', {
    'dog': .dangerous(_msd, 'Frais ou sec, il peut abîmer gravement ses reins.'),
    'cat': .dangerous(_cats, 'Frais ou sec, même un peu, il peut abîmer gravement ses reins.'),
    'rabbit': .fine(_pdsa, 'Frais seulement, et rarement : c\'est très sucré.'),
    'rodent': .dangerous(_rspca, 'Il peut être toxique pour les rongeurs.'),
    'bird': .fine(_rspca, 'Frais, en petite quantité.'),
  }),
  Food('Oignon, ail, poireau', alsoCalled: 'échalote ciboulette', {
    'dog': .dangerous(_msd, 'Crus, cuits ou en poudre, ils détruisent ses globules rouges.'),
    'cat': .dangerous(
      _msd,
      'Crus, cuits ou en poudre. Le chat y est encore plus sensible que le chien.',
    ),
    'rabbit': .dangerous(_rspca, 'Toxiques pour lui, même cuits.'),
    'rodent': .dangerous(_rspca, 'Toxiques, même cuits. N\'en donne à aucun rongeur.'),
    'bird': .dangerous(_vca, 'Ils peuvent abîmer ses globules rouges.'),
  }),
  Food('Guacamole', {
    'dog': .dangerous(_akc, 'Il contient souvent de l\'oignon et de l\'ail, toxiques pour lui.'),
    'cat': .dangerous(_msd, 'Il contient souvent de l\'oignon et de l\'ail, toxiques pour lui.'),
    'rabbit': .dangerous(_msd, 'L\'avocat est toxique pour lui.'),
    'rodent': .dangerous(_msd, 'L\'avocat est toxique pour le cochon d\'Inde.'),
    'bird': .dangerous(_msd, 'L\'avocat est toxique pour lui.'),
  }),
  Food('Avocat', {
    'dog': .avoid(_msd, 'Il y résiste plutôt bien, mais le noyau peut bloquer ses intestins.'),
    'cat': .avoid(_aspca, 'Il fait partie des aliments déconseillés aux animaux.'),
    'rabbit': .dangerous(_msd, 'Le fruit comme les feuilles s\'attaquent au cœur.'),
    'rodent': .dangerous(_msd, 'Le cochon d\'Inde y est sensible : il s\'attaque au cœur.'),
    'bird': .dangerous(_msd, 'Un petit morceau peut suffire à le tuer.'),
  }),
  Food('Xylitol', alsoCalled: 'chewing-gum bonbon sans sucre édulcorant e967', {
    'dog': .dangerous(
      _msd,
      'Cet édulcorant des chewing-gums et bonbons sans sucre fait chuter son sucre dans '
      'le sang, et peut détruire son foie.',
    ),
    'cat': .avoid(_aspca, 'Le danger est surtout connu chez le chien. Ne prends pas le risque.'),
  }),
  Food('Café, thé', alsoCalled: 'caféine cola boisson énergisante', {
    'dog': .dangerous(_msd, 'La caféine agit comme le chocolat, sur le cœur et les nerfs.'),
    'cat': .dangerous(_vca, 'La caféine agit comme le chocolat, sur le cœur et les nerfs.'),
    'rabbit': .dangerous(_msd, 'La caféine est dangereuse pour lui.'),
    'rodent': .dangerous(_petMd, 'La caféine est toxique pour les petits animaux.'),
    'bird': .dangerous(
      _vca,
      'À ne jamais lui donner, comme toutes les boissons avec de la caféine.',
    ),
  }),
  Food('Alcool', alsoCalled: 'vin bière apéritif', {
    'dog': .dangerous(_aspca, 'Ne laisse pas de verre à sa portée.'),
    'cat': .dangerous(_aspca, 'Ne laisse pas de verre à sa portée.'),
    'bird': .dangerous(_vca, 'À ne jamais lui donner.'),
  }),
  Food('Noix de macadamia', {
    'dog': .dangerous(_msd, 'Il devient faible et marche mal, dans les heures qui suivent.'),
    'cat': .avoid(_msd, 'Seul le chien est connu pour en tomber malade. Ne prends pas le risque.'),
  }),
  Food('Noix, amandes, noisettes', alsoCalled: 'fruits à coque pistache cajou', {
    'dog': .avoid(_akc, 'Trop gras pour lui. Moisies, les noix peuvent même le tuer.'),
    'cat': .avoid(_aspca, 'Trop gras : elles peuvent enflammer son pancréas.'),
    'rodent': .dangerous(
      _pdsa,
      'Les noix peuvent être toxiques pour le rat, et les amandes pour le hamster.',
    ),
  }),
  Food('Pâte à pain ou à pizza, crue', alsoCalled: 'levure', {
    'dog': .dangerous(_msd, 'Elle gonfle dans son ventre et y produit de l\'alcool.'),
    'cat': .dangerous(_aspca, 'La pâte levée crue est dangereuse pour les animaux.'),
  }),
  Food('Os', alsoCalled: 'os cuits de poulet côtelette carcasse', {
    'dog': .dangerous(_akc, 'Cuits, ils cassent en éclats qui blessent la gorge et les intestins.'),
    'cat': .dangerous(
      _cats,
      'Cuits, ils cassent en éclats qui peuvent l\'étouffer ou le blesser. Crus, évite aussi.',
    ),
  }),
  Food('Champignons', {
    'dog': .avoid(
      _akc,
      'Ceux du commerce passent, sans sauce. Jamais un champignon sauvage : certains sont mortels.',
    ),
    'cat': .dangerous(
      _vca,
      'Jamais un champignon sauvage : certains sont mortels. Pour ceux du commerce, on ne sait pas.',
    ),
  }),
  Food('Rhubarbe', {
    'dog': .dangerous(_aspca, 'La plante est toxique pour lui : elle peut abîmer ses reins.'),
    'cat': .dangerous(_aspca, 'La plante est toxique pour lui.'),
    'rabbit': .dangerous(
      _msd,
      'Toxique, surtout les feuilles. Ne lui donne pas les tiges non plus.',
    ),
    'rodent': .dangerous(_rspca, 'Elle peut être toxique pour les rongeurs.'),
    'bird': .dangerous(_vca, 'Les feuilles peuvent tuer, même en très petite quantité.'),
  }),
  Food('Pomme de terre', alsoCalled: 'patate frites purée', {
    'dog': .fine(_petMd, 'Cuite, sans peau ni sel. Jamais crue, verte ou germée. Pas de frites.'),
    'cat': .fine(_petMd, 'Cuite, sans peau ni sel. Jamais crue, verte ou germée. Pas de frites.'),
    'rabbit': .dangerous(
      _msd,
      'Ni crue, ni cuite. Les germes, les parties vertes et les feuilles sont toxiques.',
    ),
    'rodent': .dangerous(
      _rspca,
      'Elle peut être toxique pour le cochon d\'Inde. Jamais crue pour un hamster.',
    ),
  }),
  Food('Patate douce', {
    'dog': .fine(_akc, 'Cuite et sans peau, sans rien d\'autre. Jamais crue.'),
    'cat': .fine(_petMd, 'Cuite et sans rien d\'autre, un tout petit morceau.'),
    'rabbit': .dangerous(
      _msd,
      'Ni crue, ni cuite : le manuel MSD la classe parmi ce qui lui est toxique.',
    ),
    'bird': .fine(_vca, 'Elle fait partie des légumes conseillés.'),
  }),
  Food('Chips, biscuits apéritifs', alsoCalled: 'sel salé cacahuètes bretzel crackers', {
    'dog': .dangerous(_akc, 'Beaucoup de sel peut l\'empoisonner.'),
    'cat': .avoid(_petMd, 'Trop gras et trop salé pour lui.'),
    'rabbit': .avoid(_msd, 'Trop gras et trop salé pour lui.'),
    'bird': .avoid(_vca, 'Trop salé pour lui.'),
  }),
  Food('Cerise', {
    'dog': .avoid(_akc, 'Le noyau, la queue et les feuilles contiennent du cyanure.'),
    'cat': .avoid(_aspca, 'Le noyau, la queue et les feuilles contiennent du cyanure.'),
    'bird': .fine(_vca, 'Toujours sans le noyau.'),
  }),

  // Meat, fish, dairy and cereals.
  Food('Poulet, dinde', alsoCalled: 'volaille viande blanche', {
    'dog': .fine(_petMd, 'Cuit, sans os, ni peau, ni assaisonnement.'),
    'cat': .fine(_cats, 'Cuit, sans os, ni peau, ni assaisonnement.'),
  }),
  Food('Viande crue', alsoCalled: 'poisson cru steak haché tartare sushi', {
    'dog': .avoid(_aspca, 'Elle peut contenir des bactéries dangereuses. Le poisson cru aussi.'),
    'cat': .avoid(
      _cats,
      'Elle peut contenir des bactéries et des parasites. Le poisson cru aussi.',
    ),
  }),
  Food('Thon, saumon', alsoCalled: 'poisson', {
    'dog': .fine(
      _akc,
      'Bien cuit, jamais cru, sans arêtes ni sel. Rarement pour le thon, qui contient du mercure.',
    ),
    'cat': .fine(
      _cats,
      'Cuit, sans arêtes ni sel. Rarement pour le thon, qui contient du mercure.',
    ),
  }),
  Food('Jambon, charcuterie', alsoCalled: 'saucisson saucisse lardons', {
    'dog': .avoid(_akc, 'Ce n\'est pas toxique, mais bien trop gras et trop salé.'),
    'cat': .avoid(_petMd, 'Très salé, et souvent préparé avec de l\'ail ou de l\'oignon.'),
  }),
  Food('Œuf', alsoCalled: 'omelette', {
    'dog': .fine(_akc, 'Bien cuit, sans sel ni matière grasse.'),
    'cat': .fine(_petMd, 'Bien cuit, sans sel ni matière grasse. Jamais cru.'),
    'bird': .fine(_vca, 'Cuit, un tout petit morceau de temps en temps.'),
  }),
  Food('Lait', alsoCalled: 'crème', {
    'dog': .avoid(_akc, 'Beaucoup de chiens le digèrent mal. L\'eau lui suffit.'),
    'cat': .avoid(_cats, 'La plupart des chats le digèrent mal. L\'eau lui suffit.'),
    'bird': .avoid(_vca, 'Les oiseaux ne digèrent pas le lait.'),
  }),
  Food('Fromage', alsoCalled: 'bleu roquefort', {
    'dog': .fine(
      _akc,
      'Un petit morceau peu gras, s\'il digère bien le lait. Jamais de bleu, ni de fromage à l\'ail.',
    ),
    'cat': .avoid(_cats, 'La plupart des chats digèrent mal le lait, même en fromage.'),
    'bird': .avoid(_vca, 'Les oiseaux ne digèrent pas le lait.'),
  }),
  Food('Pain', alsoCalled: 'baguette biscotte', {
    'dog': .fine(_akc, 'Bien cuit et nature. Il ne lui apporte pas grand-chose.'),
    'rabbit': .avoid(_rspca, 'Il ne convient pas au lapin, comme toutes les céréales.'),
    'rodent': .avoid(_petMd, 'Les céréales ne conviennent pas au cochon d\'Inde : trop d\'amidon.'),
  }),
  Food('Riz', {
    'dog': .fine(_petMd, 'Cuit à l\'eau, sans sel ni sauce.'),
  }),
  Food('Beurre de cacahuète', {
    'dog': .fine(_akc, 'De temps en temps, et seulement sans xylitol : lis bien l\'étiquette.'),
  }),

  // Fruit.
  Food('Pomme', {
    'dog': .fine(_akc, 'Sans le trognon ni les pépins, qui contiennent du cyanure.'),
    'cat': .fine(_petMd, 'Sans le trognon ni les pépins, qui contiennent du cyanure.'),
    'rabbit': .fine(_pdsa, 'Rarement, c\'est sucré. Sans les pépins, toxiques pour lui.'),
    'rodent': .fine(_rspca, 'Rarement, c\'est sucré. Sans les pépins, toxiques pour lui.'),
    'bird': .fine(_rspca, 'Sans les pépins, qui peuvent être toxiques pour lui.'),
  }),
  Food('Poire', {
    'dog': .fine(_akc, 'Sans le trognon ni les pépins, qui contiennent du cyanure.'),
    'rabbit': .fine(_pdsa, 'Rarement, c\'est sucré. Sans les pépins.'),
    'rodent': .fine(_pdsa, 'Rarement, c\'est sucré. Sans les pépins.'),
    'bird': .fine(_vca, 'Sans les pépins.'),
  }),
  Food('Banane', {
    'dog': .fine(_akc, 'De temps en temps : c\'est très sucré.'),
    'cat': .fine(_petMd, 'Une fine rondelle, rarement : c\'est très sucré.'),
    'rabbit': .fine(_rabbits, 'Rarement, et plutôt verte : c\'est très sucré.'),
    'rodent': .fine(
      _woodgreen,
      'Un petit morceau, rarement, pour le rat ou le hamster. Trop sucrée pour le cochon d\'Inde.',
    ),
    'bird': .fine(_vca, 'En petite quantité : c\'est très sucré.'),
  }),
  Food('Fraise', {
    'dog': .fine(_akc, 'Lavée, sans la queue, coupée en morceaux.'),
    'cat': .fine(_petMd, 'Lavée, sans la queue, un petit morceau.'),
    'rabbit': .fine(_pdsa, 'Rarement : c\'est sucré.'),
    'rodent': .fine(
      _woodgreen,
      'Un petit morceau, rarement, pour le rat ou le hamster. Pas pour le cochon d\'Inde.',
    ),
    'bird': .fine(_vca, 'Lavée, en petite quantité.'),
  }),
  Food('Myrtille', {
    'dog': .fine(_akc, 'Lavée, en petite quantité.'),
    'cat': .fine(_petMd, 'Lavée, en petite quantité.'),
    'rabbit': .fine(_rabbits, 'Rarement : c\'est sucré.'),
    'rodent': .fine(
      _woodgreen,
      'Pour le hamster, rarement : c\'est sucré. Pas pour le cochon d\'Inde.',
    ),
    'bird': .fine(_rspca, 'Lavée, en petite quantité.'),
  }),
  Food('Melon, pastèque', {
    'dog': .fine(_akc, 'Sans l\'écorce ni les pépins, qui peuvent bloquer ses intestins.'),
    'cat': .fine(_petMd, 'Sans l\'écorce ni les pépins, un petit morceau.'),
    'rabbit': .fine(_rabbits, 'Rarement : c\'est sucré. La pastèque, sans les pépins.'),
    'rodent': .fine(_pdsa, 'Du melon, un petit morceau, rarement : c\'est sucré.'),
    'bird': .fine(_vca, 'Du melon, en petite quantité, sans les pépins.'),
  }),
  Food('Orange', alsoCalled: 'agrumes', {
    'dog': .fine(_akc, 'Un peu de chair, sans la peau, ni les pépins, ni le jus.'),
    'cat': .avoid(_petMd, 'La peau et les huiles des agrumes sont mauvaises pour lui.'),
    'rodent': .avoid(
      _pdsa,
      'Elle peut être toxique pour le rat. Évite aussi pour les autres rongeurs.',
    ),
    'bird': .fine(_vca, 'Un peu, mais pas pour un mainate ni un toucan.'),
  }),
  Food('Citron, pamplemousse', alsoCalled: 'agrumes citron vert', {
    'dog': .avoid(_akc, 'Le jus de citron et les peaux sont toxiques pour lui.'),
    'cat': .avoid(_petMd, 'La peau et les huiles des agrumes sont mauvaises pour lui.'),
    'rodent': .avoid(
      _pdsa,
      'Ils peuvent être toxiques pour le rat, et sont trop acides pour les autres.',
    ),
  }),
  Food('Pêche, mangue', {
    'dog': .fine(_akc, 'Sans le noyau, qui contient du cyanure. Pèle la mangue.'),
    'bird': .fine(_vca, 'Toujours sans le noyau.'),
  }),
  Food('Ananas', {
    'dog': .fine(_akc, 'Frais, sans la peau ni le cœur. Pas en boîte : trop de sirop.'),
  }),
  Food('Kiwi', {
    'dog': .fine(_akc, 'Pelé et coupé. Entier, il peut s\'étouffer.'),
  }),
  Food('Noix de coco', alsoCalled: 'lait de coco', {
    'dog': .fine(_akc, 'Un peu de chair nature. Jamais la coque : c\'est dangereux.'),
    'cat': .avoid(_aspca, 'La chair et le lait peuvent lui donner la diarrhée.'),
    'rodent': .avoid(_woodgreen, 'Elle ne convient pas au cochon d\'Inde.'),
  }),

  // Vegetables and herbs.
  Food('Carotte', alsoCalled: 'fanes', {
    'dog': .fine(_akc, 'En petits morceaux, crue ou cuite.'),
    'cat': .fine(_petMd, 'Cuite, écrasée ou en tout petits morceaux.'),
    'rabbit': .fine(_rabbits, 'Rarement, c\'est sucré. Les fanes sont bien meilleures pour lui.'),
    'rodent': .fine(_rspca, 'Un petit morceau, rarement : c\'est sucré.'),
    'bird': .fine(_rspca, 'Elle fait partie des légumes conseillés.'),
  }),
  Food('Concombre', {
    'dog': .fine(_akc, 'En morceaux. Pas de cornichons.'),
    'cat': .fine(_petMd, 'Nature, en petits dés.'),
    'rabbit': .fine(_rabbits, 'En petite quantité.'),
    'rodent': .fine(_rspca, 'En petite quantité. Plus souvent pour le cochon d\'Inde.'),
    'bird': .fine(_vca, 'En petite quantité.'),
  }),
  Food('Courgette', {
    'dog': .fine(_akc, 'Nature, en petits morceaux.'),
    'rabbit': .fine(_rabbits, 'En petite quantité.'),
    'rodent': .fine(_pdsa, 'En petite quantité.'),
    'bird': .fine(_vca, 'En petite quantité.'),
  }),
  Food('Potiron, courge', alsoCalled: 'potimarron citrouille butternut', {
    'dog': .fine(_petMd, 'Cuit et nature. Jamais cru.'),
    'cat': .fine(_petMd, 'Cuit et nature. Jamais cru.'),
    'rodent': .fine(_woodgreen, 'En petite quantité.'),
    'bird': .fine(_vca, 'Il fait partie des légumes conseillés.'),
  }),
  Food('Haricots verts', {
    'dog': .fine(_akc, 'Sans sel, ni beurre, ni ail.'),
    'cat': .fine(_petMd, 'Sans la queue, ni sel, ni beurre.'),
    'rabbit': .avoid(
      _msd,
      'Beaucoup de haricots crus sont toxiques pour lui, et les avis divergent pour ceux-ci.',
    ),
    'rodent': .avoid(_petMd, 'Les haricots sont déconseillés au cochon d\'Inde : trop d\'amidon.'),
  }),
  Food('Petits pois', {
    'dog': .fine(_akc, 'Frais ou surgelés. Pas en boîte : trop salés.'),
    'cat': .fine(_petMd, 'Bien cuits, en petite quantité.'),
    'rodent': .avoid(
      _petMd,
      'Déconseillés au cochon d\'Inde : trop d\'amidon. Un rat ou un hamster peut en manger un peu.',
    ),
    'bird': .fine(_rspca, 'Ils font partie des légumes conseillés.'),
  }),
  Food('Brocoli, chou', alsoCalled: 'chou-fleur', {
    'dog': .fine(_akc, 'Plutôt cuit, un petit morceau : il peut donner des gaz.'),
    'cat': .fine(
      _petMd,
      'Du brocoli cuit, un petit morceau. Pour les autres choux, on ne sait pas.',
    ),
    'rabbit': .fine(_rabbits, 'En petite quantité, en variant : il peut donner des gaz.'),
    'rodent': .fine(_rspca, 'De temps en temps.'),
    'bird': .fine(_rspca, 'Le brocoli fait partie des légumes conseillés.'),
  }),
  Food('Épinards', {
    'dog': .avoid(_akc, 'Pas toxiques, mais ils gênent l\'absorption du calcium.'),
    'cat': .fine(_petMd, 'Un tout petit peu, nature. Jamais s\'il a déjà eu des calculs.'),
    'rabbit': .fine(_rabbits, 'De temps en temps seulement : ils sont riches en oxalates.'),
    'rodent': .fine(_rspca, 'Rarement, et très peu : trop de calcium peut donner des calculs.'),
    'bird': .fine(_vca, 'En petite quantité.'),
  }),
  Food('Salade', alsoCalled: 'laitue romaine iceberg', {
    'rabbit': .fine(_vca, 'De la romaine, en petite quantité. Jamais d\'iceberg.'),
    'rodent': .avoid(
      _pdsa,
      'Jamais pour le rat ni la souris. Pour le cochon d\'Inde, jamais d\'iceberg.',
    ),
    'bird': .fine(_vca, 'Plutôt de la romaine : l\'iceberg ne le nourrit pas.'),
  }),
  Food('Tomate', {
    'dog': .avoid(
      _akc,
      'Mûre, elle passe. La tige, les feuilles et les tomates vertes sont toxiques.',
    ),
    'cat': .avoid(
      _petMd,
      'Mûre, elle passe. La tige, les feuilles et les tomates vertes sont toxiques.',
    ),
    'rabbit': .fine(_rabbits, 'Mûre, de temps en temps. Jamais la tige ni les feuilles.'),
    'rodent': .fine(
      _woodgreen,
      'Mûre, et seulement pour le cochon d\'Inde. Jamais la tige ni les feuilles.',
    ),
  }),
  Food('Poivron', {
    'dog': .fine(_akc, 'Sans la queue ni les graines, un petit morceau.'),
    'rabbit': .fine(_rabbits, 'Sans la queue, ni les graines, ni le blanc.'),
    'rodent': .fine(
      _rspca,
      'Jamais de piment. Il est riche en vitamine C, utile au cochon d\'Inde.',
    ),
    'bird': .fine(_vca, 'Il fait partie des légumes conseillés.'),
  }),
  Food('Céleri', {
    'dog': .fine(_akc, 'En petits morceaux.'),
    'rabbit': .fine(_rabbits, 'En petite quantité.'),
    'rodent': .fine(_rspca, 'Pour le cochon d\'Inde. Un hamster peut s\'étouffer avec les fils.'),
  }),
  Food('Maïs', {
    'dog': .fine(_akc, 'Les grains nature. Jamais l\'épi : il peut bloquer ses intestins.'),
    'rabbit': .avoid(_rspca, 'Il ne lui convient pas. Sec, il peut bloquer ses intestins.'),
    'rodent': .avoid(_petMd, 'Il ne convient pas au cochon d\'Inde : trop d\'amidon.'),
    'bird': .fine(_vca, 'En petite quantité.'),
  }),
  Food('Persil', {
    'dog': .avoid(_aspca, 'La plante est toxique pour lui s\'il en mange beaucoup.'),
    'cat': .avoid(_aspca, 'La plante est toxique pour lui s\'il en mange beaucoup.'),
    'rabbit': .fine(
      _rabbits,
      'De temps en temps, avec d\'autres herbes : il est riche en calcium.',
    ),
    'rodent': .fine(_rspca, 'De temps en temps, pour le cochon d\'Inde : il est riche en calcium.'),
  }),
  Food('Basilic', {
    'dog': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
    'cat': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
    'rabbit': .fine(_woodgreen, 'Il fait partie des herbes sans danger.'),
  }),

  // Plants.
  Food('Lys', isPlant: true, alsoCalled: 'lis hémérocalle', {
    'dog': .avoid(_aspca, 'Il peut vomir, et le bulbe peut bloquer ses intestins.'),
    'cat': .dangerous(
      _aspca,
      'Mortel : toute la plante détruit ses reins, même le pollen. Pas de lys chez toi.',
    ),
    'rodent': .dangerous(
      _woodgreen,
      'Toutes les plantes à bulbe sont toxiques pour le cochon d\'Inde.',
    ),
  }),
  Food('Muguet', isPlant: true, {
    'dog': .dangerous(_aspca, 'Il dérègle le cœur.'),
    'cat': .dangerous(_aspca, 'Il dérègle le cœur.'),
    'rabbit': .dangerous(_rabbits, 'C\'est une des plantes de jardin les plus toxiques.'),
    'rodent': .dangerous(_woodgreen, 'Toute la plante est toxique pour lui.'),
    'bird': .dangerous(_vca, 'Il dérègle le cœur.'),
  }),
  Food('Laurier-rose', isPlant: true, {
    'dog': .dangerous(_aspca, 'Il dérègle le cœur, et peut tuer.'),
    'cat': .dangerous(_aspca, 'Il dérègle le cœur, et peut tuer.'),
    'rabbit': .dangerous(_rabbits, 'C\'est une des plantes de jardin les plus toxiques.'),
    'rodent': .dangerous(_rspca, 'Il dérègle le cœur, et donne des convulsions.'),
    'bird': .dangerous(_vca, 'Il dérègle le cœur.'),
  }),
  Food('If', isPlant: true, {
    'dog': .dangerous(_msd, 'Il ralentit le cœur, jusqu\'à l\'arrêter.'),
    'cat': .dangerous(_msd, 'Il ralentit le cœur, jusqu\'à l\'arrêter.'),
    'rabbit': .dangerous(_rabbits, 'La plante est toxique pour lui.'),
    'bird': .dangerous(_vca, 'Il dérègle le cœur.'),
  }),
  Food('Digitale', isPlant: true, {
    'dog': .dangerous(_aspca, 'Elle dérègle le cœur, et peut tuer.'),
    'cat': .dangerous(_aspca, 'Elle dérègle le cœur, et peut tuer.'),
    'rabbit': .dangerous(_rabbits, 'La plante est toxique pour lui.'),
    'rodent': .dangerous(
      _rspca,
      'Toute la plante est toxique : elle dérègle le cœur, et peut tuer.',
    ),
    'bird': .dangerous(_vca, 'La plante est toxique pour lui.'),
  }),
  Food('Cycas', isPlant: true, alsoCalled: 'sagoutier faux palmier du Japon', {
    'dog': .dangerous(_aspca, 'Il détruit le foie. Les graines sont le plus toxique.'),
    'cat': .dangerous(_aspca, 'Il détruit le foie. Les graines sont le plus toxique.'),
  }),
  Food('Azalée, rhododendron', isPlant: true, {
    'dog': .dangerous(_aspca, 'Il bave, vomit et s\'affaiblit. Les cas graves peuvent tuer.'),
    'cat': .dangerous(_aspca, 'Il bave, vomit et s\'affaiblit. Les cas graves peuvent tuer.'),
    'rabbit': .dangerous(_msd, 'Toute la plante est toxique, même le pollen.'),
    'bird': .dangerous(_vca, 'La plante est toxique pour lui.'),
  }),
  Food('Tulipe, jonquille, jacinthe', isPlant: true, alsoCalled: 'narcisse bulbe', {
    'dog': .dangerous(
      _aspca,
      'Surtout le bulbe : il vomit beaucoup. La jonquille peut aussi dérégler le cœur.',
    ),
    'cat': .dangerous(
      _aspca,
      'Surtout le bulbe : il vomit beaucoup. La jonquille peut aussi dérégler le cœur.',
    ),
    'rabbit': .dangerous(_rabbits, 'Ces plantes à bulbe sont toxiques pour lui.'),
    'rodent': .dangerous(
      _woodgreen,
      'Toutes les plantes à bulbe sont toxiques pour le cochon d\'Inde.',
    ),
  }),
  Food(
    'Philodendron, monstera, pothos',
    isPlant: true,
    alsoCalled: 'dieffenbachia',
    {
      'dog': .dangerous(_aspca, 'Il irrite la bouche et fait baver. Le dieffenbachia aussi.'),
      'cat': .dangerous(_aspca, 'Il irrite la bouche et fait baver. Le dieffenbachia aussi.'),
      'rabbit': .dangerous(_msd, 'Le philodendron est toxique pour lui.'),
      'bird': .dangerous(
        _vca,
        'Le philodendron lui fait mal à la bouche, et gêne parfois sa respiration.',
      ),
    },
  ),
  Food('Aloe vera', isPlant: true, alsoCalled: 'aloès', {
    'dog': .dangerous(_aspca, 'L\'aloès fait vomir, et fatigue beaucoup.'),
    'cat': .dangerous(_aspca, 'L\'aloès fait vomir, et fatigue beaucoup.'),
  }),
  Food('Lierre', isPlant: true, {
    'dog': .dangerous(_aspca, 'La plante est toxique pour lui.'),
    'cat': .dangerous(_aspca, 'La plante est toxique pour lui.'),
    'rabbit': .dangerous(_rabbits, 'La plante est toxique pour lui.'),
    'rodent': .dangerous(_woodgreen, 'La plante est toxique pour lui.'),
    'bird': .dangerous(_vca, 'La plante est toxique pour lui.'),
  }),
  Food('Cyclamen', isPlant: true, {
    'dog': .dangerous(_aspca, 'Il fait vomir. Le tubercule, lui, peut tuer.'),
    'cat': .dangerous(_aspca, 'Il fait vomir. Le tubercule, lui, peut tuer.'),
  }),
  Food('Chrysanthème', isPlant: true, {
    'dog': .dangerous(_aspca, 'La plante est toxique pour lui.'),
    'cat': .dangerous(_aspca, 'La plante est toxique pour lui.'),
  }),
  Food('Hortensia', isPlant: true, {
    'dog': .dangerous(_aspca, 'Il donne surtout mal au ventre.'),
    'cat': .dangerous(_aspca, 'Il donne surtout mal au ventre.'),
  }),
  Food('Poinsettia', isPlant: true, alsoCalled: 'étoile de Noël', {
    'dog': .avoid(_aspca, 'Il irrite la bouche et l\'estomac, rarement plus.'),
    'cat': .avoid(_aspca, 'Il irrite la bouche et l\'estomac, rarement plus.'),
    'bird': .avoid(_msd, 'Il fait partie des plantes à tenir loin des oiseaux.'),
  }),
  Food('Herbe à chat', isPlant: true, alsoCalled: 'cataire', {
    'cat': .avoid(_aspca, 'La cataire l\'excite ou l\'endort. Elle peut aussi le faire vomir.'),
  }),
  Food('Plante araignée', isPlant: true, alsoCalled: 'chlorophytum', {
    'dog': .avoid(_aspca, 'Pas vraiment toxique, mais elle peut donner un peu mal au ventre.'),
    'cat': .avoid(_aspca, 'Pas vraiment toxique, mais elle peut donner un peu mal au ventre.'),
  }),
  Food('Rose', isPlant: true, alsoCalled: 'rosier', {
    'dog': .fine(_aspca, 'La plante n\'est pas toxique. Attention aux épines.'),
    'cat': .fine(_aspca, 'La plante n\'est pas toxique. Attention aux épines.'),
    'rabbit': .fine(_woodgreen, 'Elle fait partie des plantes de jardin sans danger.'),
  }),
  Food('Tournesol', isPlant: true, {
    'dog': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
    'cat': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
  }),
  Food('Orchidée', isPlant: true, alsoCalled: 'phalaenopsis', {
    'dog': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
    'cat': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
  }),
  Food('Violette africaine', isPlant: true, alsoCalled: 'saintpaulia', {
    'dog': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
    'cat': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
  }),
  Food('Fougère de Boston', isPlant: true, alsoCalled: 'nephrolepis', {
    'dog': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
    'cat': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
  }),
  Food('Calathea', isPlant: true, {
    'dog': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
    'cat': .fine(_aspca, 'La plante n\'est pas toxique pour lui.'),
  }),
  Food('Palmier areca', isPlant: true, alsoCalled: 'chamaedorea nain', {
    'dog': .fine(_aspca, 'Il n\'est pas toxique. Ne le confonds pas avec le cycas.'),
    'cat': .fine(_aspca, 'Il n\'est pas toxique. Ne le confonds pas avec le cycas.'),
  }),
  Food('Pissenlit', isPlant: true, {
    'rabbit': .fine(_woodgreen, 'Il peut en manger, loin des routes et des jardins traités.'),
    'bird': .fine(_vca, 'Les feuilles, bien lavées.'),
  }),
];

# Pawfolio : améliorations page par page

Effort : 🟢 petit · 🟡 moyen · 🔴 gros. ⭐ = à faire en premier. 🗄️ = demande une mise à jour de la
base. Rien ici ne coûte d'argent.

# Point design, après la 1.13.0

Les pages ont grandi à chaque lot : la fiche d'un animal faisait près de quatre écrans, et tout y
était en couleur. Trois lots, sans toucher à la base, publiés
ensemble en 1.14.0.

## Lot 1 : les trois pages qu'on ouvre le plus. **Fait**

- **Urgence** : un seul numéro en rouge, le bon selon l'heure, puis quoi dire au téléphone. Le
  poison, un autre véto et un animal perdu ont chacun leur page.
- **Fiche d'un animal** : photo moins haute, avec son nom dessus, et quatre groupes : sa santé, au
  quotidien, son identité, pratique. L'historique garde trois lignes et a sa page.
- **Rappels** : la même ligne partout, « Fait » au bout, et un toucher pour tout le reste.
- **Couleurs** : boutons et filtres neutres. La terracotta ne sert qu'à l'action principale, et le
  rouge plein qu'à appeler à l'aide.

## Lot 2 : les formulaires. **Fait**

- **Champs** : blancs avec un bord net, dans les formulaires et sur les pages. Le bord a trois fois
  le contraste de ce qui est derrière lui, en clair comme en sombre.
- **« Plus de détails »** : replié pour ajouter, ouvert pour modifier. « Facultatif » y est écrit une
  fois, en haut, avec la liste de ce qu'on y trouve.
- **« Supprimer »** et « Garder en souvenir » : dans un menu, en haut du formulaire.
- **Bout de ligne** : une flèche si une page s'ouvre, une autre icône si on sort de Pawfolio, et
  sinon rien. Toucher la ligne la modifie.

## Lot 3 : le reste. **Fait**

- **Profil** en sous-pages : notifications, foyer, données, compte. Chaque ligne dit déjà
  l'essentiel : l'heure des rappels, avec qui on partage, la date de la dernière sauvegarde.
- **Vétos** : deux actions par carte, « Appeler » et « Itinéraire ». Les horaires complets, le
  numéro de garde et le site s'ouvrent en touchant la carte.
- **Ordinateur** : une colonne centrée au lieu de toute la largeur.

# Troisième revue, après la 1.10.0

À partir des captures, du code et des signalements reçus : aucun plantage à ce jour. 🗄️ demande
toujours l'accord avant de toucher à la base.

## Ce qui manque ou fragilise

- ⭐ 🟡 **Une prise oubliée n'est annoncée qu'une fois.** Un vaccin en retard revient trois jours
  après, pas une prise. La redire 30 minutes plus tard tant qu'elle n'est pas cochée. **Fait**, et
  réglable dans Profil. Sur iPhone, les deux notifications restent visibles.
- ⭐ 🟡 **Aucune sauvegarde qu'on puisse remettre.** « Exporter toutes mes données » laisse les
  documents de côté, et rien ne relit cet export. L'offre gratuite de Supabase ne donne pas non
  plus de sauvegarde à télécharger. Tout exporter dans un seul fichier, documents compris, et
  savoir le remettre. **Fait** : Profil, « Mes données ». Remettre n'ajoute que ce qui manque, y
  compris dans un autre compte.
- 🟡 **La version web sur un ordinateur.** Elle s'étire sur toute la largeur. Limiter la largeur, et
  passer les onglets sur le côté. **Fait** pour la largeur, avec le point design.
- 🟢 **Toutes les lignes du journal ont la même icône.** Une par symptôme se repère plus vite.
  **Fait.**

## Rappels

- ⭐ 🟡 🗄️ **Soins courants** : griffes, brossage, dents, oreilles, bain, litière, au rythme choisi.
  Il faut aujourd'hui les déguiser en traitement « Autre ». **Fait** : un toucher suffit, et un
  soin en retard n'est jamais en rouge, puisque rien ne presse.
- 🟢 « Ne plus me le rappeler » dans le menu d'un rappel. Il faut ouvrir le vaccin ou le traitement
  et choisir « Aucun ». **Fait**, avec « Annuler ».
- 🟡 Première année d'un chiot ou d'un chaton : proposer les dates de ses vaccins, à confirmer avec
  le véto. Demande des sources à relire une fois par an. **Fait** : une page dit quoi faire et à
  quel âge (vaccins, vermifuge, identification, dents, stérilisation, visite d'un an), et le
  formulaire d'un vaccin propose la date de la dose suivante. Ce qui n'est pas noté est « à
  vérifier », jamais en retard. Les âges sont à comparer une fois par an avec leurs sources
  (`lib/first_year.dart`).

## Au quotidien, à plusieurs

- ⭐ 🟡 🗄️ **« A-t-il mangé ? »** : cocher un repas ou une sortie, et voir qui l'a fait et à quelle
  heure, comme pour une prise. Évite de le nourrir deux fois. **Fait** : l'accueil les montre dès
  qu'on s'en sert, et un repas de trop fait poser la question. Gardés une semaine.
- 🟡 🗄️ **Le sac de croquettes** : la ration est connue, donc aussi le nombre de jours qu'il reste,
  avec un rappel pour en racheter. **Fait**, aussi quand plusieurs animaux mangent dans le même
  sac. « Racheté » compte le prix dans les dépenses.
- 🔴 🗄️ **Accès pour la personne qui le garde** : voir et cocher pendant les dates de la garde, puis
  plus rien. Le foyer donne tout, sans date de fin. **Fait** : un lien, sans compte ni application,
  à renvoyer ou à arrêter depuis « Faire garder ». Ce qui se donne une seule fois, les rendez-vous
  et les soins courants y sont écrits, sans pouvoir être cochés.

## Fiche d'un animal

- ⭐ 🟢 🗄️ **Maladies chroniques** (diabète, épilepsie, reins), à côté des allergies. À retrouver dans
  « À dire au téléphone », la fiche de garde et le PDF. **Fait.**
- 🟢 🗄️ Le numéro de tatouage, pour ceux qui n'ont pas de puce. **Fait.**
- 🟢 Recadrer la photo : seul le centre se voit, ce qui peut couper la tête. **Fait**, aussi pour une photo
  déjà là.
- 🟡 🗄️ Album : une photo de temps en temps, pour le voir grandir. **Fait** : chaque photo se range
  au jour où elle a été prise, et la première est mise à côté de la dernière.
- 🟢 QR code pour sa médaille, avec le numéro à appeler. Se lit sans Pawfolio ni réseau. **Fait** :
  une page à imprimer à la bonne taille, ou l'image seule à faire graver.
- 🟡 « Son année » : une image à partager, avec son poids, ses rendez-vous et ses photos. **Fait**,
  sans rien sur ses maladies ni sur ce qu'il a coûté.

## Journal et poids

- ⭐ 🟡 🗄️ **Une courte vidéo** dans le journal : une boiterie, une toux ou une convulsion se
  montrent mieux qu'elles ne s'écrivent. À limiter en durée : le stockage gratuit est petit.
  **Fait** : 30 secondes au plus, en choisissant le passage, allégées sur le téléphone avant
  l'envoi à environ 6 Mo, et lues dans Pawfolio, au ralenti si besoin.
- 🟡 🗄️ Sa silhouette : trop maigre, bien, trop rond, avec des dessins. La balance seule ne le dit pas,
  et la ration en dépend. **Fait** pour les chiens, les chats et les lapins. Les conseils de la
  ration en tiennent compte, pas son calcul : un régime se décide avec le véto.

## Dépenses et vétérinaires

- 🟢 🗄️ « Remboursé par l'assurance », sur une dépense, avec ce qui reste à charge dans l'année.
  **Fait**, aussi sur un rendez-vous, un vaccin ou un traitement.
- 🟢 Le site d'un véto quand OpenStreetMap le connaît, souvent pour prendre rendez-vous en ligne.
  **Fait**, et il peut s'écrire à la main.

# Gestes, après la 1.9.0

- 🟡 Glisser un rappel : à droite « Fait », à gauche « Reporter ». **Fait**, expliqué une fois en
  haut de Rappels.
- 🟡 Glisser une ligne du carnet vers la gauche pour la supprimer, avec « Annuler ». **Fait.**
  Un document, qui ne se récupère pas, demande confirmation.
- 🟡 Garder le doigt sur un rappel, une ligne du carnet, un animal, un document ou un véto : ce
  qu'il y a à savoir, et tout ce qu'on peut faire. **Fait.**
- 🟢 Tourner les mois du calendrier avec le doigt, tirer une page du carnet pour l'actualiser, voir
  les lignes se refermer. **Fait.**
- 🟢 Garder le doigt sur l'icône de l'application : Urgence, Peser, Ajouter. **Fait** sur Android.
  L'iPhone ne le permet pas à une application installée depuis Safari.

# Deuxième revue, après la 1.4.0

À partir des captures, du code et de l'essai sur un Android virtuel. Ce qui n'est pas marqué
**Fait** n'est pas encore décidé.

## Défauts trouvés pendant la revue

- ⭐ 🟢 **Poids des petits animaux.** Tout est en kilogrammes : un canari s'écrit « 0,025 kg », et
  taper « 25 » enregistre 25 kg. Passer en grammes pour les oiseaux et les rongeurs. **Fait.**
- ⭐ 🟢 **Des cliniques manquent dans la recherche.** Sur OpenStreetMap, une clinique est un point ou
  un bâtiment, et seuls les points sont demandés (`node[amenity=veterinary]`). La recherche
  s'arrête aussi à 5 km, ce qui est peu à la campagne. **Fait** : bâtiments compris, et jusqu'à
  20 km s'il y a moins de 5 cliniques autour.
- 🟢 **« Vos compagnons »** sur l'écran de connexion, alors que l'application tutoie partout.
  **Fait.**
- 🟢 **Rendez-vous du jour déjà passé.** Celui de 9 h reste « À venir » jusqu'à minuit.
  **Fait** : il passe dans l'historique une heure après son heure.

## Accueil

- 🟢 Éviter les coupures : « Cardalis, ½ comprimé » et « aujourd'hui à 20 h » passent sur deux
  lignes à côté du bouton, et « Berger Allemand · » finit sur un point tout seul. **Fait.**
- 🟢 « Quoi de neuf » après une mise à jour : la carte propose d'installer une version sans dire ce
  qu'elle apporte. **Fait** : avant de l'installer, une fois après, et dans Profil.

## Rappels et notifications

- ⭐ 🟡 Boutons « Fait » et « Reporter » sur la notification elle-même. **Fait** : ils ouvrent
  l'application au bon endroit. Une prise est cochée tout de suite.
- ⭐ 🟢 Expliquer pourquoi avant qu'Android demande l'autorisation, et prévenir dans Rappels si les
  notifications sont bloquées. Aujourd'hui, seul Profil le dit. **Fait.**
- 🟢 Une seule notification par animal et par moment, au lieu d'une par rappel. **Fait.**
- 🟡 L'heure exacte pour les prises d'un traitement. Android peut avoir une heure de retard.
  **Fait** pour les prises. Le reste peut encore arriver avec un peu de retard.
- 🟢 Filtrer par animal, à partir de deux. **Fait.**
- 🔴 Tenir compte de ce qu'un proche a coché sans ouvrir l'application. Le téléphone annonce encore
  ce qui est déjà fait. **Fait** sur Android : le téléphone vérifie dix minutes avant chaque
  notification, et une fois par jour. Sans réseau à ce moment-là, il annonce quand même.

## Fiche d'un animal

- ⭐ 🔴 🗄️ **Journal** : noter un symptôme ou une observation, avec une photo (vomissement, boiterie,
  appétit), et le montrer au véto. Rien ne permet de garder ce qui se passe entre deux rendez-vous.
  **Fait** : il part au véto en PDF avec ses photos, et Urgence montre les sept derniers jours.
- 🟡 « Il est perdu » : une affiche prête à partager, avec sa photo, ses signes, sa puce et un
  numéro. **Fait**, sans le numéro de puce : des escrocs s'en servent. L'affiche dit seulement
  qu'il en a une.
- 🟡 « Prêt à voyager ? » : puce, rage faite depuis 21 jours, passeport en document. **Fait**, avec
  les règles de chaque destination. À relire une fois par an : elles ont changé en avril 2026.
- 🟢 Chercher dans l'historique : « quand a-t-il eu Milbemax ? ». **Fait.**
- 🟡 🗄️ Chaleurs, pour une femelle non stérilisée : dates et prochaine période. **Fait**, au mois
  près pour une chienne, sans date pour une chatte : les siennes reviennent toutes les 2 à 3
  semaines à la belle saison.
- 🟡 🗄️ Combien lui donner à manger, selon l'âge et le poids. **Fait** pour un chien et un chat, avec
  la stérilisation, l'activité et les calories du sac. C'est un point de départ, à ajuster sur la
  balance. Les chiffres sont à comparer une fois par an avec leurs sources (`lib/feeding.dart`).
- Calculer la dose d'un médicament : **non**. Elle dépend aussi du produit, des reins, du foie et des
  autres traitements, et une erreur peut tuer. Le formulaire montre le dernier poids à côté de la
  dose, pour lire la notice.

## Traitements

- ⭐ 🟡 🗄️ Dire qui a donné la prise. À deux dans un foyer, rien n'indique qui a coché ni quand.
  **Fait**, avec un avertissement si quelqu'un vient déjà de donner la même prise.
- ⭐ 🟢 « Aussi pour Mia » : le même vermifuge pour plusieurs animaux, saisi une fois.
  **Fait**, entre animaux de la même espèce : un antiparasitaire pour chien peut tuer un chat.
- 🟡 🗄️ Un jour sur deux, ou certains jours de la semaine. Une cure est forcément quotidienne.
  **Fait.**
- 🟡 🗄️ Stock : « il reste 6 comprimés », avec un rappel pour en racheter.
  **Fait** : chaque prise cochée en enlève.
- 🟢 « Refaire » une ancienne cure, avec la même dose et la même durée. **Fait.**

## Rendez-vous

- 🟢 Le lendemain, proposer d'ajouter le prix, l'ordonnance et les conseils du véto. **Fait** : dès
  que le rendez-vous est passé, et pendant une semaine.
- 🟢 « À demander au véto » : une liste remplie avant, affichée le jour même. **Fait.**
- 🟡 🗄️ Dépenses : un prix aussi pour les vaccins, les traitements et l'alimentation, avec un total
  par animal et par an. **Fait**, avec l'assurance, le toilettage et le reste.

## Documents

- ⭐ 🟢 Partager un document. Le menu propose seulement de le renommer ou de le supprimer.
  **Fait.**
- 🟡 Garder les documents sur le téléphone : sans réseau, une ordonnance ne s'ouvre pas. **Fait**,
  les plus récents d'abord, et effacés à la déconnexion.

## Vétérinaires

- ⭐ 🟡 **Urgence** : une page avec le véto principal, les cliniques qui prennent les urgences et les
  centres antipoison vétérinaires. **Fait**, avec le 3115 pour trouver le véto de garde.
- 🟢 🗄️ Un « numéro de garde » pour un véto favori, à noter une fois et à retrouver dans Urgence.
  **Fait.**
- 🟢 « Ouvert maintenant », à partir des horaires déjà récupérés. **Fait**, avec un filtre. Rien
  n'est dit un jour férié dont les horaires ne parlent pas.
- 🟡 🗄️ Garder les horaires des favoris. **Fait**, avec leur date : chaque recherche qui retrouve la
  clinique les met à jour.

## Conseils

- ⭐ 🟡 « Peut-il en manger ? » : chercher un aliment ou une plante, avec la réponse par espèce.
  **Fait.** À comparer de nouveau avec les sources une fois par an (`lib/data/foods.dart`).
- 🟢 Des conseils selon l'âge : chiot, chaton, animal âgé. **Fait** : avant un an, puis à partir de
  huit ans pour un chien et de dix ans pour un chat.

## Profil

- ⭐ 🟡 🗄️ « Signaler un problème », et noter les plantages. Sans ça, un plantage chez quelqu'un
  d'autre passe inaperçu. La politique de confidentialité devra le dire.
  **Fait** : les plantages se signalent tout seuls, sauf si on coupe le réglage dans Profil.
- 🟢 Changer d'adresse email. Attend toujours le service d'envoi.

## Bienvenue

- 🟢 « Ajouter un autre animal » à la fin, pour ceux qui en ont plusieurs. **Fait.**

## Sur iPhone

- ⭐ 🟡 🗄️ **Version web gratuite**, à ajouter à l'écran d'accueil depuis Safari. Hébergée par
  GitHub Pages, et mise à jour avec chaque version Android. **En ligne.** À vérifier sur un vrai
  iPhone : connexion avec Google, photos, documents, position, partage. Sans code-barres ni widget.
- 🟡 🗄️ **Rappels dans le calendrier de l'iPhone**, auquel on s'abonne une fois. **En ligne.** À
  vérifier sur un vrai iPhone : l'abonnement depuis l'icône, et les alertes.
- 🟡 **Ouvrir la version web sans réseau.** Le carnet y est gardé, mais pas l'application elle-même.
  **Fait.** À vérifier sur un vrai iPhone.
- 🔴 🗄️ **Vraies notifications sur la version web.** Il faut iOS 16.4 et l'application ajoutée à
  l'écran d'accueil. **Fait**, avec un envoi toutes les cinq minutes depuis Supabase. À vérifier
  sur un vrai iPhone.
- 🔴 **Application sur l'App Store ou TestFlight.** Demande le compte développeur d'Apple, à
  99 dollars par an. Attend une décision sur le budget.

## Partout

- 🔴 Noter sans réseau, et envoyer au retour de la connexion. **Fait** pour les vaccins, les
  traitements et leurs prises, les rendez-vous, le poids, le journal, les dépenses, les chaleurs,
  la ration et la fiche de l'animal. Il faut encore du réseau pour les photos, les documents, un
  nouvel animal, un stock racheté, les vétos favoris et le foyer.
- 🟡 « Fait » directement depuis le widget. **Fait** pour les traitements et leurs prises, en deux
  touchers. Un vaccin ou une pesée ouvre l'application sur le bon formulaire.

# Première revue, après le lot 4

Tout est fait, sauf le changement d'adresse email.

## Accueil

- ⭐ 🟢 Dire combien de rappels ne sont pas montrés. La liste s'arrête à trois, sans l'indiquer.
  **Fait.**
- 🟢 Raccourci « Peser » sur la carte d'un animal : c'est ce qu'on note le plus souvent.
  **Fait.**
- 🟡 Avec trois animaux ou plus, passer les cartes en grille. Le troisième est hors de l'écran.
  **Fait.**
- 🟢 Souhaiter l'anniversaire de l'animal le jour même. **Fait.**

## Rappels

- ⭐ 🟡 Prévenir la veille d'un rendez-vous. **Fait** : vers 18 h, puis le jour même vers 9 h s'il est
  après 10 h.
- ⭐ 🟢 Ouvrir la page Rappels en touchant une notification. Aujourd'hui, elle ouvre l'accueil.
  **Fait.**
- 🟢 Relancer une fois quand un rappel est en retard. Passé le jour prévu, plus rien n'est envoyé.
  **Fait** : trois jours après, pour les vaccins et les traitements.
- 🟢 « Reporter » à une date choisie, en plus d'un jour et d'une semaine. **Fait.**
- 🟡 Bouton « Ajouter » ici aussi : il faut passer par la fiche d'un animal. **Fait.**
- 🟡 Vue calendrier du mois. **Fait.**

## Fiche d'un animal

- ⭐ 🟢 Filtrer l'historique (vaccins, traitements, rendez-vous, poids). Les pesées noient le reste.
  **Fait.**
- 🟢 Export : proposer le PDF directement, et ranger CSV et JSON sous « Autres formats ».
  **Fait.**
- 🟡 Refaire le PDF : dates écrites « 2026-09-03 », aucune mise en page, pas de photo.
  **Fait.**
- 🟡 « En souvenir » : garder la fiche d'un animal décédé, sans rappels. On ne peut que la supprimer.
  **Fait.**

## Vaccins

- ⭐ 🟢 Proposer les noms courants selon l'espèce (rage, CHPPiL, leptospirose, typhus, leucose).
  Le nom se tape en entier. **Fait.**
- 🟢 Préciser le vétérinaire, comme pour un rendez-vous. Il finit dans les notes. **Fait.**

## Traitements

- ⭐ 🔴 Traitements sur plusieurs jours, par exemple un comprimé matin et soir pendant une semaine.
  Seule une date de renouvellement est possible. **Fait.**
- 🟢 Un champ « Dose », aujourd'hui dans les notes. **Fait.**
- 🟢 Plus de types : antibiotique, anti-inflammatoire, complément. **Fait.**

## Rendez-vous

- ⭐ 🟡 Ajouter l'heure. **Fait.**
- ⭐ 🟢 Séparer « À venir » et « Passés », comme sur la page Vaccins. **Fait.**
- 🟢 « Ajouter à mon agenda » depuis un rendez-vous. **Fait.**
- 🟡 Noter le prix, avec un total par an. **Fait.**

## Poids

- 🟢 Afficher « kg » dans le champ avant qu'on commence à taper, comme pour le poids cible.
  **Fait.**
- 🟢 Rappel de pesée, chaque mois par exemple. **Fait** : chaque semaine, chaque mois ou tous
  les trois mois.
- 🟡 Pour un chiot ou un chaton, comparer avec le mois précédent plutôt qu'avec une cible. **Fait.**

## Documents

- ⭐ 🟢 Pouvoir renommer un document : le nom est celui du fichier. **Fait.**
- 🟡 Aperçu des photos dans la liste, au lieu d'une icône. **Fait.**
- 🟢 Ranger la corbeille dans un menu : elle est sur chaque ligne, juste à côté du nom. **Fait.**

## Vétérinaires

- ⭐ 🟢 Ajouter un vétérinaire à la main. S'il manque sur OpenStreetMap, on ne peut pas l'enregistrer.
  **Fait.**
- 🟡 Horaires et urgences, quand OpenStreetMap les connaît. **Fait** dans les résultats de
  recherche ; les favoris ne les gardent pas.
- 🟢 Un vétérinaire « principal », proposé d'office pour un nouveau rendez-vous.
  **Fait**, pour un vaccin aussi.

## Conseils

- 🟢 Varier les icônes : la même se répète sur toutes les cartes d'un thème. **Fait.**
- 🟢 Thèmes « Santé » et « Saison » (canicule, épillets, pétards, chocolat de Noël). **Fait.**
- 🟡 Garder un conseil en favori. **Fait.**

## Profil

- ⭐ 🟡 Réglages des notifications : l'heure, la veille ou le jour même. **Fait.**
- 🟢 Changer de mot de passe et d'adresse email. **Fait** pour le mot de passe. L'email
  attend le service d'envoi.
- 🟢 Demander confirmation avant de se déconnecter. **Fait.**
- 🟢 « Exporter toutes mes données », au même endroit que la suppression du compte. **Fait.**

## Connexion et inscription

- ⭐ 🟡 « Continuer avec Google » : gratuit, et aucun email à confirmer. Ça règle aussi
  l'inscription des proches sans payer de nom de domaine. **Fait.**

## Bienvenue

- 🟢 Demander la race et l'âge du premier animal : les conseils et sa fiche en dépendent. **Fait.**
- 🟢 Finir sur « Ajoute son dernier vaccin », pour que l'accueil ne soit pas vide. **Fait.**

## Formulaire d'un animal

- 🟢 Accepter un âge approximatif : la date exacte est souvent inconnue après une adoption.
  **Fait.**
- 🟡 Replier les champs facultatifs. Il y en a sept. **Fait.**
- 🟢 Espèces en plus : lapin, oiseau, rongeur. Tout est rangé sous « Autre ». **Fait**, avec un
  dessin et des conseils pour chacune.

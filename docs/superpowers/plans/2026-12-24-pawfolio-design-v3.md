# Pawfolio v3 : design professionnel et nouvelles features

**Objectif :** passer d'une app Material « par défaut » à un produit qui a sa propre
identité, et ajouter les features qui la rendent utile au quotidien.

**Méthode :** audit du code et du rendu réel. Tous les écrans ont été compilés en web
avec des données factices, puis capturés en 390×844, en clair et en sombre. Les bugs
marqués ✔ ont été reproduits par un test.

**Effort :** même légende que `docs/roadmap.md` (🟢 petit, 🟡 moyen, 🔴 gros).

---

## 1. Constat

### Pourquoi l'app ne fait pas « pro »

| Problème visible | Cause |
|---|---|
| Du rose partout (cartes, sheets, barre du bas) | Accident : la spec prévoit `surface` = `#FBF8F7`, mais Material 3 utilise les rôles `surfaceContainer*`, générés depuis la couleur de base. Rendu réel : `#FFF0ED` et `#FCEAE6`. |
| Sous-titres « dog », « cat », « other » sur l'accueil | `home_screen.dart` affiche `pet.species` au lieu de `speciesLabel()` |
| Dates au format `2026-12-24` | `dateOnly()`, prévu pour la base, sert aussi à l'affichage |
| Textes coupés : onglet « Traitements », étiquettes de rappel, dates du graphique | Quatre onglets trop étroits ; `Chip` dans un `trailing` ; axes non ajustés |
| Aucune hiérarchie : tout a la même taille et le même poids | Listes de `ListTile` bruts, styles écrits à la main |
| Fiche animal sans personnalité | Trois lignes de texte flottantes sous les onglets, photo en 32 px |
| Formulaires bruts : champs soulignés, menus et boutons de largeurs différentes | Aucun thème pour les champs et les boutons |
| Couleurs ambiguës | L'ambre veut dire « traitement » et « bientôt » ; le vert sert aux chats, aux vaccins et au poids |
| Mode sombre incomplet | Tokens clairs codés en dur dans 12 fichiers. Texte secondaire à 3,2:1 sur fond sombre (minimum AA : 4,5:1). |
| Logo Flutter par défaut comme icône web, « A new Flutter project » dans le manifest | Jamais remplacés |

### Bugs à corriger avant tout redesign

1. ✔ **Un rappel ajouté ne programme pas de notification.** Enregistrer un vaccin, un
   traitement ou un RDV ne rafraîchit pas `upcomingRemindersProvider`. Le rappel n'apparaît
   qu'après un « tirer pour rafraîchir » sur l'accueil, la modification d'un animal ou un redémarrage.
2. ✔ **Un rappel en retard disparaît.** `sortUpcoming` supprime toute date passée : un vaccin
   oublié devient invisible le lendemain, au moment où il compte le plus.
3. ✔ **Une date de rappel ne peut pas être retirée.** L'écran n'a pas de bouton pour ça, et
   `toInsertJson` omet la valeur nulle.
4. **Rien n'est supprimable** : ni animal, ni vaccin, ni pesée. Aucun repository n'a de `delete`.
5. **« Ma position » ne peut pas marcher sur Android** : le manifest ne déclare aucune
   permission de localisation, alors que `geolocator` l'exige.
6. **`INTERNET` n'est déclaré que pour debug et profile.** À ajouter au manifest principal ;
   sans elle, une version release risque de ne pas joindre Supabase (release non testée).
7. **Le mail « mot de passe oublié » ne peut pas rouvrir l'app Android** : aucun deep link.
8. **Les notifications partent à 9 h UTC**, soit 10 h ou 11 h en France.
9. **Les erreurs techniques brutes sont montrées à l'utilisateur** (`Erreur: $error`, 13 endroits).

---

## 2. Direction visuelle

**Idée directrice : l'animal est le héros, et la couleur ne sert qu'à dire l'état de santé.**

- **Couleur.** On garde la terracotta pour la marque et les actions. Fond gris très clair,
  cartes blanches. Rouge, ambre et vert sont réservés aux statuts *en retard*, *à prévoir*
  et *à jour*. Les catégories se distinguent par l'icône, plus par la couleur.
- **Photo d'abord.** Grande photo sur l'accueil et en tête de fiche ; sans photo, une
  illustration par espèce. La bande colorée à gauche des cartes disparaît.
- **Typographie.** Manrope reste, mais embarquée dans l'app au lieu d'être téléchargée au
  premier lancement. Quatre niveaux seulement : 28/700, 20/700, 16/500, 13/500.
- **Formes.** Grille de 4 px, marges d'écran de 20, cartes à rayon 20, champs remplis à
  rayon 14, bouton principal pleine largeur de 52 px.
- **Ton.** Dates humaines (« demain », « dans 4 jours », « 12 avr. 2027 »), âge calculé
  (« 5 ans »), tutoiement partout.

### Écrans cibles

| Écran | Aujourd'hui | Cible |
|---|---|---|
| **Accueil** | Mini-liste non cliquable + lignes d'animaux | « Bonjour » + prénom (il est déjà demandé à l'inscription mais jamais affiché), les tâches du moment avec bouton « Fait », puis de grandes cartes animal avec photo et statut |
| **Fiche animal** | 4 onglets de listes | Grande photo, nom, race et âge ; 4 tuiles (Vaccins, Poids, Traitements, RDV) avec leur statut ; dessous, l'historique complet par date. Une tuile ouvre le détail. |
| **Rappels** | Points colorés, non cliquables | Sections En retard / Aujourd'hui / Cette semaine / Plus tard ; photo de l'animal, « Fait » et « Reporter » |
| **Formulaires** | 5 sheets écrites séparément | Une seule sheet commune ; échéance en un geste : 1 mois, 3 mois, 1 an, autre date, aucune |
| **Poids** | Graphique brut | Poids actuel en grand, variation, courbe avec zone cible, périodes 3 mois / 1 an / tout |
| **Vétérinaires** | Carte fixe de 240 px + liste | Carte plein écran et panneau glissant ; Appeler, Itinéraire, Favori |
| **Profil** | Bandeau vide et boutons radio | Prénom, réglages groupés, heure des rappels, export, compte |
| **Connexion / accueil initial** | Carte rose, écrans vides | Illustration de marque, étapes avec progression, photo de l'animal dès l'inscription |

---

## 3. Les lots

Chaque lot est une PR livrable seule, avec ses tests.

### Lot 0 : fiabilité 🟡
- [x] Corriger les bugs 1 à 9.
- [x] Afficher les retards sans faux positifs : ignorer une échéance si une entrée plus
      récente du même nom existe pour cet animal, et ne jamais compter un RDV passé comme
      un retard. Il faut ajouter `source` et `record_id` à la vue `upcoming_reminders`.
- [x] Suppression d'un animal (avec confirmation) et des entrées (avec « Annuler »).
- [x] CI GitHub Actions : `flutter analyze` et `flutter test`. Il n'y en a pas aujourd'hui.

**Terminé quand :** un vaccin ajouté avec rappel programme sa notification sans autre action,
et un rappel dépassé reste visible.

### Lot 1 : fondations du design 🟡
- [x] Maquettes de l'accueil, de la fiche animal et d'un formulaire, en clair et en sombre,
      validées le 24 décembre 2026.
- [x] `theme.dart` : tous les rôles `surfaceContainer*`, thèmes des champs, boutons, cartes,
      sheets et navigation ; couleurs de statut dans une `ThemeExtension`. Plus aucun
      `AppColors.` en dehors du thème.
- [x] `lib/widgets/` : `AsyncBody` (chargement, erreur, vide), `RecordTile`, `StatusPill`,
      `AppFormSheet`, `DateField`, `SpeciesPicker`. La spec v2 refusait une bibliothèque de
      composants ; les quatre onglets répètent maintenant la même structure sur 843 lignes.
- [x] Calendriers et boutons système en français (`flutter_localizations`), au
      lieu de « Select date », « Cancel » et d'une semaine qui commence le dimanche.
- [x] `lib/formatting.dart` : dates, âge et poids en français. `dateOnly` reste pour la base.
- [x] Captures de référence (golden tests) des écrans clés, clair et sombre. La spec v2 les
      jugeait excessives, mais elles auraient montré le rose et les textes coupés.

**Terminé quand :** les écrans actuels, sans changer de structure, n'ont plus de rose
accidentel, et le mode sombre passe AA.

### Lot 2 : écrans principaux et rappels actionnables 🔴
- [x] Formulaires sur `AppFormSheet`, avec le champ **notes** (déjà en base, absent de
      l'UI) : fait dès le lot 1, car la maquette du formulaire le contient.
- [x] Fiche animal : photo, tuiles de statut, historique.
- [x] **« Fait »** : crée la nouvelle entrée, propose la prochaine échéance et solde
      l'ancienne, en une seule transaction (fonction SQL). **« Reporter »** : 1 jour ou 1 semaine.
- [x] Accueil et Rappels refondus autour de ces actions.
- [x] Transition de la photo entre l'accueil et la fiche, retour haptique sur « Fait »,
      squelettes de chargement. `disableAnimations` reste respecté.

**Terminé quand :** traiter un rappel depuis l'accueil prend deux gestes au maximum.

### Lot 3 : features santé 🔴
- [x] **Identité complète** 🟢 : sexe, stérilisation, numéro de puce, allergies. Reprise dans
      l'export PDF.
- [x] **Poids cible** 🟡 : fourchette saisie par l'utilisateur ou son véto, zone sur la
      courbe, alerte en cas de sortie. Pas de valeur imposée par race.
- [x] **Documents** 🟡 : photos et PDF d'ordonnances ou d'analyses liés à une entrée. Bucket
      **privé** avec URL signées ; celui des photos d'animaux est public.
- [x] **Vétérinaire favori** 🟡 : table `favorite_vets`, appel et itinéraire, lien avec les
      RDV. Le téléphone n'est pas encore lu depuis OpenStreetMap.
- [x] **Conseil du jour** 🟢 : un conseil par jour sur l'accueil, choisi selon les espèces
      de l'utilisateur, et une page de tous les conseils par thème (voyage, alimentation,
      bien-être). Textes embarqués dans l'app, donc lisibles hors ligne. Demandé le
      24 décembre 2026.

### Lot 4 : identité et publication 🟡
- [x] Icône adaptative Android, icône de notification et icônes web (`assets/illustrations/app_icon.svg`).
- [x] Logo dans l'app, splash clair et sombre.
- [x] Connexion, inscription et onboarding refondus.
- [x] Vétérinaires et Profil refondus.
- [x] Suppression du compte depuis l'app, exigée par Google Play.
- [x] Signature release prête à recevoir la clé, brouillons de la politique de confidentialité et
      de la fiche store (`docs/publication/`).
- [ ] Côté éditeur : compte Google Play, clé, email de contact, page web, test fermé.
- [x] Carte : mention « © OpenStreetMap », et fournisseur de tuiles réglable à la construction.
- [ ] Choisir ce fournisseur avant une vraie diffusion (le serveur public d'OSM limite l'usage
      et ne garantit rien).
- [x] Accessibilité : labels `Semantics`, texte agrandi à 200 %, zones tactiles de 48 px.

### Plus tard, selon l'usage
- **Partage avec le foyer** 🔴 : la plus utile des features restantes, mais elle change toutes
  les règles d'accès (RLS). À planifier à part.
- **QR code d'urgence** 🟡 : demande une page publique hébergée.
- **iOS** 🔴 : aucun dossier `ios/` dans le projet.
- **Mode hors ligne** 🔴 : seulement si des utilisateurs le demandent.

---

## 4. Décisions à prendre

| Question | Choix retenu par défaut |
|---|---|
| Garder la terracotta ? | Oui : le problème vient de son application, pas de la teinte. |
| Remplacer les 4 onglets de la fiche par des tuiles et un historique ? | Oui : c'est le changement qui se verra le plus. |
| Publier sur Google Play ? | Oui. Sinon, le lot 4 se limite au logo et aux écrans. |

## 5. Risques

- **Tests :** 170 passent aujourd'hui, mais beaucoup ciblent des textes et widgets qui vont
  changer. Chaque lot met à jour les siens.
- **Migrations :** uniquement des ajouts. La vue `upcoming_reminders` garde ses colonnes
  actuelles et reçoit les nouvelles à la fin.
- **Lot 2 :** c'est le plus gros. S'il déborde, livrer la fiche animal d'abord, puis l'accueil.

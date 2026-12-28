# Fiche Google Play de Pawfolio

> Brouillon à relire. Les longueurs maximales de Google Play sont entre parenthèses.

**Nom** (30) : Pawfolio : santé des animaux

**Description courte** (80) : Vaccins, traitements, poids et rendez-vous de ton chien ou de ton chat.

**Description complète** (4000) :

```
Le carnet de santé de tes compagnons.

Pawfolio garde au même endroit tout ce qui compte pour la santé de tes animaux, et te prévient quand il est temps.

NE PLUS RIEN OUBLIER
• Ce qui est en retard ou à faire cette semaine, dès l'accueil
• Un rappel sur ton téléphone le jour de chaque échéance
• Une prise pas encore cochée est redite une demi-heure après
• « Fait » enregistre le vaccin ou le traitement et prévoit le suivant
• Griffes, brossage, dents, litière : au rythme que tu choisis

UN CARNET COMPLET
• Vaccins, traitements, visites et poids, année par année
• Courbe de poids, avec l'objectif fixé avec ton vétérinaire
• Sa silhouette : trop maigre, bien ou trop rond, avec des dessins
• Identité : race, sexe, puce ou tatouage, allergies, maladies chroniques
• Ordonnances, analyses et passeport, en photo ou en PDF
• Journal des symptômes, avec photos et courtes vidéos, à montrer à ton vétérinaire
• Sa ration de croquettes ou de pâtée, selon son âge et son poids
• Combien de jours dure le sac de croquettes, avec un rappel pour en racheter
• Ce qu'il coûte dans l'année, et ce qui reste à ta charge après l'assurance
• Ce qu'il reste d'un traitement, avec un rappel pour en racheter

TON VÉTÉRINAIRE EN UN GESTE
• Cherche les vétérinaires près de toi
• Garde le tien en favori pour l'appeler, t'y rendre ou ouvrir son site
• Urgence : ton véto et son numéro de garde, le 3115 et les centres antipoison, avec ce qu'il faut leur dire

À PLUSIEURS
• Partage le carnet avec ceux qui vivent avec tes animaux
• A-t-il mangé, est-il sorti ? Un toucher, et tout le foyer sait à quelle heure et qui s'en est occupé
• Fais-le garder : un lien suffit pour voir ses consignes et cocher ses repas, le temps de la garde

LE VOIR GRANDIR
• Un album, rangé par mois, avec son âge sur chaque photo
• Son année en une image, à partager

PEUT-IL EN MANGER ?
• Cherche un aliment ou une plante, avec une réponse par espèce et sa source

ET AUSSI
• Un conseil du jour sur les voyages, l'alimentation et le bien-être
• Export de la fiche en PDF, pour un voyage ou ton vétérinaire
• Une sauvegarde de tout ton carnet dans un fichier, à remettre quand tu veux
• Mode sombre
• Sans publicité

Pawfolio aide à s'organiser. Il ne remplace pas l'avis d'un vétérinaire.
```

**Catégorie** : à choisir dans la Play Console (« Style de vie » ou « Santé et remise en forme »).
« Médecine » est à éviter : l'application ne donne pas de conseil médical.

## Images à fournir

| Image | Format | Source |
|---|---|---|
| Icône | 512 × 512, PNG | `assets/illustrations/app_icon.svg` |
| Bannière | 1024 × 500 | À dessiner à partir du chien et du chat de l'écran de connexion |
| Captures | 2 à 8, en téléphone | `test/golden/goldens/` : accueil, fiche, rappels, poids, documents, vétos |

## Formulaire « Sécurité des données »

| Question | Réponse |
|---|---|
| Données collectées | Oui |
| Données partagées | Non, sauf la position pendant une recherche (à déclarer, voir plus bas) |
| Chiffrées pendant le transfert | Oui |
| Suppression possible | Oui, dans l'application et sur la page web |

- **Collectées** : adresse email, prénom (facultatif), photos et fichiers (facultatifs), contenu saisi
  par l'utilisateur. Usage : fonctionnement de l'application et gestion du compte.
- **Journaux de plantage** (facultatifs) : description technique de l'erreur, version et type de
  téléphone, liés au compte. Usage : corriger l'application. Réglage dans Profil, « Mes données ».
- **Position précise** (facultative) : envoyée à OpenStreetMap pendant la recherche d'un vétérinaire,
  jamais enregistrée par Pawfolio. À déclarer par prudence.
- **Ni publicité, ni statistiques, ni identifiant publicitaire.**

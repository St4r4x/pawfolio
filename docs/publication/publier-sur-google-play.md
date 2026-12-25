# Publier Pawfolio sur Google Play

## Ce qui est prêt

- Icône, écran de démarrage, suppression du compte dans l'application.
- Signature des versions du store, dès que la clé existe.
- Brouillons : [politique de confidentialité](politique-de-confidentialite.md) et
  [fiche du store](fiche-google-play.md).

## Ce qui reste à décider ou à faire

1. **Compte développeur** Google Play (payant, une fois). Pour un compte personnel créé après le
   13 novembre 2023, Google demande un test fermé avec
   [12 testeurs pendant 14 jours d'affilée](https://support.google.com/googleplay/android-developer/answer/14151465)
   avant la mise en ligne.
2. **Nom de l'éditeur et email de contact**, affichés publiquement.
3. **Page web** de la politique de confidentialité. Google demande aussi un
   [lien web pour supprimer son compte](https://support.google.com/googleplay/android-developer/answer/13327111) :
   la partie « Supprimer ton compte » de la même page peut servir.
4. **Carte et recherches.** Les serveurs publics utilisés aujourd'hui (OpenStreetMap, Nominatim,
   Overpass, UPCitemdb en version d'essai) conviennent à un petit nombre d'utilisateurs, sans
   garantie. Avant une vraie diffusion, choisir un fournisseur de cartes.
5. **Emails.** Sans service d'envoi à soi, Supabase
   [n'écrit qu'aux membres de l'équipe du projet](https://supabase.com/docs/guides/auth/auth-smtp) :
   personne d'autre ne peut confirmer son adresse, donc s'inscrire. À régler **avant le test
   fermé**, dans Supabase : Authentication → Emails → SMTP Settings.

## Créer la clé de signature

À faire une seule fois, sur ton ordinateur :

```bash
keytool -genkey -v -keystore ~/pawfolio-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Puis créer `android/key.properties`, que Git ignore :

```properties
storeFile=/chemin/vers/pawfolio-upload.jks
storePassword=…
keyAlias=upload
keyPassword=…
```

Garde le fichier `.jks` et ses mots de passe dans un gestionnaire de mots de passe, jamais dans le
dépôt. Une version signée avec cette clé ne s'installe pas par-dessus une version d'essai : il
faut d'abord désinstaller celle-ci. Les données restent dans le compte.

## Construire la version du store

Enlever l'autorisation `REQUEST_INSTALL_PACKAGES` de `android/app/src/main/AndroidManifest.xml` :
elle sert aux mises à jour hors du store, et Google la réserve à quelques types d'applications.

Enlever aussi `USE_EXACT_ALARM`, que Google réserve aux réveils et aux agendas. Sans elle, les
prises d'un traitement peuvent être annoncées jusqu'à une heure plus tard. Une autre solution :
laisser `SCHEDULE_EXACT_ALARM` sans `maxSdkVersion`, et demander l'accord dans l'application.

Augmenter `version` dans `pubspec.yaml` (le nombre après le `+` doit changer à chaque envoi), puis :

```bash
flutter build appbundle --release \
  --dart-define=SUPABASE_URL=https://….supabase.co \
  --dart-define=SUPABASE_ANON_KEY=… \
  --dart-define=PRIVACY_POLICY_URL=https://…
```

`MAP_TILES_URL` et `MAP_CREDIT` changent le fournisseur de cartes et sa mention.

Le fichier à envoyer est `build/app/outputs/bundle/release/app-release.aab`.

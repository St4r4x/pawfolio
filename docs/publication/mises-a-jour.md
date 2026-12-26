# Mises à jour de l'application, sans Google Play

Les changements s'accumulent sur `main` sans déranger personne. Quand il y en a assez pour une
version, GitHub construit l'APK, le signe et le publie dans les
[versions du dépôt](https://github.com/St4r4x/pawfolio/releases). L'application installée le voit et
affiche « Nouvelle version disponible » sur l'accueil : un seul téléchargement pour tout le lot.
Depuis la 1.3.0, elle la télécharge elle-même et ouvre l'installateur d'Android, qui demande de
confirmer. La première fois, il faut aussi autoriser Pawfolio à installer des applications.

Le dépôt est public : n'importe qui peut télécharger ces versions.

## Publier une version

1. Dans `pubspec.yaml`, augmenter `version` : `1.1.0` pour des nouveautés, `1.0.1` pour une
   correction seule. Le nombre après le `+` ne compte pas ici.
2. Dans `CHANGELOG.md`, ranger ce qui est sous « Unreleased » sous ce numéro et la date.
3. Dans `assets/nouveautes.md`, dire en quelques lignes ce qu'elle apporte, sous `# 1.1.0` par
   exemple. L'application le montre avant l'installation, puis une fois après. Une correction
   seule peut s'en passer.
4. Si la version a besoin d'une mise à jour de la base (`supabase/migrations/`), l'appliquer
   **avant**. Même chose pour la fonction qui envoie les notifications de la version web
   (`supabase/functions/push`), quand elle change.
5. Fusionner dans `main`. Dès que les tests passent, la version est publiée.

Sans nouveau numéro, rien n'est publié, quoi qu'on fusionne. Une correction urgente se publie donc
tout de suite, avec son propre numéro.

## À faire une fois : donner la clé à GitHub

Un téléphone n'accepte une mise à jour que si elle est signée avec la même clé que la version déjà
installée. Sans cette clé, GitHub construit l'application mais ne publie rien.

1. Ouvrir la page
   [Nouveau secret](https://github.com/St4r4x/pawfolio/settings/secrets/actions/new) du dépôt.
2. **Name** : `ANDROID_KEYSTORE`
3. **Secret** : tout le contenu du fichier `cle-android.txt`.
4. **Add secret**.

Garde aussi ce fichier dans ton gestionnaire de mots de passe, jamais dans le dépôt. Qui a la clé
peut fabriquer une fausse mise à jour de Pawfolio. Si elle est perdue, il faut désinstaller
l'application pour installer une version signée autrement. Les données restent dans le compte.

## À faire une fois : la version web (iPhone)

GitHub met aussi en ligne [la version web](https://st4r4x.github.io/pawfolio/), avec chaque
version Android. Il faut l'y autoriser :

1. Ouvrir les [réglages Pages](https://github.com/St4r4x/pawfolio/settings/pages) du dépôt.
2. Sous **Build and deployment**, dans **Source**, choisir **GitHub Actions**. Il n'y a rien à
   enregistrer.
3. Faire l'étape 6 de [connexion-google.md](connexion-google.md).

Pour la remettre en ligne sans nouvelle version : onglet
[Actions › Web](https://github.com/St4r4x/pawfolio/actions/workflows/web.yml), **Run workflow**.

## Bon à savoir

- Android compare un autre numéro, invisible : le nombre de commits de `main`, qui ne peut
  qu'augmenter.
- `config/release.json` contient l'adresse du projet Supabase et sa clé publique. Les deux sont
  lisibles dans n'importe quel APK : ce sont les règles d'accès de la base qui protègent les données.
- La version pour Google Play se construit à part, avec une autre clé et sans `UPDATES_REPO` : voir
  [publier-sur-google-play.md](publier-sur-google-play.md).

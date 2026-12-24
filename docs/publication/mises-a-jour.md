# Mises à jour de l'application, sans Google Play

Dès qu'un changement de l'application arrive sur `main` et que les tests passent, GitHub construit
l'APK, le signe et le publie dans les
[versions du dépôt](https://github.com/St4r4x/pawfolio/releases). L'application installée le voit et
affiche « Nouvelle version disponible » sur l'accueil.

Le dépôt est public : n'importe qui peut télécharger ces versions.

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

## Bon à savoir

- Le numéro de version est le nombre de commits de `main` : il ne peut qu'augmenter.
- Si seuls les tests ou la documentation ont changé, aucune version n'est publiée.
- `config/release.json` contient l'adresse du projet Supabase et sa clé publique. Les deux sont
  lisibles dans n'importe quel APK : ce sont les règles d'accès de la base qui protègent les données.
- La version pour Google Play se construit à part, avec une autre clé et sans `UPDATES_REPO` : voir
  [publier-sur-google-play.md](publier-sur-google-play.md).

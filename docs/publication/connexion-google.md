# Activer « Continuer avec Google »

Tout se fait dans un navigateur, gratuitement et sans carte bancaire. Tant que ce n'est pas fait,
le bouton n'apparaît pas dans l'application.

Google doit connaître l'application (1 à 3), Supabase doit accepter ce que Google lui répond (4),
et l'application doit savoir à quel projet Google s'adresser (5).

## 1. Créer le projet chez Google

1. Ouvrir la [console Google Cloud](https://console.cloud.google.com/projectcreate) et créer un
   projet nommé `Pawfolio`.
2. Ouvrir [Google Auth Platform](https://console.cloud.google.com/auth/overview), vérifier en haut
   que le projet `Pawfolio` est choisi, puis **Commencer** (*Get started*).
3. Nom de l'application : `Pawfolio`. Email d'assistance : le tien.
4. Audience : **Externe**.
5. Coordonnées : ton email. Accepter les règles, puis **Créer**.

L'état « Test » suffit : l'application ne demande que le nom et l'adresse, et dans ce cas
[Google laisse entrer tout le monde](https://support.google.com/cloud/answer/15549945), sans liste
de testeurs. Ne pas ajouter de logo : Google demanderait alors une vérification.

## 2. Déclarer l'application Android

Dans [Clients](https://console.cloud.google.com/auth/clients), **Créer un client** :

| Champ | Valeur |
|---|---|
| Type d'application | Android |
| Nom | `Pawfolio Android` |
| Nom du package | `com.pawfolio.pawfolio` |
| Empreinte SHA-1 | `BC:94:EE:50:F1:45:2F:9F:C4:D4:35:99:58:90:D6:7C:4F:43:BF:C4` |

L'empreinte est celle de la clé qui signe les versions publiées sur GitHub. Elle n'est pas
secrète. Il n'y a rien à copier de ce client, mais sans lui Google refuse la connexion.

## 3. Créer le client « Web »

Toujours dans **Clients**, **Créer un client** :

- Type d'application : **Application Web**
- Nom : `Pawfolio Supabase`
- Ne rien mettre dans les origines ni les URI de redirection, sauf pour la version web
  (étape 6).

Copier l'**ID client**, qui finit par `.apps.googleusercontent.com`. Il n'est pas secret. Le
**code secret du client** l'est : ne le donner à personne. L'application Android n'en a pas
besoin.

## 4. Activer Google dans Supabase

1. Ouvrir le projet `pawfolio`, puis **Authentication → Sign In / Providers → Google**.
2. Activer **Enable Sign in with Google**.
3. **Client IDs** : coller l'ID client **Web**.
4. Laisser le secret vide et **Skip nonce checks** désactivé. Si la page exige un secret, coller
   celui du client Web ici, et nulle part ailleurs.
5. **Save**.

## 5. Donner l'ID client à l'application

Ajouter l'ID client **Web** dans `config/release.json` :

```json
"GOOGLE_CLIENT_ID": "….apps.googleusercontent.com"
```

Le bouton apparaît à la version suivante.

## 6. Pour la version web (iPhone)

Dans un navigateur, Google répond à Supabase, qui rouvre ensuite Pawfolio. Chacun doit connaître
l'adresse du suivant.

1. **Chez Google**, dans [Clients](https://console.cloud.google.com/auth/clients), ouvrir
   `Pawfolio Supabase`. Sous **URI de redirection autorisés**, ajouter :

   ```
   https://pkevbngcalyiljkgkyip.supabase.co/auth/v1/callback
   ```

2. Sur la même page, sous **Codes secrets du client**, copier le code secret. Google ne le montre
   en entier qu'à sa création : s'il est caché, en ajouter un nouveau.
3. **Chez Supabase**, dans **Authentication → Sign In / Providers → Google**, le coller dans
   **Client Secret**, puis **Save**. Il ne va nulle part ailleurs.
4. Toujours chez Supabase, dans **Authentication → URL Configuration**, ajouter sous
   **Redirect URLs** :

   ```
   https://st4r4x.github.io/pawfolio/**
   ```

## Bon à savoir

- Une personne qui a déjà un compte avec la même adresse, confirmée, garde ce compte et ses
  animaux.
- Une adresse sans compte Google passe toujours par l'inscription avec mot de passe, donc par un
  email de confirmation.
- « Google n'a pas pu te connecter » alors que le téléphone a un compte Google : le nom du package
  ou l'empreinte du client Android ne correspond pas à l'application installée. Une version
  construite sur ton ordinateur est signée avec une autre clé : il lui faut son propre client
  Android.
- « redirect_uri_mismatch » dans Safari : l'adresse de l'étape 6.1 manque, ou contient une faute.
- Google répond, mais c'est une page vide ou `localhost` qui s'ouvre : l'adresse de l'étape 6.4
  manque.
- Google refuse de se connecter depuis le navigateur intégré à une messagerie (Instagram,
  Messenger…). Il faut ouvrir le lien dans Safari.
- Sur Google Play, Google signe l'application avec sa propre clé. Il faudra un deuxième client
  Android, avec l'empreinte SHA-1 affichée dans la Play Console.

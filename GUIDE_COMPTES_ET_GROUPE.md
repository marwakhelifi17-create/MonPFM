# Activer les comptes (email + code) et le partage entre binômes

L'application fonctionne **sans** cette étape (mode solo). Pour que Marwa, Maria et Hanaa partagent
le même projet, il faut un petit serveur gratuit : **Supabase**. 10 minutes, une seule personne le fait.

## 1. Créer le projet Supabase
1. Va sur https://supabase.com > **Start your project** > connecte-toi avec GitHub.
2. **New project** : nom `monpfm`, choisis un mot de passe de base de données (garde-le), région proche (ex. Frankfurt), **Create**.
3. Attends 1 à 2 minutes que le projet soit prêt.

## 2. Créer les tables
1. Menu de gauche **SQL Editor** > **New query**.
2. Ouvre le fichier `supabase.sql`, copie **tout** son contenu, colle-le, clique **Run**. Tu dois voir « Success ».
   Le script crée aussi les tables de la V3 (profils, messages, rendez-vous, documents) et le bucket de stockage
   privé `documents`. Il peut être relancé sans risque : **si le projet existait déjà, relance-le une fois**.

## 3. Simplifier l'inscription
**Authentication > Providers > Email** : désactive **Confirm email** puis **Save**.
(Sinon, chaque personne doit cliquer sur un lien reçu par email avant sa première connexion.)

## 4. Copier les 2 clés dans l'app
1. **Project Settings > API**.
2. Copie **Project URL** et la clé **anon public**.
3. Ouvre `lib/config.dart` et remplace :
```dart
const supabaseUrl = 'https://xxxxxxxx.supabase.co';
const supabaseAnonKey = 'eyJhbGciOi...';
```
Ne copie JAMAIS la clé `service_role`.

## 5. Relancer
```
cd app
flutter pub get
flutter run -d chrome
```
Pour l'APK : pousse le code sur GitHub (voir le rapport), le workflow reconstruit l'APK avec Internet activé.
En build local, ajoute dans `android/app/src/main/AndroidManifest.xml`, juste avant `<application` :
`<uses-permission android:name="android.permission.INTERNET"/>`

## 6. Utilisation (étudiants et encadrant)
1. **Étudiant 1** : *Espace étudiant* > *S'inscrire*, puis remplit son profil (nom complet, établissement, filière, année,
   **nom et email de l'encadrant**), et clique **Créer le groupe**. Un code apparaît sur l'Accueil (ex. `PFA-X7K2M`).
2. **Binôme** : crée son compte étudiant, remplit son profil (même encadrant), puis saisit le code dans **Rejoindre**.
3. **Encadrant** : *Espace enseignant* > *S'inscrire* **avec l'adresse email que les étudiants ont indiquée**.
   Leurs groupes apparaissent automatiquement dans *Groupes encadrés*.
4. Messages, visioconférence, rendez-vous et documents se trouvent dans l'onglet **Encadrement** (étudiants)
   et dans le détail de chaque groupe (enseignant).

## Comment ça se synchronise
Chaque modification est envoyée au serveur après moins d'une seconde ; chaque appareil vérifie les changements toutes
les 5 secondes. Si deux personnes modifient exactement en même temps, la dernière modification gagne.
Pour éviter les écrasements, mieux vaut ne pas éditer la même tâche à la même seconde.

## Sécurité
Chaque groupe n'est lisible que par ses membres et par l'enseignant dont l'email figure dans le profil d'un étudiant du
groupe (règles RLS dans `supabase.sql`). L'enseignant consulte le projet en lecture seule. Les fichiers sont dans un
bucket privé et ne s'ouvrent que par des liens temporaires (1 h). Le code de groupe fait office de clé d'entrée : ne le
partage qu'avec ton équipe.

Important : l'accès de l'encadrant repose sur son adresse email. Si l'option **Confirm email** est désactivée (étape 3),
n'importe qui peut créer un compte avec une adresse qui ne lui appartient pas. Pour un usage réel, laisse **Confirm email**
activé afin que chaque enseignant prouve qu'il possède son adresse.

La visioconférence utilise Jitsi Meet (meet.jit.si) : le premier participant peut devoir se connecter (Google, GitHub…)
pour ouvrir la salle.

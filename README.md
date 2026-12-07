# MonPFM : suivi de Projet de Fin d'Études (PFA / PFE)

Application Flutter (web, Windows, Android) pour piloter un PFE de bout en bout et en assurer l'encadrement :
planification, suivi de l'avancement, échanges avec l'encadrant, rapports et fiches d'appréciation.
Charte graphique à **touche marocaine** : bleu Majorelle, sable de Marrakech, safran, terre cuite et vert zellige, motifs zellige en étoile à 8 branches, arche mauresque, titres en calligraphie *Amiri*, touches en arabe (« مرحبا بك », « مشروعي »), mode sombre « nuit de Chefchaouen ».

## Deux espaces de connexion
L'écran d'accueil propose **Espace étudiant** et **Espace enseignant**. Chaque compte a un rôle fixe :
un compte étudiant ne peut pas entrer dans l'espace enseignant, et inversement.

### Espace étudiant
- **Profil obligatoire** à la première connexion : nom complet, établissement, filière, année d'études,
  nom et email de l'encadrant (l'email relie automatiquement le groupe à l'encadrant).
- Dans les paramètres du projet, choix du type **PFA** ou **PFE** ; ce type est synchronisé avec le groupe.
- Groupe de projet partagé entre binômes (code `PFA-XXXXX`).
- Accueil : compte à rebours de la soutenance, avancement global, situation par rapport au planning, prochain rendez-vous.
- Kanban par étape (glisser-déposer), journal d'encadrement, préparation de la soutenance, bibliographie APA, recherche Ctrl+K.
- **Encadrement** : messagerie avec l'encadrant, visioconférence, rendez-vous (calendrier), documents :
  envoi du **rapport d'avancement PDF** généré automatiquement, dépôt des **livrables finaux**, consultation des **fiches d'appréciation**.

### Espace enseignant
- **Groupes encadrés** : tableau de bord (nombre de groupes, étudiants, avancement moyen, rendez-vous à venir),
  avec identification visuelle du type PFA/PFE
  et une fiche par projet (étudiants, filière, année, statut : dans les temps / léger retard / retard significatif).
- Détail d'un groupe : avancement par étape, tâches, journal d'encadrement, messages, rendez-vous, documents.
- **Calendrier** des rendez-vous de tous les groupes, planification en présentiel ou en visioconférence.
- **Messages** et **visioconférence** (Jitsi Meet, sans installation) avec chaque groupe.
- **Documents** : réception des rapports d'avancement et livrables, rédaction d'une **fiche d'appréciation**
  (critères notés de 1 à 5, points forts, axes d'amélioration, note proposée) générée en PDF et envoyée au groupe.

## Démarrer (développement)
1. Suivre `GUIDE_COMPTES_ET_GROUPE.md` (exécuter **tout** `supabase.sql`), puis renseigner `lib/config.dart`.
2. Une seule fois : `flutter create --platforms=web,android,windows --project-name monpfm --org ma.monpfm .`
3. `flutter pub get`
4. (Optionnel) icône : `dart run flutter_launcher_icons`
5. `flutter run -d chrome` (ou `-d windows`, ou un téléphone Android branché)

## Obtenir l'APK Android (automatique via GitHub)
1. Crée un dépôt GitHub vide, puis pousse **tout le contenu de ce dossier** (branche `main`) :
   ```
   git init && git add . && git commit -m "MonPFM - touche marocaine"
   git branch -M main
   git remote add origin https://github.com/TON-PSEUDO/NOM-DU-DEPOT.git
   git push -u origin main
   ```
2. Onglet **Actions** : le workflow **Build APK** se lance seul (5 à 8 minutes).
3. L'APK est ensuite disponible dans **Releases → « MonPFM (APK Android) » → `MonPFM.apk`** (lien direct à envoyer par WhatsApp), et aussi dans les artefacts du workflow (`MonPFM-apk`).
4. Sur le téléphone : ouvrir `MonPFM.apk`, autoriser les « sources inconnues » si Android le demande, installer.

## Mettre le site en ligne (lien à donner au jury)
1. **Settings → Pages → Source : GitHub Actions**.
2. Le workflow `deploy-web.yml` construit et publie le site : `https://TON-PSEUDO.github.io/NOM-DU-DEPOT/`.

## Structure du code (`lib`)
| Fichier | Rôle |
|---|---|
| `main.dart` | démarrage, thème clair/sombre, navigation adaptative de l'espace étudiant, Ctrl+K |
| `auth.dart` | choix de l'espace, connexion, profil (école, filière, année, encadrant), groupe |
| `teacher.dart` | espace enseignant : groupes, détail d'un groupe, calendrier, messages, documents |
| `encadrement.dart` | messagerie, visioconférence, rendez-vous et calendrier, documents, fiche d'appréciation |
| `cloud.dart` | accès Supabase : profils, groupes encadrés, messages, rendez-vous, fichiers |
| `theme.dart` | palette marocaine (Majorelle, sable, safran), thèmes clair/sombre, police Amiri |
| `moroccan.dart` | motifs marocains : étoile à 8 branches, zellige, arche mauresque, séparateur, frise |
| `fx.dart` | composants visuels : logo en arche, bandeau zellige, survol, apparitions, écrans vides, squelettes |
| `store.dart` | données du projet, règles métier (avancement, situation / planning), synchronisation |
| `dashboard.dart`, `kanban.dart`, `journal.dart`, `tools.dart`, `focus.dart` | écrans |
| `stats.dart` | graphiques d'avancement et carte d'activité |
| `pdf_export.dart` | rapport d'avancement PDF, fiche d'appréciation PDF |
| `search.dart`, `calendar.dart`, `launch.dart` | recherche, agenda Google, lancement et présentation |

## Notes
- Les données sont enregistrées sur l'appareil (`shared_preferences`) et synchronisées avec Supabase si `config.dart` est rempli.
- Les rappels sont affichés dans l'application. Les notifications système (application fermée) ne sont pas incluses.
- Captures d'écran : lance l'application, fais tes captures et place-les dans `docs/captures/` pour illustrer ce README.

## Documentation
`docs/` : cahier des charges et rapport explicatif (version précédente ; ce README décrit les nouveautés).

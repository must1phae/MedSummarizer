# CareBrief Flutter MVP

Frontend Flutter pour le hackathon CareBrief.

## 1) Pré-requis

- Flutter SDK installé et disponible dans le `PATH`
- Backend FastAPI lancé sur `http://127.0.0.1:8000`

## 2) Initialiser le projet Flutter complet

Comme cette machine n'a pas Flutter installé lors de la génération, initialise le squelette natif (android/ios/web) avec :

```bash
cd carebrief_app
flutter create .
```

Cette commande garde `pubspec.yaml` et `lib/main.dart` (si demandé, répondre oui pour écraser uniquement les fichiers natifs).

## 3) Installer les dépendances

```bash
flutter pub get
```

## 4) Lancer l'app

```bash
flutter run
```

## Notes backend local

- Android Emulator utilise `10.0.2.2` pour joindre le host local (déjà géré dans le code)
- iOS simulator / desktop utilisent `127.0.0.1`

# Kaloriya AI: mobil ilova

Android va iPhone uchun Flutter ilova. Backend: `LifeLogAi`, dizayn qoidalari: `LifeLogAi-front/DESIGN.md`.

Hozir tayyor (demo): email bilan kirish, ro'yxatdan o'tish, email kodi, bugungi kun sahifasi.
Reja: `docs/superpowers/specs/2026-12-25-mobile-v1-design.md`.

## Ishga tushirish

Haqiqiy server bilan:

```bash
flutter run
```

Kompyuterdagi backend bilan (Android emulyatorida):

```bash
flutter run --dart-define=API_URL=http://10.0.2.2:8080/api/v1
```

## iPhone'ga o'rnatish (Mac'siz)

Ilova bulutdagi Mac'da yig'iladi (`.github/workflows/ios.yml`), keyin iPhone USB orqali ulanadi:

```bash
gh workflow run ios.yml
gh run download -n ipa
xtool auth login
xtool install KaloriyaAI.ipa
```

`gh run download` ni yig'ish tugagach (`gh run watch`), `xtool auth login` ni faqat birinchi marta ishga tushiring.
Bepul Apple ID bilan ilova 7 kun ishlaydi, keyin `xtool install` takrorlanadi.

## Tekshirish

```bash
flutter analyze && flutter test
```

## Telefon uchun APK

```bash
flutter build apk --release --target-platform android-arm64
```

Hozircha APK debug kaliti bilan imzolanadi. Odamlarga tarqatishdan oldin alohida imzo kaliti kerak:
kalit almashsa, eski ilova ustiga yangilanish o'rnatilmaydi.

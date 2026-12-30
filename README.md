# LifeLog AI: mobil ilova

Android va iPhone uchun Flutter ilova. Backend: `LifeLogAi`, dizayn qoidalari: `LifeLogAi-front/DESIGN.md`.

Tayyor: email bilan kirish va ro'yxatdan o'tish; ovqat qo'shish (kamera, galereya, matn) va tahrirlash;
bugun, hafta tarixi, vazn; profil, so'rovnoma, xavfsizlik; admin panel
(adminda pastdagi "Profil" ni ikki marta bosib ham ochiladi).
Google bilan kirish va uni ulash bor. Google Cloud'da (LifeLogAI loyihasi) paket nomi va imzo
kalitining SHA-1 i bilan Android OAuth client ochilgan; kalit almashsa, yangisi yoziladi.
Telegram bilan kirish bor: ilova botni ochadi, bot 6 xonali kod beradi (backend:
`/auth/telegram-code`). BotFather sozlamalariga tegilmagan.
Hali yo'q (faqat saytda): Telegram'ni mavjud akkauntga ulash.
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
flutter build apk --release --split-per-abi --target-platform android-arm64
```

`--split-per-abi` shart: usiz versiya kodi kichik chiqadi (2008 o'rniga 8) va telefon yangilashni rad etadi.

Imzo: `android/key.properties` (git'ga kirmaydi) bo'lsa, release APK doimiy kalit bilan imzolanadi;
bo'lmasa sinov kaliti bilan. Kalit faylini va parolini zaxiralab qo'ying.

## Reliz chiqarish

Ilova yangi versiyani GitHub relizidagi `version.json` dan biladi va APK ni o'sha relizdan o'zi yuklaydi
(`lib/features/update`, faqat Android).

1. **Eski ilova yangi server bilan ishlaydimi?** Ishlasa, `version.json` dagi `minSupported` ga tegilmaydi:
   eski ilovalarga yopsa bo'ladigan tavsiya chiqadi. Ishlamasa (API'dan maydon o'chgan, nomi yoki manzili o'zgargan),
   `minSupported` ga ishlay oladigan eng eski versiya yoziladi: undan pastdagilarga yopilmaydigan ekran chiqadi.
2. `pubspec.yaml` dagi `version` (`+` dan keyingi son ham) va `version.json` dagi `latest` ko'tariladi.
   Ular mos kelmasa, `flutter test` yiqiladi.
3. API buziladigan bo'lsa, avval yangi server ishga tushiriladi, keyin darhol reliz chiqariladi.
4. APK yig'iladi (yuqoridagi buyruq) va reliz ochiladi. Teg `v0.4.0`, fayl `KaloriyaAI-0.4.0.apk` ko'rinishida
   bo'lishi shart, ilova havolani shundan tuzadi (ilova nomi o'zgargan, fayl nomi eskicha qoladi):

```bash
V=$(jq -r .latest version.json)
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk "build/KaloriyaAI-$V.apk"
gh release create "v$V" "build/KaloriyaAI-$V.apk" version.json --title "LifeLog AI $V" --notes "Nima yangi"
```

Reliz tavsifi (`--notes`) ilovadagi "Ilovani yangilash" sahifasida ham chiqadi.
`version.json` har relizga qo'shiladi. Qo'shilmasa, ilovalar yangi versiyani ko'rmaydi.
Chegarani relizdan keyin ko'tarish: faylni tuzatib, `gh release upload "v$V" version.json --clobber`.

# LifeLog AI: mobil ilova

Android va iPhone uchun Flutter ilova. Backend: `LifeLogAi`, dizayn qoidalari: `LifeLogAi-front/DESIGN.md`.

Tayyor: email bilan kirish va ro'yxatdan o'tish; ovqat qo'shish (kamera, galereya, matn) va tahrirlash;
bugun, hafta tarixi, vazn; profil, so'rovnoma, xavfsizlik; admin panel
(adminda pastdagi "Profil" ni ikki marta bosib ham ochiladi).
Google bilan kirish va uni ulash bor. Google Cloud'da (LifeLogAI loyihasi) paket nomi va imzo
kalitining SHA-1 i bilan Android OAuth client ochilgan; kalit almashsa, yangisi yoziladi.
Telegram bilan kirish bor: ilova botni ochadi, bot 6 xonali kod beradi (backend:
`/auth/telegram-code`). BotFather sozlamalariga tegilmagan.
Push-bildirishnomalar (Firebase) faqat Android'da: token `PUT /me/push-token` bilan ketadi, chiqishda o'chiriladi,
xabar bosilsa `data.link` dagi sahifa ochiladi (ro'yxati: `appPages`, `lib/features/push/push.dart`). Sozlama fayli `android/app/google-services.json`
git'ga kirmaydi: Firebase Console'dan olib qo'yiladi. Usiz ham ilova yig'iladi, lekin push kelmaydi.
Xabarlar ro'yxati (tepadagi 🔔) serverdan olinadi, shuning uchun iPhone'da ham bor (`lib/features/notifications`).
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

2026-12-31 da Ubuntu'dan iPhone 14 Pro Max'ga (iOS 27.3.1) shu yo'l bilan o'rnatilgan.
xtool **1.27.0 yoki yangiroq** bo'lsin: eskisida Apple ID'ga kirish `-29004` xatosi bilan to'xtaydi.

Eng oson yo'l, telefonni kabel bilan ulab:

```bash
tool/iphone.sh
```

Skript telefonni ko'rsatib, tasdiq so'raydi, GitHub'dagi `main` ning eng yangi versiyasini oladi (kod o'zgargan
bo'lsa, yangisini yig'diradi) va o'rnatadi. Allaqachon o'rnatilgan bo'lsa, yangilaydi va imzoni 7 kunga uzaytiradi.
Push qilinmagan o'zgarishlar telefonga tushmaydi. Ubuntu'da `Ctrl+Alt+I` ga ulangan (faqat shu kompyuterda).

Qo'lda: ilova bulutdagi Mac'da yig'iladi (`.github/workflows/ios.yml`), keyin iPhone USB orqali ulanadi:

```bash
gh workflow run ios.yml
gh run watch
gh run download -n ipa
xtool auth login --mode password
xtool install --usb KaloriyaAI.ipa
```

`xtool auth login` faqat birinchi marta kerak. Asosiy emas, alohida Apple ID ishlating.

Telefonda birinchi marta, ikkalasi ham shart:

1. Settings → Privacy & Security → Developer Mode: yoqing, telefon qayta yongach **Enable** ni bosing.
2. Settings → General → VPN & Device Management → Apple ID emaili → **Trust**.

Bepul Apple ID imzosi 7 kun ishlaydi. Keyin telefonni ulab, `tool/iphone.sh` takrorlanadi;
ilovani o'chirmang, ustidan o'rnatiladi.

Google bilan kirish iPhone'da ham ishlaydi (2026-12-31 da telefonda sinalgan). iOS OAuth client (`LifeLog AI iOS`)
`uz.abdulbosit.calorie` ga ochilgan, ID'lari `ios/Runner/Info.plist` da. xtool bundle ID'ga `XTL-...` qo'shadi,
bu kirishga xalaqit bermaydi.

### Muammo chiqsa

- **`-332000`**: xtool'ning eski versiyasidan qolgan qurilma identifikatori. `xtool auth logout --reset-2fa`
  uni to'liq o'chirmaydi, papkani chetga olib, qayta kiring:
  `mv ~/.config/xtool/data ~/.config/xtool/data.eski`
- **Kompyuter iPhone'ni ko'rmayapti** (`No device found`): qulfini ochib, kabelni qayta ulang va Trust'ni bosing.
- **VPN**: `tool/apple-direct.py` Apple saytlarini VPN'siz, qolganini VPN orqali yuboradi. Birinchi o'rnatish
  shunday qilingan; bu shartmi, tekshirilmagan. xtool `https_proxy` ni o'qimaydi, faqat `XTL_HTTP_PROXY=host:port`.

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
(`lib/features/update`, Android).
iPhone'da xuddi shu xabar va belgi chiqadi, lekin tugma o'rniga "noutbukka ulab, `Ctrl+Alt+I` ni bosing" deyiladi:
yangi kod `main` ga push qilingan bo'lsa, `tool/iphone.sh` uni o'rnatadi. App Store'ga chiqqach, do'kon havolasiga almashadi.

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

Reliz tavsifi (`--notes`) ilovadagi "Ilovani yangilash" sahifasida ham chiqadi, iPhone'da ham. Boshidagi
"Android uchun (...)." va oxiridagi "**O'rnatish:**" qismi ilovada ko'rsatilmaydi, faqat yuklab olish sahifasida turadi.
`version.json` har relizga qo'shiladi. Qo'shilmasa, ilovalar yangi versiyani ko'rmaydi.
Chegarani relizdan keyin ko'tarish: faylni tuzatib, `gh release upload "v$V" version.json --clobber`.

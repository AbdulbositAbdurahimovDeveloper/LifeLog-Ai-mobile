# LifeLog AI mobil ilova, 1-versiya: dizayn hujjati

Sana: 2026-12-25. Holat: tasdiq kutilmoqda.

## 1. Nima va nega

Backend, web sayt va Telegram mini app ishlab turibdi. Endi shu backend bilan ishlaydigan **bitta Flutter ilova** kerak: Android va iPhone uchun bitta kod.

Hozir do'konlarga pul to'lanmaydi, ilova do'konsiz tarqatiladi. Keyin pul to'lanib, App Store va Google Play'ga rasmiy chiqariladi. Shuning uchun kod boshidan do'konga mos yoziladi, faqat do'kon talab qiladigan qismlar keyinga qoladi.

**Muvaffaqiyat belgisi:** odam ilovani o'rnatadi, kiradi, ovqat rasmini yuboradi, savollarga javob beradi, tasdiqlaydi va ovqatni bugungi kunda ko'radi. Android'da ham, iPhone'da ham.

## 2. Chegaralar

**1-versiyaga kiradi:** kirish (email, Google), qisqa so'rovnoma, Bugun, ovqat qo'shish (rasm, matn), Tarix, Vazn, Profil, yangi versiya haqida xabar.

**Kirmaydi:**
- obuna va to'lov (backendda API yo'q);
- admin bo'limi (webda bor);
- Apple orqali kirish (pullik Apple akkaunt kerak);
- Telegram raqam va kod bilan kirish (Figma 52-53, backendda API yo'q);
- server yuboradigan push (eslatma hozirgidek Telegram botdan keladi);
- internetsiz ishlash;
- Figma'dagi qo'shimcha savollar: sog'liq, parhez, til, maqsad vazni (backendda saqlanadigan joy yo'q);
- Figma'dagi "NAMUNA" statistikasi va sharhlari (haqiqiy ma'lumot emas).

**Bo'lmasligi kerak:** 1-versiya uchun backendni o'zgartirish; AI natijasini foydalanuvchi tasdig'isiz saqlash; token yoki parolni logga yozish.

## 3. Ko'rib chiqilgan yo'llar

### Ilovani qanday quramiz

| Yo'l | Yaxshi tomoni | Yomon tomoni |
|---|---|---|
| **Flutter, ekranlar noldan (tanlandi)** | Ikki platformaga bitta kod, kamera va galereya to'liq | Ekranlar qayta yoziladi |
| Saytni WebView ichida ochish | Eng tez | Google WebView ichida kirishni taqiqlaydi, App Store oddiy "o'ralgan sayt"ni rad etishi mumkin |
| Swift va Kotlin'da alohida | Eng "tabiiy" | Ikki barobar ish |

### iPhone uchun qanday yig'amiz

| Yo'l | Holat |
|---|---|
| **xtool** | Swift loyihalarini yig'adi. Flutter'ni yig'masligi rasmiy [28-masalada](https://github.com/xtool-org/xtool/issues/28) yozilgan. Tayyor `.ipa` ni imzolab o'rnata oladi |
| **omarchy-apple-dev** | Flutter'ni yig'adi, lekin faqat release, hot reload yo'q. Arch Linux uchun yozilgan |
| **xcross** | Aynan Flutter uchun. Linux'da yig'adi, bepul Apple ID bilan imzolaydi, o'rnatadi, hot reload bor. iOS 17+ iPhone kerak |
| **Bulutdagi Mac** (Codemagic yoki GitHub Actions) | Rasmiy Xcode bilan imzosiz `.ipa` yig'iladi, `xcross install` uni Ubuntu'dan telefonga o'rnatadi. Hot reload yo'q |

**Apple litsenziyasi.** xtool, xcross va omarchy-apple-dev'ning oddiy rejimi Apple'ning `Xcode.xip` faylidagi iOS SDK'dan foydalanadi. [Apple shartnomasi](https://www.apple.com/legal/sla/docs/xcode.pdf) uni Apple bo'lmagan kompyuterda ishlatishni taqiqlaydi, xcross hujjati ham shuni ogohlantiradi. Bulutdagi Mac yo'lida bu muammo yo'q.

**Ilova kodi ikkala yo'lda ham bir xil.** Tanlov 1-bosqich oxirida, iPhone'dagi birinchi sinovdan oldin qilinadi. Do'konga chiqariladigan rasmiy versiya bulutdagi Mac'da yig'iladi.

## 4. Tarqatish

### Android
- Imzolangan release APK, **arm64** va **arm 32-bit** uchun alohida.
- Joyi: faqat relizlar uchun ochiq GitHub repo (GitHub Releases). Havola saytga va Telegram botga qo'yiladi.
- Imzo kaliti (`.jks`) va paroli git'ga kirmaydi. Egasi kamida ikki joyda nusxa saqlaydi: kalit yo'qolsa, o'rnatilgan ilovani yangilab bo'lmaydi.
- Google 2027-yildan ishlab chiquvchini tekshirishni butun dunyoga kengaytiradi, aniq sana e'lon qilinmagan. Shungacha $25 lik to'liq akkaunt ochish tavsiya etiladi.

### iPhone
- Bepul Apple ID: bitta akkauntga 3 tagacha qurilma, ilova 7 kun ishlaydi, keyin kompyuterga ulab qayta o'rnatiladi. Bu Apple cheklovi, vosita uni o'zgartirmaydi.
- Kompyuterga ulanmagan iPhone egalariga web sayt va Telegram mini app qoladi.
- Imzolash uchun **alohida** Apple ID ishlatiladi. xcross hujjatiga ko'ra Apple bunday akkauntni bloklashi mumkin. Keyin rasmiy akkaunt bo'ladigan Apple ID bu ishga berilmaydi.

### Yangi versiya xabari
2026-12-30 da kelishilgan. Ilova ochilganda va unga qaytilganda eng oxirgi GitHub relizidagi `version.json` ni o'qiydi:

```json
{ "latest": "0.5.0", "minSupported": "0.4.0" }
```

- O'rnatilgan versiya `minSupported` dan past: yopib bo'lmaydigan ekran.
- Faqat `latest` dan past: "Keyinroq" bilan yopiladigan tavsiya, shu versiya uchun ertasigacha qayta chiqmaydi.
- Yangi versiya bor paytda Profil'da qizil "1" turadi. Profil → "Ilovani yangilash": versiyalar, hajmi, reliz tavsifi (GitHub API'dan), "Yangilash" va reliz sahifasiga havola.
- "Yangilash" APK ni ilova ichida yuklaydi va Android'ning o'rnatish oynasini ochadi. Yuklanmasa, brauzer havolasi chiqadi.
- Fayl o'qilmasa, ilova jim davom etadi. iPhone'da ekran chiqmaydi.
- Raqam backend'da emas: server manzili o'zgarganda (0.3.2) ham eski ilova xabarni olishi kerak.
- Do'kon versiyasida bu qism olib tashlanadi: Google Play o'zini yangilaydigan ilovani qabul qilmaydi.

## 5. Ekranlar

Ko'rinish `LifeLogAi-front/DESIGN.md` bo'yicha: "Klinika" ranglari, Inter, shisha yuzalar, och va qorong'i rejim. So'rovnoma ko'rinishi Figma'dan olinadi. Matnlar o'zbekcha (lotin).

Pastki panel: **Bugun · Tarix · [+] · Vazn · Profil**.

| Ekran | Nima bor | API |
|---|---|---|
| Ochilish | Sessiya tekshiruvi | `/auth/refresh`, `/me` |
| Kirish | Email va parol, Google, ro'yxatdan o'tish, Telegram foydalanuvchisiga yo'riqnoma | `/auth/login`, `/auth/google`, `/auth/register` |
| Email kodi | 6 xonali kod, qayta yuborish, 5 daqiqalik hisob | `/auth/verify-email`, `/resend` |
| So'rovnoma | Jins, maqsad, yosh, bo'y, vazn, faollik, so'ng hisoblangan norma. O'tkazib yuborsa bo'ladi | `PATCH /me/profile` |
| Bugun | Kaloriya halqasi, oqsil, yog', uglevod, ovqatlar | `/days/today` |
| Ovqat qo'shish | Kamera, galereya yoki matn, izoh | `POST /meals` |
| Savol | Tayyor javoblar yoki matn, "Bilmayman" | `/answers`, `/skip` |
| Tekshirish | Gramm va nomni tuzatish, taom qo'shish yoki o'chirish, ovqat turi, Tasdiqlash | `/items`, `/confirm`, `/cancel` |
| Ovqat | Tafsilot, rasmlar, tahrir, o'chirish (tasdiq so'raladi) | `/meals/{id}`, `/photos` |
| Tarix | Kunlarni varaqlash, 7 kunlik ustunlar | `/days/{date}`, `/days/week` |
| Vazn | Yozish, grafik, o'zgarish | `/weight` |
| Profil | Tana ma'lumoti, norma, eslatma, AI limiti, ko'rinish rejimi, chiqish | `/me`, `/me/profile`, `/me/limits` |
| Xavfsizlik | Email va parol, Google ulash, hamma qurilmadan chiqish | `/me/credentials`, `/me/credentials/verify`, `/me/password`, `/auth/link-google`, `/auth/logout-all` |

Figma yosh o'rniga tug'ilgan yilni so'raydi. Backend `age` (5..100) saqlaydi, shuning uchun ilova yoshni so'raydi.

### Telegram foydalanuvchilari
Bot yoki mini app orqali kirganlarning akkaunti Telegram'ga bog'langan. Ular ilovaga to'g'ridan-to'g'ri email yoki Google bilan ro'yxatdan o'tsa, **yangi bo'sh akkaunt** ochiladi va backend ikkalasini birlashtirmaydi.

Shuning uchun Kirish ekranida ko'rinadigan yozuv bo'ladi: *"Telegram'da foydalanganmisiz? Avval saytda Profil → Xavfsizlik bo'limida email va parol qo'ying yoki Google'ni ulang."* Backendda bu imkoniyat allaqachon bor.

## 6. Texnik tuzilish

```
lib/
  app/        router, tema, sozlamalar
  core/       api mijoz, tokenlar, xatolar, umumiy vidjetlar
  features/
    auth/  onboarding/  day/  meals/  weight/  profile/  update/
```

Har bir bo'lim: `api` (so'rovlar va modellar), `controller` (holat), `ui` (ekranlar). Bo'limlar bir-birining ichki fayllarini ishlatmaydi.

| Vazifa | Paket |
|---|---|
| Holat | `flutter_riverpod` |
| Tarmoq | `dio` |
| Sahifalar | `go_router` |
| Refresh tokenni saqlash | `flutter_secure_storage` |
| Google kirish | `google_sign_in` |
| Kamera, galereya | `image_picker` |
| Vazn grafigi | `fl_chart` |
| Versiya, havola, oddiy sozlama | `package_info_plus`, `url_launcher`, `shared_preferences` |

- Ilova ID: `uz.abdulbosit.calorie`. Birinchi APK tarqatilgach o'zgartirib bo'lmaydi.
- Android: minSdk 24. iOS: Flutter'ning standart minimal versiyasi.
- Backend manzili yig'ishda beriladi: ishlab chiqishda `http://10.0.2.2:8080/api/v1`, relizda `https://api.lifelogai.abdulbosit.uz/api/v1`. Shifrlanmagan HTTP faqat debug yig'ishda ochiq.
- Swagger'da hamma javob bitta umumiy tur bilan yozilgan, modellarni undan yaratib bo'lmaydi. Modellar `docs/api-documentation` bo'yicha qo'lda yoziladi.

### Tokenlar
- Access token xotirada, refresh token qurilmaning himoyalangan xotirasida.
- `401 UNAUTHORIZED` kelsa, **bitta** refresh yuboriladi, qolgan so'rovlar uni kutadi va qaytariladi.
- Yangi refresh token darhol yoziladi: eskisi 30 soniyadan keyin ishlatilsa, server sessiyani bekor qiladi.
- `401 INVALID_CREDENTIALS` refresh boshlamaydi.
- Refresh ham 401 bersa, tokenlar o'chiriladi va Kirish ochiladi. Tarmoq xatosida tokenlar **o'chirilmaydi**.

### Rasm
Uzun tomoni 1280 px, JPEG, sifat 82 (webdagi bilan bir xil). iPhone'ning HEIC rasmi ham JPEG qilinadi, chunki backend faqat JPEG va PNG oladi. Rasm havolasi 10 daqiqa yashaydi, eskirsa qayta so'raladi.

### Ovqat oqimi
`POST /meals` bir nechta qoralama qaytarishi mumkin, ular navbat bilan ko'rsatiladi. Har amaldan keyin holat server javobi bilan to'liq almashtiriladi. `409 MEAL_NOT_ACTIVE` kelsa, ovqat qayta yuklanadi. AI javobini kutish vaqti 90 soniya. Vaqt tugasa, so'rov o'zi takrorlanmaydi (ikki marta yozilmasin), foydalanuvchiga tugma chiqadi.

### Xatolar
Webdagi `errors.ts` jadvali asosida kod bo'yicha o'zbekcha matn. `RATE_LIMITED` da `Retry-After` vaqti ko'rsatiladi. `AI_LIMIT_USER` da limit yangilanish vaqti yoziladi: Toshkent vaqti bilan 00:00. Internet yo'q bo'lsa, "Qayta urinish" tugmasi chiqadi.

### Maxfiylik
Birinchi rasm yoki matndan oldin ilova bir marta aytadi: ma'lumot tahlil uchun AI xizmatiga yuboriladi. Rozi bo'linmasa, yuborilmaydi.

### Google kirish
Backend bitta `GOOGLE_CLIENT_ID` ni tekshiradi. Ilova web client ID'ni `serverClientId` qilib beradi, shunda token o'sha ID uchun chiqishi kerak. Google Cloud'da Android client (reliz kalitining SHA-1 izi bilan) va iOS client ham kerak. Bu ikkala platformada birinchi bosqichda sinaladi. Ishlamasa, email bilan kirish qoladi.

## 7. Sinov

- **Unit:** token yangilash (parallel 401, tarmoq uzilishi, bekor sessiya), xato matnlari, versiya solishtirish, modellar (API hujjatidagi JSON namunalari bilan).
- **Vidjet:** kirish, email kodi, savol turlari, tekshirish ekrani, so'rovnoma.
- **To'liq oqim:** `LifeLog_API36` emulyatorida mahalliy backend bilan: kirish → matndan ovqat → savol → tasdiq → Bugun.
- **Haqiqiy qurilma:** kamida bitta Android telefon va bitta iPhone, kamera va Google kirish bilan. Bajarilmasa, reliz yozuvida aytiladi.

## 8. Bosqichlar

1. **Asos:** loyiha, tema, API mijoz, email va Google kirish.
2. **Bugun va Tarix.**
3. **Ovqat qo'shish:** rasm, matn, savollar, tekshirish.
4. **So'rovnoma, Vazn, Profil, Xavfsizlik.**
5. **Android relizi:** ikonka, imzo kaliti, versiya xabari, APK, haqiqiy telefonda sinov.
6. **iPhone:** to'liq ilovani o'rnatish va haqiqiy telefonda sinov.
7. **Keyin, do'kon uchun:** quyidagi bo'lim.

iPhone'ga xos xato oxirida chiqmasligi uchun 1-bosqichdan keyin yig'ish yo'li tanlanadi va ilova bir marta iPhone'da ochib ko'riladi.

## 9. Do'konga chiqishda qo'shiladi

- Apple Developer ($99/yil) va Google Play ($25, bir marta).
- Apple orqali kirish: ilova va backendda.
- Akkauntni ilovadan o'chirish: backendda API kerak.
- Maxfiylik siyosati sahifasi, do'kon rasmlari va tavsiflari.
- Obuna bo'lsa: iPhone'da Apple ichki to'lovi, backendda to'lov API'si.
- Google Play'da yangi shaxsiy akkaunt uchun 12 kishilik 14 kunlik sinov.
- Android imzosi: Play'ga ham **shu kalit** beriladi, aks holda APK foydalanuvchilari Play versiyasiga ustidan yangilay olmaydi.

## 10. Egasidan kerak

| Nima | Qachon |
|---|---|
| Google Cloud'da Android va iOS OAuth client | 1-bosqich |
| Ilova ikonkasi (1024×1024 PNG) va Figma rasmlari | 4-5-bosqich |
| Relizlar uchun GitHub repo | 5-bosqich |
| Imzo kaliti nusxasini saqlash | 5-bosqich |
| iOS 17+ iPhone, USB kabel, alohida Apple ID | 1-bosqich oxiri, 6-bosqich |

## 11. Hali tekshirilmagan

- xcross Flutter **3.50.4** bilan: uning avtomatik testlari 3.47.2 da yuradi.
- xcross'ni shu kompyuterda: o'rnatilmagan. `Xcode.xip` bir necha GB, diskda 21 GB bo'sh.
- Google kirish iPhone'da bepul Apple ID imzosi bilan.
- `storage.googleapis.com` bu tarmoqda uzilib turadi, birinchi reliz yig'ish bir necha urinish olishi mumkin.

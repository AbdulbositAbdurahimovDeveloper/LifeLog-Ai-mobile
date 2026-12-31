# iPhone uchun Liquid Glass: dizayn va ish rejasi

Sana: 2026-12-31. Holat: tasdiqlangan (suhbatda).

**Yangilanish (0.5.0):** iPhone'da ma'qul kelgach, shu ko'rinish Android'da ham yoqildi (`liquidGlass`). Android'ning uchta tizim tugmasi panel va varaq ostida qolmaydi. Quyidagi "Android o'zgarmaydi" 0.5.0 gacha edi.

**Yangilanish (0.5.1):** paketning paneli, varag'i va dialogi Android'da qotardi. Endi Android ularni oddiy shakllar bilan o'zi chizadi (`lightGlass`), xiralashtirish yo'q. iPhone'da paketniki qoladi.

## Nima va nega
iPhone'da ilova Android ilovasiga o'xshab turardi: tekis taxta panel, Material ikonka va dialoglar, blur yo'q. Maqsad: hamma ekran iPhone'da Apple'ning Liquid Glass uslubida, silliq va shaffof.

**O'zgarmaydi:** Android ko'rinishi, ranglar, matnlar, ekranlar tartibi, backend.

## Ko'rib chiqilgan yo'llar
| Yo'l | Xulosa |
|---|---|
| `liquid_glass_widgets` (**tanlandi**) | Flutter ichida shader, yorug'lik sinishi va linza bor |
| Apple'ning o'z `UIGlassEffect` i | Platform view: og'irroq, modal oynalar bilan ustma-ust tushish muammosi |
| O'zimiz `BackdropFilter` bilan | Faqat xira oyna, Liquid Glass emas |

## Qoidalar
- Shisha faqat boshqaruv qatlamida: pastki panel, "+", orqaga tugmasi, varaq, dialog, kamera tugmalari. Kartochka va qatorlar tekis: raqam o'qilsin, telefon qiynalmasin.
- Platforma bitta joydan aniqlanadi: `liquidGlass` (`lib/app/platform.dart`). Shisha vidjetlari faqat `lib/core/glass.dart` da.
- iPhone kartochkasida soya yo'q: superellips uchun soya blur'i qimmat.
- "+" menyusi iPhone'da varaq emas: Galereya, Kamera, Yozish tugmaning o'zidan yelpig'ichdek aylanib chiqadi, "+" esa "×" ga aylanadi (`GlassFanButton`). Avval yegan ovqatlar ularning ustida. Android'da avvalgi varaq.

## Ish rejasi
1. `lib/app/platform.dart`, `lib/app/icons.dart`: `liquidGlass`, `AppIcons` (iPhone'da SF uslubidagi ikonkalar).
2. `lib/core/glass.dart`: `GlassRoot`, `GlassTabs`, `GlassPageBar`, `GlassCircleButton`, `showGlassSheet`, `showGlassConfirm`, `SwitchRow`, `pickTime`.
3. `AppPage`, `GlassCard`, `RowTile`, `showSheet`, `confirmDialog`: iPhone tarmog'i.
4. Bosh qobiq va admin: suzuvchi panel. Kamera: shisha tugmalar.
5. `test/app_test.dart`: iPhone variantida panel, "+" menyusi, dialog, vaqt tanlash, admin ikki bosish, orqaga, kichik ekran va katta shrift.

## Diqqat
- Kichik ekran va 1.6x shrift: panel yozuvlari sig'sin.
- Klaviatura ochilganda varaqdagi maydon ko'rinsin.
- Ro'yxat oxiri suzuvchi panel ostida qolib ketmasin.
- `minimal` rejim va "Reduce Transparency": matn o'qilsin (paket o'zi hal qiladi).
- "Reduce Motion": "+" menyusi aylanmasdan ochiladi.
- Qotish faqat telefonda o'lchanadi.

# v0.7 Localization Spec: Thai and English

Owner approved 2026-11-22. Start after the intro story work is reported. The intro strings are localized here.

## Goal

- The game is fully playable in **English** and **Thai**.
- The player picks the language on first launch, **before the intro**.
- The language can be switched any time in Settings and applies at once.

## A. First-launch flow

1. **First launch** (no `language` saved): show a simple language picker before anything else.
   - Two big buttons, "English" and "ภาษาไทย", over the main-menu background.
   - Each button is written in its own language.
2. Save the choice, then play the intro (it already plays only on first launch).
3. **Later launches** go straight to the menu in the saved language.
4. Save `language` (`en` / `th`) in `user://menu_settings.cfg` next to the other settings.
   - Missing or invalid value = first-launch flow.
   - Old settings files must load fine and then show the picker once.

## B. Settings

- Add a **Language** row: English / ภาษาไทย.
- Switching applies immediately, everywhere, without restarting. That includes text that code builds dynamically: rebuild or refresh on `NOTIFICATION_TRANSLATION_CHANGED`.

## C. Implementation

- Use Godot's built-in localization: `TranslationServer` plus a CSV, `localization/strings.csv`, with columns `keys,en,th`, registered in Project Settings.
- **Every player-visible string** goes through a translation key:
  - menus, HUD, modals, path cards, room and reward text, shop, UPGRADES, recipe book, results, tutorial/help, settings, version label, intro and story text, boss intros, hero select
  - data resources: weapons, fusions, heroes, upgrade cards, passives, rooms, events, meta upgrades
  - Data stores keys (for example `weapon.whip.name`), not display text.
- Text with numbers uses placeholders (`{gold}`, `{n}`), never string concatenation, so Thai word order can differ.
- Numbers stay as Arabic digits in both languages.
- **Thai line breaking:** enable `internationalization/locale/include_text_server_data` so Thai (written without spaces) wraps correctly on Android. Check this in the export.

## D. Font (owner approval needed for the exact font; default below)

- The current UI uses Godot's default font, which has **no Thai glyphs**. Thai would show as boxes on Android.
- **Default choice:** **Kanit** (Google Fonts, SIL Open Font License, free).
  - Bundle Regular and SemiBold in `assets/fonts/`.
  - Set it as the project's default theme font, with the current Latin look as fallback only if Kanit lacks a glyph.
  - Record it and its license in `docs/asset-register.md`.
  - If the owner picks another OFL Thai font, swap it in the same place.
- Thai has vowels and tone marks above and below the line. Check that no label, button, card or text box clips them. Increase line spacing or heights where needed, and keep the 960×540 layout.

## E. Translation

- Fill the `en` column from the current English text and the intro spec.
- Fill the `th` column using the glossary and story text below.
- For any string not listed, write natural, short Thai game UI text. The owner will review the CSV.

**Glossary (use these terms consistently)**

| English | Thai |
|---|---|
| Gold | ทอง |
| Coins | เหรียญ |
| Upgrade card | การ์ดอัปเกรด |
| Fusion / Fuse | หลอมรวม |
| Recipe Book | ตำราหลอมรวม |
| Level Up | เลเวลอัป |
| Passive | สกิลติดตัว |
| Hero | ฮีโร่ |
| Dash | แดช |
| Combat / Elite / Challenge / Treasure / Shop / Rest / Event | ต่อสู้ / ศัตรูชั้นยอด / ท้าทาย / สมบัติ / ร้านค้า / พักผ่อน / เหตุการณ์ |
| Mini Boss / Final Boss | มินิบอส / บอสใหญ่ |
| Room | ห้อง |
| UPGRADES | อัปเกรด |
| Choose your path | เลือกเส้นทาง |
| Victory / Defeat | ชนะ / พ่ายแพ้ |
| Sword / Bow / Staff / Vine Whip | ดาบ / ธนู / ไม้เท้า / แส้เถาวัลย์ |

**Proper names**
- Aldric = อัลดริก
- Hollowmere = ฮอลโลว์เมียร์
- Hero names stay English in both languages: Warrior, Archer, Vine Warden.

**Fusion weapons**

| English | Thai |
|---|---|
| Vinelash Bow | ธนูเถาหนาม |
| Runeblade | ดาบรูน |
| Storm Edge | ดาบพายุ |
| Chain Blade | ดาบโซ่ |
| Arcane Barrage | ธนูอาร์เคน |
| Thunder Lash | แส้สายฟ้า |

**Intro panels (Thai)**

| # | Text |
|---|---|
| 1 | นานมาแล้ว อาณาจักรทั้งสี่แห่งศิลา เวทมนตร์ เหล็กกล้า และพงไพร ตั้งตระหง่านอยู่เหนือห้วงลึก |
| 2 | แล้ววันหนึ่ง "หัวใจ" ก็ตื่นขึ้นเบื้องล่าง และกลืนทุกอาณาจักรลงไปกลายเป็นดันเจี้ยนที่ไม่มีวันสิ้นสุด |
| 3 | อัลดริก ผู้พิทักษ์คนสุดท้าย ผนึกมันไว้หลังประตูทอง และผนึกนั้นก็อยู่มานานถึงห้าสิบปี |
| 4 | *ฮอลโลว์เมียร์ ห้าสิบปีต่อมา* — "ถ้าหลานได้อ่านจดหมายนี้ แปลว่าผนึกกำลังจะพังแล้ว ทุกสิบนาทีหัวใจจะเต้นหนึ่งครั้ง และประตูจะเปิดออก เข้าไปเถอะ เอาอะไรกลับมาได้ก็เอามา แต่อย่าอยู่ข้างในนานเกินไป — ปู่" |
| 5 | ประตูกำลังเปิดออก… เจ้ามีเวลาสิบนาที |

**Hero lines (Thai)**

| Hero | Text |
|---|---|
| Warrior | หลานของอัลดริก สวมผ้าพันคอสีแดงที่ปู่ทิ้งไว้ให้ |
| Archer | นักล่าแห่งฮอลโลว์เมียร์ ผู้ติดหนี้ชีวิตอัลดริก |
| Vine Warden | ผู้พิทักษ์คนสุดท้ายแห่งพงไพร หลงอยู่ในห้วงลึกมานานหลายปี |
| Vine Warden (locked) | ฟื้นฟูศาลเจ้าแห่งพงไพร เพื่อเรียกเขากลับบ้าน |

**Boss intros (Thai)**

| Boss id | Name | Line |
|---|---|---|
| stone_guardian | ผู้พิทักษ์โบราณ | ศิลายังจดจำคำสาบานของมัน |
| arcane_bishop | บิชอปอีเธอร์ | คำอธิษฐานในที่แห่งนี้ไม่เคยได้รับคำตอบ |
| steam_juggernaut | จักรกลไอน้ำยักษ์ | เตาหลอมที่นี่ไม่เคยมอดดับ |
| grove_warden | ผู้พิทักษ์พงไพร | รากไม้ยึดทุกสิ่งที่หัวใจพรากไป |
| temple_colossus | ยักษ์ศิลาแห่งวิหาร | หัวใจสวมใบหน้าของราชาศิลา |
| astral_nexus | แกนดารา | หัวใจสวมใบหน้าของผู้หยั่งรู้ดวงดาว |
| forge_lord | เจ้าแห่งเตาหลอมลาวา | หัวใจสวมใบหน้าของราชาเหล็กกล้า |
| elder_treant | พฤกษาบรรพกาล | หัวใจสวมใบหน้าของต้นไม้ต้นแรก |

**Other story lines (Thai)**

| Where | Text |
|---|---|
| Victory | หัวใจสะดุดไปหนึ่งจังหวะ… แต่มันจะเต้นอีกครั้ง |
| Defeat | ประตูพ่นเจ้าออกมา หัวใจยังคงเต้นต่อไป |
| UPGRADES subtitle | โรงฝึกของอัลดริก |

## F. Tests: `tests/v07_localization_test.gd`

Cover:
- Every key has non-empty `en` and `th`.
- Placeholders match between columns.
- No hard-coded player-visible English remains in UI scripts. Scan for string literals passed to labels and buttons; allowlist debug text.
- First-launch picker appears once and saves; old settings files are handled.
- Switching language in Settings updates the open menu.
- The bundled font has every character used in the `th` column.
- Run a full simulated run in Thai with no missing keys (no raw key text shown).

## G. Build and report

- Bump to the next alpha and export.
- Render review images of the main screens in **both** languages: picker, menu, path cards, level-up, recipe book, UPGRADES, results, one intro panel.
- Report any string where the Thai is much longer than the English and had to be shortened.
- Real-phone checks: Thai rendering and line breaks, clipped vowels and tone marks, readability.

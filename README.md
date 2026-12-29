# LAST SIGNAL

> *The last signal is not a call for help.*

Birinchi shaxs psixologik sirli survival o'yini. Godot 4 + GDScript. Barcha 3D modellar,
teksturalar va tovushlar kod orqali protsedural yaratiladi: tashqi asset, pullik API va
internet kerak emas.

**Holat:** 1-faza (loyiha + o'yinchi) va 1-bob "Arrival" to'liq o'ynaladi. Keyingi boblar fazalar bo'yicha qo'shiladi.

## Talablar

- Windows 10/11, Vulkan qo'llab-quvvatlaydigan GPU (Forward+ renderer)
- [Godot 4.8 stable](https://godotengine.org/download) (standart, .NET emas)

## Ishga tushirish

1. Godot 4.8 ni oching → **Import** → `project.godot` ni tanlang → **Run (F5)**.
2. Yoki terminaldan:

```powershell
& "C:\path\to\Godot_v4.8-stable_win64.exe" --path "D:\LAST SIGNAL"
```

Birinchi ishga tushishda protsedural tovushlar yaratilib `user://audio_cache_v1` ga keshlanadi.

## Boshqaruv

| Tugma | Amal |
|---|---|
| W A S D | Yurish |
| Sichqoncha | Atrofga qarash |
| Shift | Yugurish (stamina) |
| Ctrl / C | Cho'kkalash |
| E | O'zaro ta'sir / olish |
| F | Fonar (batareya sarflanadi) |
| R | Radio |
| Sichqoncha g'ildiragi, ← → | Radio chastotasini 0.1 MHz ga sozlash |
| ↑ ↓ | Chastotani ±1 MHz |
| 1 2 3 | Dialog tanlovlari |
| I / Tab | Inventar |
| M | Xarita |
| Esc | Pauza menyusi |

## Loyiha tuzilmasi

```
scenes/              Minimal sahnalar (root node + skript)
scripts/core/        SettingsManager, GameState, SaveManager (autoload)
scripts/systems/     Inventory, QuestSystem, DialogueSystem, RadioSystem (autoload)
scripts/audio/       AudioManager + ProceduralAudio (kod orqali tovush sintezi)
scripts/data/        ItemDB, QuestDB, RadioDB (stansiyalar va dialog daraxtlari)
scripts/player/      First-person controller
scripts/interaction/ Interactable, Pickup, TriggerZone
scripts/world/       Orol relyefi, o'rmon, props, 1-bob plyaji, world root
scripts/ui/          HUD, radio paneli, inventar, xarita, pauza, sozlamalar, bosh menyu
shaders/             Okean shaderi
tests/               Headless o'yin testi va skrinshot runner
```

### Asosiy tizimlar

- **Radio** — `RadioDB.STATIONS` da har bir stansiyaning chastotasi, manba koordinatasi va
  radiusi bor. Signal kuchi o'yinchi manbaga yaqinlashgani sari oshadi. Aniqlik
  (clarity) = kuch × sozlash aniqligi. Aniqlik yetarli bo'lsa stansiya navbatdagi xabarni
  ijro etadi; signal yo'qolsa uzatish uziladi.
- **Dialog** — holatga asoslangan: har bir tugun `requires`/`excludes` flaglari, tanlovlar,
  `set_flags`, `trust`, `objective`, `give_item` bilan. `call: true` xabarlar shartlari
  bajarilganda "kiruvchi signal" sifatida e'lon qilinadi (masalan, o'yinchi AI ni tinglamasa).
- **Ovoz** — radio ovozlari OS ning oflayn text-to-speech dvigateli orqali (sozlamalarda
  o'chirish mumkin). Subtitrlar doim mavjud.
- **Saqlash** — `user://saves/*.json`: 3 qo'lda slot + checkpoint autosave.

## Testlar

```powershell
.\tools\Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/test_runner.tscn
```

1-bobni boshidan oxirigacha avtomatik o'ynaydi (32 tekshiruv: harakat, qayiq, fonar,
batareya, radio, 88.4/96.2 uzatishlar, AI reaksiyalari, bob yakuni, save/load).
Vizual tekshiruv uchun (oyna ochiladi, `build/screens/` ga PNG saqlaydi):

```powershell
.\tools\Godot_v4.8-stable_win64_console.exe --path . res://tests/screenshot_runner.tscn
```

`tools/` papkasi gitignore qilingan — Godot binarini o'zingiz qo'yasiz.

## Windows eksport

1. Godot editor → **Editor → Manage Export Templates → Download and Install** (bir marta).
2. **Project → Export** → "Windows Desktop" preset allaqachon sozlangan.
3. **Export Project** → `build/windows/LastSignal.exe` (PCK ichiga joylangan, bitta fayl).

Yoki terminaldan (shablonlar o'rnatilgandan keyin):

```powershell
.\tools\Godot_v4.8-stable_win64_console.exe --headless --path . --export-release "Windows Desktop" build/windows/LastSignal.exe
```

## Ishlab chiqish rejasi

| Faza | Mazmun | Holat |
|---|---|---|
| 1 | Loyiha, o'yinchi, 1-bob (plyaj, qayiq, fonar, radio, birinchi uzatish) | ✅ |
| 2 | O'rmon, texnik kulbasi, interaction kengaytmasi | ⏳ |
| 3 | Radio chastota jumbog'i, 91.7 / 103.5 / 108.0 stansiyalar | ⏳ |
| 4 | Generator (3 ta saqlagich), xavfsizlik eshigi kodi, quvvat taqsimoti | ⏳ |
| 5 | Bunker va laboratoriya, AI loyihasi hujjatlari | ⏳ |
| 6 | Uchta yakun + post-credit sequel teaser | ⏳ |
| 7 | Ovoz dizayni va vizual sayqal | ⏳ |
| 8 | Optimizatsiya, test, Windows build | ⏳ |

# LAST SIGNAL

> *The last signal is not a call for help.*

**⬇ Yuklab olish / Download:** [LastSignal-v0.3-windows.zip](https://github.com/atomic2551/last-signal/releases/latest) — Windows 10/11, o'rnatish shart emas.

Birinchi shaxs psixologik sirli survival o'yini. Godot 4 + GDScript. Barcha 3D modellar,
teksturalar va tovushlar kod orqali protsedural yaratiladi: tashqi asset, pullik API va
internet kerak emas.

**Holat:** 6 ta bob, 5 ta jumboq, 3 ta yakun va post-credit teaser to'liq o'ynaladi (~30 daqiqa).

**Tillar:** o'zbekcha va inglizcha. Til birinchi ishga tushirishda so'raladi, keyin bosh menyuning yuqori o'ng burchagidan yoki Sozlamalardan almashtiriladi. Radio ovozlari inglizcha (Windows'da o'zbekcha oflayn ovoz yo'q), subtitrlar tanlangan tilda chiqadi.

![Main menu](docs/screenshots/main-menu.jpg)

| | |
|---|---|
| ![First contact on 88.4 MHz](docs/screenshots/radio-first-contact.jpg) | ![Forest path](docs/screenshots/forest-path.jpg) |
| ![Radio tower](docs/screenshots/radio-tower.jpg) | ![Bunker corridor](docs/screenshots/bunker-corridor.jpg) |
| ![AI core](docs/screenshots/ai-core.jpg) | ![Ending: The Truth](docs/screenshots/ending-truth.jpg) |

## English

**LAST SIGNAL** is a ~30-minute first-person psychological mystery for Windows, built in Godot 4.8
with GDScript. Twelve years after Kestrel Research Station went silent, a voice on 88.4 MHz asks for
help. You land on the island, restore its power, tune a portable radio to find what the scientists
hid, and descend to the AI core, where you learn who you used to be.

- Interactive radio (87.5–108.0 MHz) with distance-based signal strength and five stations
- State-based dialogue: the AI reacts to what you find and to whether you obey it
- Five puzzles: generator fuse order, hidden frequency, keypad code, power routing, final choice
- Three endings with their own cinematics, and an ending-dependent *LAST SIGNAL II* teaser
- Every model, texture and sound is generated in code; voices are pre-rendered offline with Kokoro-82M (Apache-2.0, `tools_src/audio/render_voices.py`)
- Save/load with checkpoints, settings, map, inventory and document reader
- Original piano soundtrack and designed sound effects, synthesized by scripts in `tools_src/audio`
- Living night: rain showers with lightning, fireflies, a distant foghorn, smooth camera via physics interpolation
- English and Uzbek, switchable at any time; the full-game test runs in Uzbek
- Headless playthrough tests cover the whole game (73 checks)

Run: open `project.godot` in Godot 4.8 and press F5. Controls and export steps are below (in Uzbek, commands are universal).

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

1-bobni batafsil tekshiradi (32 tekshiruv). Butun o'yin o'zbek tilida (6 bob, barcha jumboqlar, uchala yakun, 41 tekshiruv):

```powershell
.\tools\Godot_v4.8-stable_win64_console.exe --headless --path . res://tests/full_game_runner.tscn
```

FPS benchmark va real vaqtdagi ovoz tekshiruvi: `tests/benchmark_runner.tscn`, `tests/audio_runner.tscn`.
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

## Musiqa va ovoz

Saundtrek to'liq original: yumshoq pianino, pad va uzun reverb, sokin ambient o'yin musiqasi uslubida.
Har bir nota `tools_src/audio/compose_music.py` da sintez qilinadi (numpy + soundfile), natija `assets/music/*.ogg`:
*Kestrel* (menyu), *Fog* (orol), *Beneath* (bunker), *Dawn* (yakunlar). Musiqa vaqti-vaqti bilan chalinadi,
treklar orasida jimlik qoladi, dialog paytida pasayadi.

Effektlar (`tools_src/audio/make_sfx.py` → `assets/sfx/`): uzoqdagi mayoq signali, momaqaldiroq, yomg'ir,
chigirtkalar, qum/o't/yog'och/metallda qadamlar, g'ichirlash, yurak urishi, topilma uchun pianino signali.

```powershell
python -m pip install --user numpy soundfile
python tools_src/audio/compose_music.py
python tools_src/audio/make_sfx.py
```

## Tarjima

Matnlar `scripts/data/locale_uz*.gd` fayllarida: kalit — inglizcha asl matn, qiymat — o'zbekcha.
Godot Label/Button matnlarini avtomatik tarjima qiladi; qismlardan yig'iladigan matnlar `tr()` bilan o'ralgan.

## O'yin tuzilmasi

| Bob | Joy | Asosiy voqea |
|---|---|---|
| 1. Arrival | Plyaj, qayiq, iskala, KS-02 | Fonar, radio, 88.4 MHz dagi birinchi ovoz |
| 2. The Forest | So'rovchilar lageri, texnik kulbasi | Kalit, birinchi saqlagich, jurnal |
| 3. Power Restoration | Kulba, ob-havo ustuni, generator | 3 ta saqlagich + YASHIL→QIZIL→KO'K tartibi (1-jumboq) |
| 4. The Hidden Frequency | Radio minorasi | 88.4 + 7.8 = 96.2 MHz yashirin ogohlantirish (3-jumboq) |
| 5. The Underground Facility | Bunker, laboratoriya | Kod 1703 (2-jumboq), 9 birlik quvvat taqsimoti (4-jumboq) |
| 6. The Last Signal | AI yadrosi | Yakuniy qaror (5-jumboq) |

**Yakunlar:** SHUTDOWN → *The Escape*, UPLINK → *The Transmission*, LETHE REVERSAL → *The Truth*
(faqat 7 ta yashirin hujjatning hammasi topilsa ochiladi). Har bir yakunning o'z kinematik sahnasi,
titrlar va yakunga qarab o'zgaradigan *LAST SIGNAL II* teaseri bor.

## Ishlab chiqish rejasi

| Faza | Mazmun | Holat |
|---|---|---|
| 1 | Loyiha, o'yinchi, 1-bob | ✅ |
| 2 | O'rmon, texnik kulbasi, so'qmoqlar | ✅ |
| 3 | Radio stansiyalari 91.7 / 96.2 relay / 103.5 / 108.0 | ✅ |
| 4 | Generator, kod eshigi, quvvat taqsimoti jumboqlari | ✅ |
| 5 | Bunker, laboratoriya, AI yadrosi | ✅ |
| 6 | Uchta yakun + post-credit teaser | ✅ |
| 7 | Ovoz (ayol TTS ovozi, mashina shovqinlari), post-process, shamol, tuman | ✅ |
| 8 | Chunk/culling optimizatsiyasi, to'liq o'yin testi | ✅ |

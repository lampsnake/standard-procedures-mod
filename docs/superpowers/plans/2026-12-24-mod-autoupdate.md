# Автообновление мода Standard Procedures — план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Лаунчер `SPModLauncher.exe`, который сам обновляет мод из GitHub Releases (дельта от `.pck.orig`, иначе полный `.pck`) и запускает игру; плюс выпуск релиза `v1.0.0`.

**Architecture:** C# 5 / .NET Framework 4.x (`csc.exe`), один exe: WinForms-лаунчер + CLI-режимы `--pack` и `--update-only`. PCK пересобирается детерминированным упаковщиком из `.pck.orig` + overlay; тем же упаковщиком собирается полный PCK релиза, поэтому SHA-256 совпадает. Исходники мода, лаунчер и скрипты сборки/релиза лежат в `ModDev/` = репозиторий `lampsnake/standard-procedures-mod`.

**Tech Stack:** C# 5 (`C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe`), WinForms, `System.IO.Compression`, `System.Net.Http`, `JavaScriptSerializer` (`System.Web.Extensions`); PowerShell 5.1; Python 3.12 для тестов; `gdre_tools.exe` для компиляции GDScript; `gh` CLI.

**Spec:** `ModDev/docs/superpowers/specs/2026-12-24-mod-autoupdate-design.md`

## Global Constraints

- Windows only; один exe `SPModLauncher.exe` без внешних зависимостей, компилируется встроенным `csc.exe` (C# 5: без интерполяции строк, `?.`, `nameof`, кортежей, локальных функций).
- Манифест: `https://github.com/lampsnake/standard-procedures-mod/releases/latest/download/manifest.json`; ассеты релиза: `manifest.json`, `overlay.zip`, `Standard_Procedures.pck`, `SPModLauncher.exe`.
- Формат PCK — как у `Standard_Procedures.pck.orig`: `GDPC`, `pack_version=4`, `4.8.0`, `flags=2`, 11411 записей; имена записей без `res://` (например `tools/autoload/globals.gdc`); длина имени в индексе включает NUL-паддинг до кратности 4.
- Все скачанные файлы проверяются по SHA-256; при ошибке старый `Standard_Procedures.pck` не трогается.
- Первый бэкап существующего `Standard_Procedures.pck` → `Standard_Procedures.pck.modbak` (создаётся один раз, не перезаписывается).
- Состояние мода: `spmod_state.json` в папке игры (`version`, `pck_sha256`).
- Игра запускается как `Standard_Procedures.exe` с рабочей папкой = папка лаунчера.
- Никаких секретов в репозитории; `gh` уже авторизован как `lampsnake`.

## Review Focus

- Нет `.pck.orig`, но текущий `.pck` равен базе → `.orig` создаётся, ставится дельта; нет обоих/база не совпала → полный fallback, старый `.pck` в `.modbak`.
- Битая дельта (SHA overlay, лишний/недостающий файл, `../` в zip, SHA результата) → автоматический переход на полный `.pck`, старый `.pck` цел.
- GitHub недоступен / 404 / таймаут → запуск уже установленной игры; если `.pck` нет — понятная ошибка и код возврата ≠ 0.
- Относительные и абсолютные `url` в манифесте, пустые `notes`, лишние поля, битый JSON → корректный разбор или отказ без порчи файлов.
- Повторный запуск при актуальной версии → ничего не скачивается; своя уже установленная игра/процесс `Standard_Procedures` при обновлении → просьба закрыть игру, замена только после успешной проверки.

---

### Task 1: Репозиторий `ModDev`, исходники мода, сборка overlay

**Files:**
- Create: `ModDev/.gitignore`, `ModDev/README.md` (заготовка), `ModDev/src/tools/autoload/globals.gd`, `ModDev/src/objects/items/weapons/weapon.gd`, `ModDev/src/objects/items/weapons/weapon_launcher.gd`, `ModDev/src/objects/items/weapons/attachment_underbarrel_gl.gd`
- Create: `ModDev/tools/build_mod.ps1`, `ModDev/tests/test_overlay.py`
- Local (gitignored): `ModDev/.tools/gdre/` (копия `gdre_tools.exe`, `gdre_tools.pck`, `GodotMonoDecompNativeAOT.dll`)

**Interfaces:**
- `tools/build_mod.ps1 [-OutDir <dir>] [-GdrePath <path>]`: компилирует все `src/**/*.gd` во временную папку через `gdre_tools --headless --compile=<gd> --bytecode=4.5.0-stable --output=<dir>`, копирует `.gdc` в `-OutDir` (по умолчанию `$PSScriptRoot\..\build\overlay`), печатает список файлов; ошибка → exit ≠ 0. `GDRE_TOOLS` env или `-GdrePath` или `.tools/gdre/gdre_tools.exe`.
- `tests/test_overlay.py <overlay_dir>`: для каждого `.gd` в `src/` есть соответствующий `.gdc` с первыми 8 байтами `GDSC e\0\0\0`, и путь `<rel>.gdc` существует среди записей `Standard_Procedures.pck.orig` (читать индекс из `D:\Standard Procedures\Standard_Procedures.pck.orig` или `--base`).

- [ ] **Step 1: Инициализировать git-репозиторий в `ModDev`**, скопировать 4 текущих `.gd` из `C:\Users\bebrus3\AppData\Local\Temp\opencode\sp_mod\proj\...` в `src/...` (globals.gd уже с F7+F8), скопировать `gdre` в `.tools/gdre/`, добавить `.gitignore` (`build/`, `release/`, `launcher/bin/`, `.tools/`, `*.exe`).
- [ ] **Step 1b: Добавить в `src/tools/autoload/globals.gd` общий индикатор читов** (по спеке): поля `var cheat_indicator: Label = null`; в `_process` каждый кадр вызывать `_update_cheat_indicator()`: лениво создать `CanvasLayer` (`layer = 128`) + `Label` с текстом `"● ЧИТЫ"`, `position = Vector2(12, 10)`, `mouse_filter = Control.MOUSE_FILTER_IGNORE`, `font_size = 16`, `outline_size = 4`, `font_outline_color = Color(0, 0, 0, 0.8)`; `visible = is_instance_valid(gamemode) and gamemode.is_inside_tree() and !hud_hidden`; `font_color = Color(0.25, 1.0, 0.4)` если `aim_mod_enabled or infinite_ammo_enabled`, иначе `Color(1.0, 0.25, 0.2)`. Ничего не делать, пока `main`/`gamemode` ещё нет (лейбл можно создать сразу в `Globals._ready` или лениво — на выбор исполнителя).
- [ ] **Step 2: Написать `tests/test_overlay.py`** (сначала падает: нет `.gdc`).
- [ ] **Step 3: Написать `tools/build_mod.ps1`**, запустить: `powershell -ExecutionPolicy Bypass -File tools\build_mod.ps1`; затем `python tests\test_overlay.py build\overlay` → PASS.
- [ ] **Step 4: Commit** `git add -A && git commit -m "add mod sources and overlay build"`.

### Task 2: Упаковщик PCK (`--pack`) и проверка загрузки игры

**Files:**
- Create: `ModDev/launcher/Pck.cs`, `ModDev/launcher/Program.cs`, `ModDev/launcher/build.ps1`, `ModDev/tests/test_pack.py`
- Modify: `ModDev/README.md` (коротко о сборке)

**Interfaces:**
- `public static class Pck { public static void Pack(string basePck, string overlayDir, string outPck); }` — читает base PCK (40-байтный заголовок `<4s5I2Q`, index по `index`, записи: `uint nameLen`, name bytes, `ulong offset`, `ulong length`, `byte[16] md5`, `uint flags`; данные по `base + offset`), подменяет данные записей, чьё имя совпадает с относительным путём файла из `overlayDir`, пишет новый PCK: base=128 (заголовок + нули), данные подряд в исходном порядке записей, затем индекс; для подменённых записей новый MD5, для остальных исходный; `overlayDir` с файлом, которого нет в базе → `InvalidDataException`.
- `SPModLauncher.exe --pack <base.pck> <overlay_dir> <out.pck>` → exit 0/≠0, ничего не печатает в GUI.

- [ ] **Step 1: Написать `tests/test_pack.py`**: запускает `--pack` на `orig` + `build/overlay` дважды; проверяет: exit 0; все имена/порядок/flags как в orig; каждая запись в границах и MD5 сходится; данные подменённых записей = overlay-файлам; два запуска дают одинаковый SHA-256; файл overlay с фиктивным именем → exit ≠ 0. Запуск: `python tests\test_pack.py`.
- [ ] **Step 2: Убедиться, что тест падает** (нет `launcher/bin/SPModLauncher.exe`).
- [ ] **Step 3: Реализовать `Pck.cs`, `Program.cs` (только `--pack` + exit codes), `build.ps1`** (csc со ссылками `System.dll`, `System.Core.dll`); `powershell -ExecutionPolicy Bypass -File launcher\build.ps1`.
- [ ] **Step 4: `python tests\test_pack.py` → PASS.**
- [ ] **Step 5: Проверить PCK в игре:** скопировать полученный `full.pck` в `D:\Standard Procedures\Standard_Procedures.pck` (старую сборку сохранить в `build\`), запустить `Standard_Procedures.exe --headless --quit-after 180 --log-file build\headless.log`; в логе нет `SCRIPT ERROR`, `Parse Error`, `Invalid call`; exit 0.
- [ ] **Step 6: Commit** `git add -A && git commit -m "add deterministic pck packer"`.

### Task 3: Ядро лаунчера — манифест, состояние, дельта/полный fallback, CLI `--update-only`

**Files:**
- Create: `ModDev/launcher/Manifest.cs`, `ModDev/launcher/Updater.cs`, `ModDev/tests/test_updater.py`
- Modify: `ModDev/launcher/Program.cs`, `ModDev/launcher/build.ps1` (добавить `System.Web.Extensions.dll`, `System.IO.Compression.dll`, `System.IO.Compression.FileSystem.dll`, `System.Net.Http.dll`)

**Interfaces:**
- `class Manifest { string Version, Notes, ManifestUrl; Item Base, Pck, Overlay, Full; string[] OverlayFiles; static Manifest Load(string url); }`, `class Item { string Url, Sha256; long Size; }`; URL относительно URL манифеста (поддержать абсолютные http/https); `url` обязателен у overlay/full; `overlay.files` — массив строк.
- `class UpdateResult { public bool Updated; public string Version; public string Mode; /* "delta"|"full"|"none" */ public string Message; }`
- `Updater.Run(string gameDir, string manifestUrl, Action<int,string> progress, Func<bool> gameRunning, bool allowLaunchExisting) : UpdateResult` — синхронный, кидает `UpdateException` при неустранимой ошибке; шаги: скачать манифест (HttpClient, TLS 1.2, timeout 15 c, `Cache-Control: no-cache`) → если локальный pck SHA == `pck.sha256`: записать state, `Updated=false`, Mode `"none"` → иначе если `gameRunning()`: `UpdateException("Закройте игру...")` → найти базу (`.pck.orig` с hash == base.sha256; иначе текущий `.pck` с hash == base.sha256 → скопировать в `.pck.orig`) → дельта: скачать `overlay.url` во временный zip, сверить SHA и размер, распаковать в temp, проверить что набор файлов == `overlay.files` (без путей с `..`/абсолютных), `Pck.Pack(base, temp, pckTmp)`, SHA(pckTmp) == `pck.sha256` → иначе полный: скачать `full.url` в pckTmp, сверить SHA → бэкап `.pck` в `.pck.modbak` если бэкапа нет → заменить `.pck` (сначала временный файл в той же папке, `File.Delete`+`File.Move`) → записать `spmod_state.json` → вернуть Mode.
- `SPModLauncher.exe --update-only --manifest <url> [--game-dir <dir>]`: без окна, печатает `UPDATE_OK mode=<mode> version=<version>` или `UP_TO_DATE version=<version>`; при ошибке `UPDATE_FAIL <message>` и exit 1; `--game-dir` по умолчанию = папка exe. Для `--update-only` без установленного pck онлайн-ошибка = fail, с установленным pck = `LaunchExisting` (exit 0, строка `LAUNCH_EXISTING`).

- [ ] **Step 1: Написать `tests/test_updater.py`**: поднимает локальный HTTP-сервер (`http.server` в потоке) над папкой `build/release`; готовит release-артефакты (full pck из Task 2, overlay.zip с 4 `.gdc`, manifest.json с реальными SHA); сценарии (каждый в своей temp-папке, `orig` через `os.link` чтобы не копировать 321 МБ):
  1. есть `.pck.orig`, `full.url` битый → `UPDATE_OK mode=delta`, `.pck` SHA == manifest `pck.sha256`, state записан;
  2. нет `.orig`, `.pck` == база → `.orig` создан, `mode=delta`;
  3. нет базы (`.pck` другой, `.orig` нет), `overlay.url` битый → `mode=full`, результат совпадает; старый `.pck` лежит в `.modbak`;
  4. повторный запуск → `UP_TO_DATE`, сервер можно остановить (ничего не скачивается);
  5. битый overlay (неверный SHA или лишний файл) → `mode=full`;
  6. сервер остановлен, `.pck` установлен → `LAUNCH_EXISTING` exit 0; `.pck` удалён → `UPDATE_FAIL` exit 1;
  7. манифест с абсолютными URL и пустыми `notes` → работает; битый JSON → `UPDATE_FAIL`.
- [ ] **Step 2: Убедиться, что тесты падают** (нет `--update-only`).
- [ ] **Step 3: Реализовать `Manifest.cs` (`JavaScriptSerializer`), `Updater.cs`, `--update-only` в `Program.cs`; пересобрать лаунчер.**
- [ ] **Step 4: `python tests\test_updater.py` → PASS.**
- [ ] **Step 5: Commit** `git add -A && git commit -m "add mod updater core with delta and full fallback"`.

### Task 4: WinForms-лаунчер и запуск игры

**Files:**
- Create: `ModDev/launcher/LauncherForm.cs`
- Modify: `ModDev/launcher/Program.cs`, `ModDev/launcher/build.ps1` (`System.Windows.Forms.dll`, `System.Drawing.dll`)

**Interfaces:**
- `Program.Main(string[] args)`: без аргументов → `Application.EnableVisualStyles(); Application.Run(new LauncherForm());`; `--manifest <url>` переопределяет URL; `--no-launch` не запускает игру; `--update-only`/`--pack` работают как раньше без создания окна.
- `LauncherForm` (WinForms, ~480×200): метка статуса, `ProgressBar`, метка версии/заметок, кнопки «Повторить»/«Закрыть» (видны при ошибке) и «Запустить игру» (если старый pck есть). В `Shown` запускает `Updater.Run` в `Task.Run`; прогресс через `BeginInvoke`; при успехе или `LAUNCH_EXISTING` (офлайн с установленным pck) запускает `Standard_Procedures.exe` (`Process.Start(new ProcessStartInfo(exePath){ WorkingDirectory = gameDir })`) если не `--no-launch`, затем `Close()`; при ошибке показывает сообщение и кнопки.
- Проверка запущенной игры: `Process.GetProcessesByName("Standard_Procedures").Length > 0` (исключить свой процесс не нужно).

- [ ] **Step 1: Реализовать `LauncherForm.cs` и ветку без аргументов в `Program.cs`; пересобрать.**
- [ ] **Step 2: Ручной смоук:** скопировать `launcher\bin\SPModLauncher.exe` в тестовую папку с игрой; запустить с `--manifest http://127.0.0.1:<port>/manifest.json --no-launch`; окно закрывается само, exit 0, `spmod_state.json` и `.pck` обновлены (тот же тест, что сценарий 1, но через GUI). При остановленном сервере запускается установленная игра без обновления.
- [ ] **Step 3: Commit** `git add -A && git commit -m "add launcher window"`.

### Task 5: Релизный скрипт, манифест, README

**Files:**
- Create: `ModDev/tools/release.ps1`, `ModDev/tests/test_release_assets.py`
- Modify: `ModDev/README.md`

**Interfaces:**
- `tools/release.ps1 -Version 1.0.0 -Notes "<текст>" [-SkipGit] [-SkipPublish]`: `build_mod.ps1` → `launcher\build.ps1` → `SPModLauncher.exe --pack orig overlay release\Standard_Procedures.pck` → `overlay.zip` из `overlay\*` (пути относительно, `Compress-Archive`) → `manifest.json` (схема из спеки, SHA-256, размеры, `notes`) → `release\SPModLauncher.exe`; при `-SkipPublish` останавливается; иначе `git add -A`, commit, tag `v<Version>`, `git push -u origin master` (или main), `gh release create v<Version> release\manifest.json release\overlay.zip release\Standard_Procedures.pck release\SPModLauncher.exe --repo lampsnake/standard-procedures-mod --title "v<Version>" --notes "<Notes>" --latest`.
- `tests/test_release_assets.py`: проверяет `release/manifest.json` (поля, версии, `pck.sha256 == full.sha256 == SHA(release pck)`, `overlay.sha256 == SHA(overlay.zip)`, список `overlay.files` == файлам в zip), и что `SPModLauncher.exe --update-only` с манифестом из `release/` обновляет тестовую папку.

- [ ] **Step 1: Написать `tests/test_release_assets.py`.**
- [ ] **Step 2: Написать `tools/release.ps1` (с `-SkipGit -SkipPublish`), запустить `release.ps1 -Version 1.0.0 -Notes "Бесконечные патроны и заряды (F7), точное прицеливание (F8)." -SkipGit -SkipPublish`; `python tests\test_release_assets.py` → PASS.**
- [ ] **Step 3: Написать `README.md`: для пользователя (скачать `SPModLauncher.exe`, положить в папку игры, запускать вместо игры; F7/F8) и для автора (как выпустить новую версию).**
- [ ] **Step 4: Commit** `git add -A && git commit -m "add release tooling and docs"`.

### Task 6: Публикация v1.0.0 и сквозная проверка с GitHub

**Files:**
- GitHub: создать публичный репозиторий `lampsnake/standard-procedures-mod`, запушить `ModDev`.

- [ ] **Step 1: `gh repo create lampsnake/standard-procedures-mod --public --source . --remote origin --push`** (из `ModDev`, ветка `master`/`main`; при необходимости `git branch -M main`). Проверить `gh repo view lampsnake/standard-procedures-mod`.
- [ ] **Step 2: Запустить `tools\release.ps1 -Version 1.0.0 -Notes "..."`** → релиз `v1.0.0` с 4 ассетами. Проверить `gh release view v1.0.0 --repo lampsnake/standard-procedures-mod --json assets` и что `https://github.com/lampsnake/standard-procedures-mod/releases/latest/download/manifest.json` отдаёт манифест (Invoke-WebRequest, 200).
- [ ] **Step 3: Сквозная проверка:** новая temp-папка: хардлинки `Standard_Procedures.pck.orig`, `.exe`, dll из `D:\Standard Procedures`; скачать `SPModLauncher.exe` по релизной ссылке в неё; запустить `SPModLauncher.exe --update-only --manifest https://.../manifest.json` → `UPDATE_OK mode=delta`; SHA `.pck` == манифест; повторный запуск → `UP_TO_DATE`; `--headless --quit-after 180` с установленным `.pck` в temp-папке (или подменой в D:\) без ошибок скриптов.
- [ ] **Step 4: Установить релизный `.pck` в `D:\Standard Procedures\Standard_Procedures.pck`** (авторская копия; игру не убивать, если запущена — предупредить о перезапуске). Проверить, что F7-переключатель жив: в логе после перезапуска `InfiniteAmmo: ON` (если пользователь ещё не перезапускал — отметить как ручную проверку).
- [ ] **Step 4b: Проверить индикатор читов в игре (ручной смоук):** после перезапуска в игровом мире слева-сверху горит красный огонёк «● ЧИТЫ»; после F7 или F8 — зелёный; после выключения обоих — снова красный; в главном меню/лобби и при скрытом HUD (F2) индикатора нет. В логе нет `SCRIPT ERROR`.
- [ ] **Step 5: Commit** финальные изменения (если были).

## Self-review

- Покрытие спеки: манифест/схема (Task 3, 5), дельта/fallback (Task 3), `.modbak` (Task 2/3), `.orig` из чистого `.pck` (Task 3), офлайн-запуск (Task 3/4), WinForms (Task 4), release.ps1 и GitHub (Task 5/6), README (Task 5), проверка PCK в игре (Task 2/3/6), бесконечные патроны (проверка переключателя в Task 6; логика проверяется тестом моков из Task 1? — добавить в Task 6 шаг: `tests\test_infinite_ammo.gd` через gdre_tools с моками Item/Human: вложенный attachment заполняется, полный не меняется, max=0 не ломается).
- Риски: C# 5 ограничения; `JavaScriptSerializer` требует `System.Web.Extensions.dll` (есть в .NET Framework); `File.Move` поверх существующего файла на .NET Framework не заменяет — использовать `File.Delete` + `File.Move` после успешной проверки временного файла; при запущенной игре замена возможна, но мы просим закрыть.

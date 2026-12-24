# Standard Procedures Mod

Мод для игры Standard Procedures: точное прицеливание (F8), бесконечные патроны и
заряды (F7), бесконечное HP (F5), деньги (F6), бег ×2 (F9),
скорострельность ×3 (F10) — и индикатор включённых читов в HUD.

## Установка (для игрока)

1. Скачайте `SPModLauncher.exe` из [последнего релиза](https://github.com/lampsnake/standard-procedures-mod/releases/latest/download/SPModLauncher.exe).
2. Положите его в папку игры, рядом с `Standard_Procedures.exe`.
3. Запускайте игру через `SPModLauncher.exe` (можно сделать ярлык на рабочем столе).

Лаунчер сам проверяет обновления мода, при необходимости скачивает их (обычно небольшую
дельту — несколько десятков килобайт; при проблемах с дельтой — полный `Standard_Procedures.pck`
около 321 МБ) и запускает игру. Если GitHub недоступен, а игра уже установлена, лаунчер
просто запустит её.

Перед обновлением закройте игру: лаунчер попросит об этом, если процесс
`Standard_Procedures` запущен. Перед установкой новой версии лаунчер сам удаляет старые
моды и их следы: папку `mods/` (например, MorePlayers), `override.cfg`, старый
`Standard_Procedures.pck`, `.modbak`, `spmod_state.json` и временный `.pck.new`.
Оригинал игры `Standard_Procedures.pck.orig` не трогается — из него собирается новая
версия.

Удалить старые моды вручную (без установки) можно так:

```powershell
SPModLauncher.exe --clean
```

(выведет `CLEAN_OK`; `Standard_Procedures.pck` удаляется, если рядом есть `.pck.orig`).

## Управление

| Клавиша | Чит |
|---------|-----|
| F5 | бесконечное HP |
| F6 | деньги (999 999 ₽) |
| F7 | бесконечные патроны и заряды |
| F8 | точное прицеливание |
| F9 | скорость бега ×2 |
| F10 | скорострельность ×3 |

Включённые читы видны в HUD слева сверху: строка «● ЧИТЫ» (зелёная, если включён хотя бы
один чит) и строки «● F5 - бесконечное HP», «● F6 - деньги», «● F7 - патроны», «● F8 - прицел», «● F9 - бег x2»,
«● F10 - темп x3». Индикатор показывается только в игре (не в меню и лобби) и скрывается
вместе с HUD.

Деньги работают по-настоящему только если мод установлен и у хоста: гость с модом
запрашивает деньги у хоста. Если у хоста мода нет, у гостя меняется только цифра на экране.
Остальные читы действуют только на вашем клиенте и ваше оружие.

## Выпуск новой версии (для автора)

Изменения мода — правки `.gd` в `src/`. Новая версия выпускается одной командой из папки
`ModDev`:

```powershell
powershell -ExecutionPolicy Bypass -File tools\release.ps1 -Version 1.1.0 -Notes "Что нового..."
```

Скрипт компилирует `src/**/*.gd` в overlay, собирает `SPModLauncher.exe`, пересобирает
полный `Standard_Procedures.pck` из `Standard_Procedures.pck.orig`, упаковывает
`overlay.zip`, считает SHA-256 и пишет `release\manifest.json`, затем коммитит исходники,
ставит тег `v1.1.0`, пушит ветку с тегом и создаёт GitHub Release с файлами `manifest.json`,
`overlay.zip`, `Standard_Procedures.pck` и `SPModLauncher.exe`.

- `-SkipGit` — локальная сборка без коммита, тега, пуша и без публикации релиза.
- `-SkipPublish` — локальная сборка без GitHub Release (тег и пуш при этом выполняются, если не указан `-SkipGit`).
- `-BasePck <путь>` — другой оригинальный PCK игры (по умолчанию
  `D:\Standard Procedures\Standard_Procedures.pck.orig`).

Что должно быть готово на машине автора:

- `gdre_tools.exe` в `.tools\gdre\gdre_tools.exe` (или переменная окружения `GDRE_TOOLS`) —
  компилятор GDScript;
- встроенный `csc.exe` из .NET Framework 4.x (есть в Windows);
- `gh`, авторизованный как владелец репозитория `lampsnake/standard-procedures-mod`;
- `origin` в git настроен на этот репозиторий и есть право push.

Версия в `-Version` должна быть новой: тег `v<версия>` не должен существовать.

Проверка перед публикацией:

```powershell
python tests\test_pack.py
python tests\test_updater.py
python tests\test_release_assets.py
```

## Структура

- `src/` — изменённые `.gd`-скрипты мода
- `launcher/` — исходники `SPModLauncher.exe` (WinForms-лаунчер, упаковщик PCK и
  автообновление)
- `tools/build_mod.ps1` — компиляция `src/**/*.gd` в `.gdc` (через `gdre_tools`) и сборка
  overlay в `build/overlay`
- `tools/release.ps1` — выпуск релиза: сборка, PCK, `overlay.zip`, манифест, git-тег,
  GitHub Release
- `tests/test_overlay.py` — проверка overlay против `Standard_Procedures.pck.orig`
- `tests/test_pack.py` — проверка упаковщика PCK
- `tests/test_updater.py` — сценарии обновления (дельта, полный PCK, офлайн)
- `tests/test_release_assets.py` — проверка файлов и манифеста релиза
- `docs/` — дизайн и планы

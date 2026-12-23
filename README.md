# Standard Procedures Mod

Мод для игры Standard Procedures: точное прицеливание (F8), бесконечный запас патронов/зарядов (F7) и индикатор читов в HUD.

Установка и обновление — через `SPModLauncher.exe` из [последнего релиза](https://github.com/lampsnake/standard-procedures-mod/releases/latest).

## Структура

- `src/` — изменённые `.gd`-скрипты мода
- `tools/build_mod.ps1` — компиляция `src/**/*.gd` в `.gdc` (через `gdre_tools`) и сборка overlay в `build/overlay`
- `tests/test_overlay.py` — проверка overlay против `Standard_Procedures.pck.orig`
- `docs/` — дизайн и планы

## Сборка overlay

```powershell
powershell -ExecutionPolicy Bypass -File tools\build_mod.ps1
python tests\test_overlay.py build\overlay
```

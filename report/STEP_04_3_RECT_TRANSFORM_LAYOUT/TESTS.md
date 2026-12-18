# Проверки 0.4.3

## Локально

Команды выполнены из корня с Lua 5.1.5 и Python 3.

| Команда | Результат и покрытие |
| --- | --- |
| `luac -p addon/WoWUIStudio/*.lua tests/*.lua` | PASS, синтаксис |
| `lua tests/runtime.lua` | PASS, запуск, события окна, HunterButton, бой и будущая схема |
| `lua tests/core.lua` | PASS, smoke, валидация, переходы, изоляция сбоев, повторное использование |
| `lua tests/components.lua` | PASS, схемы 1/2/3, повреждённые данные, сбой Scale при миграции, повторная загрузка, workspace, ID, KeyBinding, demo, нативная иерархия mock |
| `lua tests/editor.lua` | PASS, форма из 12 полей, Stretch XY без скачка, независимые масштабы, drag, resize, отмена viewport, один commit, DnD, Peek, рабочая область, бой |
| `lua tests/layout.lua` | PASS, фиксированные точки, stretch X/Y/XY, clamp и восстановление, три уровня, пресеты, недопустимые поля и вычисления, 243 сравнения миграции (9 × 9 × 3) |
| `python3 scripts/build.py` | PASS, ZIP 0.4.3 |
| `python3 tests/archive.py` | PASS, CRC, порядок и версия TOC, состав и побайтовое совпадение |

Mock вычисляет координаты поверхности из SetPoint, SetAllPoints и нативных масштабов. При U=0.8, родителе (2,0.5) и ребёнке (0.5,3) проверены эффективные коэффициенты (0.8,1.2), совпадение границ Secure, Texture, Text, ProgressBar и Cooldown. Соседний носитель не переставляется при изменении ветви. Переход ширины viewport 1000 → 1200 → 1400 в бою и после него сохраняет клавишу и объект кнопки, project и Revision. Повторный пересчёт без изменения размеров не переставляет носители.

После прогрева и ещё 10 циклов demo осталось 19 ресурсов в обоих замерах (8 Frame, 4 Texture, 3 FontString, по одному Button, Secure, Cooldown и StatusBar). В редакторе до и после 10 циклов зафиксировано 414 ресурсов редактора, 20 Runtime и 427 обработчиков редактора. Циклы включают изменения scale, движение, resize, смену родителя, загрузку сцен, Edit/Play, панели и вставку. OnUpdate и подписки редактора снимаются при выходе.

## Lasthavens

Оператор подтвердил 12/12 PASS без замечаний.

- установка и миграция — PASS
- независимые Scale X/Y — PASS
- Fixed Anchors — PASS
- Stretch Anchors — PASS
- наследование масштаба — PASS
- Pivot — PASS
- Anchor Presets — PASS
- Canvas — перемещение и Resize — PASS
- компоненты и кликабельные границы — PASS
- регрессия редактора — PASS
- Combat Lockdown — PASS
- сохранение и стабильность — PASS

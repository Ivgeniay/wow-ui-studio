# Game Data и привязки 0.6.0

## Контракт чтения

`WoWUIStudio.GameData` зависит от копирования простых данных в Model и адаптера SpellBook. Ему неизвестны классы, компоненты, сцены и формы. Все примеры API относятся к разработке аддона. Для настройки достаточно [Inspector](../README.md#игровая-приёмка-step-05).

- `List()` возвращает отсортированные снимки определений. `GetDefinition(key)` возвращает снимок или nil. Метаданные содержат key, label, category, categoryLabel, description, type, params, events и при необходимости period в секундах. События смены unit добавляются при подписке. Добавление источника выполняется в GameData через define с функцией чтения. Проект не может зарегистрировать функцию.
- `Normalize(key, params)` проверяет точный набор полей и возвращает ключ из имени и отсортированных пар или nil и причину. Передавайте пустую таблицу для источника без параметров. unit принимает player, target, pet. filter принимает buff или debuff. spellId — целое 1…2147483647. Все объявленные параметры обязательны.
- `Read(key, params)` немедленно возвращает значение и Active либо nil и Unavailable или Error. Ноль и false допустимы. Отсутствие unit, пустое имя, неизвестное заклинание или недоступный ресурс дают Unavailable. Ошибка вызова API или неверный тип результата дают Error. Следующее событие позволяет восстановиться.
- `Subscribe(key, params, callback[, finish])` синхронно вызывает callback(value, state) со снимком и возвращает token или nil и ошибку. Все подписчики одной пары ключа и параметров используют один кеш. После начального снимка вызовы идут только при смене состояния или значения. После всей пачки каждая уникальная функция finish вызывается один раз. Первичное применение группы выполняет сам потребитель после регистрации полей.
- `Unsubscribe(token)` удаляет слушателя. Последний освобождает наблюдение и ненужные регистрации. Пустой Frame диспетчера остаётся для повторного использования без обработчиков. Подписки приложения создаются вне боя.
- `Stats()` и `/wuis bindings` показывают subscriptions, observations, ticker и сессионные счётчики попыток чтения updates, вызовов слушателей notifications и ошибок диспетчера errors. `/wuis bindings ui-12` добавляет поля объекта, состояние, значение или ошибку setter’а. Нужен ID объекта из Inspector.

## Источники и события

| Ключ | Тип и параметры | Правило |
| --- | --- | --- |
| Unit.Exists, Unit.Name | boolean, string • unit | UnitExists даёт false при отсутствии. Имя из UnitName обновляется по UNIT_NAME_UPDATE |
| Unit.Health.Current, Maximum, Percent | number • unit | UnitHealth и UnitHealthMax, события UNIT_HEALTH и UNIT_MAXHEALTH |
| Unit.Power.Current, Maximum, Percent | number • unit | UnitPower и UnitPowerMax с UnitPowerType. UNIT_DISPLAYPOWER и UNIT_ / UNIT_MAX для MANA, RAGE, FOCUS, ENERGY, HAPPINESS, RUNIC_POWER |
| Unit.Mana.Current, Maximum, Percent | number • unit | Явный тип 0, даже если основной ресурс иной. UNIT_MANA, UNIT_MAXMANA, UNIT_DISPLAYPOWER |
| Player.InCombat | boolean • без параметров | UnitAffectingCombat(player) после PLAYER_REGEN_DISABLED и PLAYER_REGEN_ENABLED |
| Target.IsHostile | boolean • без параметров | UnitIsEnemy(player,target) при наличии цели. UNIT_FACTION и смена цели. Это отношение, без проверки дальности или возможности атаки |
| Aura.Present, Aura.Stacks | boolean, number • unit, filter, spellId | UNIT_AURA и SPELLS_CHANGED. UnitBuff или UnitDebuff по индексам 1…40 до первой пустой записи. Первое точное совпадение ID в позиции 11, число в позиции 4 |
| Spell.Cooldown.Remaining, Duration, Ready | number, number, boolean • spellId | SPELL_UPDATE_COOLDOWN и SPELLS_CHANGED. Точный ранг в книге игрока. При отсутствии слота или enabled, отличном от 1, данные недоступны |

Для каждой группы ресурсов Maximum и Percent имеют тот же префикс, что Current. При неположительном максимуме или некорректной паре недоступна вся группа. Процент равен current / maximum × 100 в границах 0…100. При отсутствии ауры Present=false и Stacks=0. У эффекта без стаков Present=true и Stacks=0. Если нет точного совпадения и клиент скрыл ID хотя бы одной ауры, результат недоступен. Совпадения по имени нет.

Слот книги определяется по ссылке ранга. GetSpellCooldown(slot, bookType) даёт start, duration, enabled. Remaining равен max(0, start + duration − GetTime()). При нуле Ready=true и Duration=0. Во время отката Duration равен полной длительности. GCD может попасть в результат. Готовность не гарантирует применимость. События ресурсов сверены с [UnitFrame 3.3.5](https://github.com/tekkub/wow-ui-source/blob/3.3.5/FrameXML/UnitFrame.lua), вызовы книги с [SpellBookFrame](https://github.com/tekkub/wow-ui-source/blob/3.3.5/FrameXML/SpellBookFrame.lua). Доступность на Lasthavens требует игровой проверки.

Все источники обновляются при PLAYER_ENTERING_WORLD. Для target добавляется PLAYER_TARGET_CHANGED, для pet — UNIT_PET. Обычные события помечают наблюдения для следующего кадра. Диспетчер читает пару current/max, список аур или состояние отката один раз на группу в пачке, затем оповещает слушателей. Общий OnUpdate с интервалом 0.125 с (до 8 Гц без учёта событий) нужен только во время активных откатов. Между событиями и тиками ранний выход. Отдельного опроса книги и аур нет.

## Конфигурация и применение

В схемах 4 и 5 у компонента рядом с properties может быть таблица bindings. Пример одной записи для ProgressBar приведён ниже.

```lua
bindings = {
    value = {source="Unit.Health.Current", params={unit="player"}, converter={type="Identity"}}
}
```

`Project.SetBinding(componentId, field, record)` проверяет копию, совместимость и известность spellId через GetSpellInfo. nil снимает связь. Project.Validate проверяет структуру связей независимо от доступности заклинаний. При загрузке устаревшие параметры и преобразования остаются доступными для ремонта. Редактор открывает выбор заново или позволяет снять связь. Вызов Runtime.SetProgress отклоняется при привязанном диапазоне или значении.

Реестр помечает поля через fields[key].bind, тип задан полем. Только зарегистрированный apply управляет представлением. ProgressBar принимает числа min, max, value и цвет fillColor. Text принимает строку text и color. Texture принимает color. Bindings собирает всю группу до одного вызова apply. При min ≥ max статическая тройка восстанавливается целиком, статус Error. Иначе value ограничивается текущими границами. Изменение диапазона вызывает SetMinMaxValues перед SetValue в одном кадре. Остальные вызовы ограничены SetStatusBarColor, SetText, SetTextColor и SetVertexColor.

| Формат | Правило |
| --- | --- |
| Identity | Совпадающие типы |
| NumberText | precision 0…3 целых знаков после точки, prefix и suffix. При 0 округление до целого |
| BooleanText | Строки yes и no |
| BooleanColor | Цвета yes и no |
| NumberColor | При значении ≥ threshold выбирается yes, ниже — no |

RGBA содержит ровно четыре числа 0…1. Строки параметров до 96 байт каждая, итог до 256 байт, модуль порога до 10¹². Формат числа строится из проверенной точности. Код и шаблоны пользователя не исполняются.

При Unavailable или Error берётся статическое свойство. У неактивного экземпляра статус Inactive. Runtime подключает подписки после OnEnable и снимает перед OnDisable. Текущие значения живут только в памяти, без записи в базу или изменения Revision. Edit и Play используют те же данные. В бою структура и ввод закрыты для изменений. При ошибке setter’а дальнейшие попытки для этого компонента останавливаются, ошибка видна по ID. После PLAYER_REGEN_ENABLED применяется последнее состояние. Блокировки, которые клиент не сообщает Lua, нужно фиксировать при игровой приёмке.

## Совместная работа с графами

GameData.Snapshot использует последнее состояние наблюдения или Read для отсутствующего ключа. Watch разделяет наблюдения с прямыми привязками. Bindings.Status может вернуть Graph для эффективного значения. [Права записи и восстановление](nodegraph-runtime.md#владение-и-безопасность).

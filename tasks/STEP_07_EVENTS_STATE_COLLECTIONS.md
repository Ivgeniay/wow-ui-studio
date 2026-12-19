# STEP 07 — Events, State & Collections

**Проект:** WoW UI Studio  
**Версия:** 0.7.0  
**Целевая среда:** Lasthavens Web, WotLK 3.3.5a, build 12340, Interface 30300, Lua 5.1  
**Цель:** расширить визуальный язык до обработки потока игровых событий, накопления и обработки пользовательских данных.

## 1. Закрытие STEP 06

Оператор самостоятельно собрал граф с Start и String, граф с Watch.Unit.Name, проверил много других нод, сообщил, что они работают и прежние функции сохранились. По итогу: «Можно считать, что все условно работает и мы ничего не поламали. Давай двигаться к следующему пункту плана разработки».

Это разрешение принять STEP 06 по функциональной проверке и двигаться дальше. Не подменять его результатом 48/48 PASS: подробный лист ACCEPTANCE.md оператор не заполнял. Зафиксировать фактическое резюме и оставить отдельно непроверенные индивидуальные пункты NOT TESTED. Локальные тесты STEP 06 — PASS по отчёту. TextureProbe: запись найдена, фактическое отображение L и ромба ранее не подтверждено; независимый эксперимент остаётся NOT TESTED до подтверждения.

Прочитать AGENTS.md, актуальные docs, отчёты, существующие реализации NodeGraph Runtime/Editor, GameData, Storage и Component API. Зафиксировать принятие STEP 06 отдельным коммитом. Проверить Git. Последний известный HEAD feature/step-06-nodegraph-foundation — 370540a, main — b79574d. Слить принятую ветку в main fast-forward при возможности, без уничтожения истории и чужих изменений. Создать от принятого main новую feature/step-07-events-state-collections.

## 2. Видение и границы

Конечный интеграционный сценарий — таблица статистики группы, созданная пользователем в редакторе без специального Lua.

- Вкладки: урон, эффективное исцеление, воскрешения (точная семантика подтверждается возможностями 3.3.5a).
- Строка игрока появляется при первом учитываемом событии соответствующей метрики; сортировка по сумме по убыванию, лидер сверху.
- При выходе игрока из группы его результат остаётся. Ушедший не получает новые начисления как участник текущей группы; при возвращении статистика продолжается по GUID.
- При изменении количества участников пользователь получает запрос очистки. Отказ сохраняет данные; подтверждение сбрасывает. Актуальный roster меняется независимо от ответа.
- Публикация отчёта — только по физическому нажатию обычной кнопки.

STEP 07 — логическое ядро этого сценария. После него пользователь должен уметь накапливать данные любых поддержанных событий, создавать собственные типы, хранить и преобразовывать коллекции, читать результат в существующие Text/ProgressBar, очищать данные явной командой графа.

Не реализовывать в этом шаге CollectionView, динамическое инстанцирование UI-шаблонов, автоматический Layout (STEP 08), модальные диалоги и публикацию в чат (STEP 09), готовую таблицу DamageMeter (STEP 10). Не делать движок специализированным для урона. Не добавлять произвольный Lua, плагины, пользовательские функции/рекурсивные subgraphs и полноценную долговременную базу runtime-данных. Не начинать следующий STEP. Все принятые функции сохраняются.

## 3. Архитектура

Расширять существующие Graph Model, Type Registry, Node Registry, Event Registry, Graph Runtime и Graph Editor. Точное именование адаптировать к репозиторию. Прежние Graph/Behavior, data/exec edges, ID и validation contracts остаются.

Новые независимые слои:
- структурная типизация: встроенные типы событийных данных, пользовательские records и параметризованные коллекции;
- Variable declarations и runtime State Store;
- Collection/Record operations через Node Registry;
- normalized Game Event adapters, Group Roster source;
- интеграция с общим scheduler, diagnostics, model/storage/editor.

Разделять декларацию, конкретное runtime-значение и UI. Один Graph resource переиспользуется многими Behavior; граф не хранит фактические runtime-коллекции. Не создавать альтернативный executor или hardcoded damage event handler, который выполняет агрегацию вместо пользовательской программы.

## 4. Типы данных

### 4.1. Records

Пользователь создаёт именованную структуру с постоянным typeId и полями с постоянными fieldId, локализуемыми/редактируемыми именами, типами и валидными defaults. Переименование не ломает bindings, портовые ссылки и графы. Дубликаты имён в структуре отклоняются. API умеет проверить, создать default-value, скопировать и прочитать конкретное поле, сформировать новое значение с изменённым полем.

Для первого варианта поддержать fields базовых типов STEP 06 и вложенные Record без рекурсивных типов. Если поддерживаем вложенные List/Map в records — только при строгой проверке глубины, размера и отсутствия циклических ссылок. Это не обязательное расширение 07. GUID хранится как строка; не конвертировать его в число. Не идентифицировать персонажа именем.

Пример структуры пользователя, не встроенной модели движка:

    PlayerStatistics {
        Guid: String
        Name: String
        Damage: Number = 0
        Healing: Number = 0
        Resurrections: Number = 0
    }

Типы событий (например DamageEvent, HealEvent, ResurrectEvent, GroupMember) могут быть встроенными immutable records. Их поля доступны через стандартный Record.GetField. Не вводить специальный тип PlayerStatistics в ядро.

### 4.2. Коллекции

Обязательные параметризованные типы:

- List<T> — упорядоченная последовательность, включая пустую.
- Map<K,V> (Dictionary) — уникальный ключ и типизированное значение. В MVP достаточно K = String/Number, числа конечные; V = базовый тип или Record. Map со строковыми GUID обязательна.

Параметры типов — стабильный дескриптор, а не произвольное имя Lua table. Компилятор проверяет точный тип ключа, элемента, поля, typed ports, Select и variable assignment. list indices 1-based (Lua 5.1), объяснить в UI. Отсутствие ключа/элемента отличается от null, 0, false и пустой строки; typed presence/default/error contract. Невалидная операция не меняет коллекцию лишь частично.

В MVP допускается ограничить произвольную вложенность generic типов. Документировать точный набор и sealed compatibility. Объём/глубина/длина строк ограничены; ошибки валидации не приводят к падению проекта.

### 4.3. Семантика значений

Records и значения коллекций должны иметь предсказуемую семантику чтения/изменения. Нельзя позволять скрытую мутацию данных через произвольные Lua table references.

- pure node читает значение/снимок, не меняет Store;
- изменения Store происходят явными execution effect nodes и проходят валидацию;
- безопасно скопировать record при изменении его поля; не копировать всю большую Map на каждом hit;
- использовать контролируемые runtime handles или copy-on-write/owned-store семантику, описать фактическое поведение, запретить необъявленное aliasing;
- старый event payload и snapshot сортировки/итерации не меняются при последующей записи;
- не держать неограниченное количество исторических snapshots/collections; при очистке активное состояние освобождается, диагностика ограничена.
- memoization чистых нод в STEP 06: после effect записи инвалидировать зависимые значения; чтение не должно возвращать старый record/Count/leader.

## 5. Переменные и State Store

Нужны два scope:

1. **Behavior Instance**: декларация находится в Graph, фактическое значение относится к конкретному Behavior/объекту. Один переиспользуемый граф на двух объектах имеет независимые переменные.
2. **Scene**: декларация находится у сцены, одна общая переменная доступна Behavior этой сцены по явной ссылке на varId. Нужна для разделения Collector, Views, Controls в будущей таблице. Один самостоятельный экземпляр сцены не затрагивает другую.

Переменная имеет стабильный varId, scope, name, TypeRef, default value и метаданные. Имя не является ключом привязок. В Graph Editor есть раздел Variables, в редакторе сцены — возможность создать/выбрать Scene Variables. В контекстном меню или inspector выбрать Get/Set и нужную переменную без ручного ID и без Lua. Отображать область видимости.

Обязательные операции:
- Get Variable — чистая нода;
- Set Variable — effect, сначала проверяется тип;
- Reset Variable — effect, восстанавливает default;
- On Variable Changed — событие для реально изменённого значения/версии коллекции (scope/varId, previous/new где безопасно, версия, presence). Для mutable-size коллекций передавать ограниченную метаинформацию/immutable snapshot; не копировать всю коллекцию при каждой записи. Визуальный граф сам читает новое значение.

### 5.1. Время жизни и хранение

В 07 — runtime-сессия, не SavedVariables для статистики. Сохраняются декларации, типы, defaults, графы, ссылки и layout. Обычные игровые события, записи переменных, коллекции, raw payload, queues, version counters и trace не записываются в storage и не меняют project revision.

- Scene state создаётся при загрузке сцены и живёт до явной выгрузки/удаления или нового browser/game runtime. При выходе участника из группы состояние не сбрасывается.
- Enter Edit приостанавливает исполнение Behavior (как в 06), но не уничтожает совместимые scene variables. При возвращении Play состояние не сбрасывается автоматически.
- Instance state изолирован по Behavior ID/graph assignment. Инициализировать один раз на жизнь активного назначения в загруженной сцене. Edit/Play может создавать новый execution context, но не теряет совместимые declared values. При удалении/смене graph assignment/выгрузке очистить; отключение Behavior приостанавливает его исполнение, не мутирует state. Документировать.
- При изменении декларации, удалении переменной или смене типа в Edit: не выполнять опасную неявную миграцию значения. Переименование сохраняет ID; несовместимые изменения требуют подтверждения сброса и исправления связанных нод либо отклоняются, если references активны. Структурные изменения разрешены лишь в Edit вне боя.
- При /reload и полном перезапуске страницы definitions и программы восстанавливаются, статистика начинается заново. Persist state — отдельный будущий feature, если нужен пользователю. Явная очистка runtime state — отдельное действие, а не изменение проекта.
- Graph stop освобождает подписки/очереди как в 06, scope-owned state освобождается по окончании своего времени жизни. Не держать ссылку на нативные Frames в State Store.

### 5.2. Изменения и события

On Variable Changed dispatch через общую bounded очередь после завершения валидной записи, не рекурсивный вызов scheduler в Set. No-op не создаёт уведомление. Collection mutation меняет revision ровно один раз на атомарную mutation. State-change notifications можно коалесцировать как latest-value updates, но не боевые события. Взаимные изменения переменных могут вызвать event feedback loop: лимит каскадов/операций за dispatch и по graph, диагностируемое подавление патологической петли, остальные графы продолжают работу. Не добавлять неявные реакции на каждое чтение.

## 6. Каталог нод для данных

Конкретные keys и port names документировать с учётом текущего registry.

| Категория | Обязательная семантика |
|---|---|
| Variable | Get, Set, Reset, On Changed |
| Record | Create/default, Get Field, With Field (новое значение) |
| Map | Has Key, Get (found/value или явный fallback), Count, Upsert, Remove, Clear, Values |
| List | Count, Is Empty, Get(index), Append, Remove, Clear |
| Collection | Sort (primitive), Sort By Record Field, Filter By Record Field (простое типизированное условие), Values/Keys при необходимости |
| Control Flow | For Each по List<T>, с body, item, index, done |
| String | Concat, Number to Text (переиспользовать 06), при необходимости простое форматирование |
| Debug | Краткий просмотр переменных, record contents, коллекций, counts, leader, ограниченный trace |

Map/List effect mutation нацеливается на объявленную переменную (instance или scene) или использует иной столь же явный typed state reference, а не произвольный string и Lua table. Проект должен позволять собрать следующий паттерн без специализированного UpsertStats:

    if Map.HasKey(guid):
        player = Map.Get(guid)
    else:
        player = Record.Create(PlayerStatistics)
        player = Record.WithField(player, Guid, guid)
        player = Record.WithField(player, Name, name)
    player = Record.WithField(player, Damage, player.Damage + amount)
    Map.Upsert(Statistics, guid, player)

Допускается более компактный GetOrDefault, если типизированный record fallback создаёт значение для отсутствующего ключа и явно описана семантика. Не требовать временных скрытых переменных/небезопасного чтения payload вне scope. Можно сделать pure Map.GetOrDefault и Record.WithField цепочку, затем один Upsert: это атомарная итоговая запись.

Sort/Filter:
- pure transformation не меняет исходную Map/List; результат List допустимого типа, порядок детерминирован.
- SortByField: выбрать доступное поле, ascending/descending; tie-break стабильный (например Guid вторым ключом, если пользователь задал; иначе стабильный исходный порядок). Map.Values определяет детерминированный исходный порядок, не зависимый от pairs/hash traversal. Никаких скрытых damage-specific условий.
- FilterByField: сравнение поддерживаемых типов/операторов (числа greater/less/equal; строки равенство; Boolean равенство); этого достаточно для вкладок с ненулевой статистикой.
- ForEach: snapshot списка на входе, exec body каждого элемента строго по порядку, event-like scope item/index только в body, exec done после нормального окончания; порты валидации запрещают чтение item вне допустимого scope. Без обратного ребра к ForEach. Лимит итераций и budget всего invocation, scheduler не зависает. Вложенность может быть ограничена/запрещена для 07. Ошибка/отмена завершаются диагностируемо; не продолжать бесконечный loop. Не добавлять произвольные while/recursion. Тестировать пустой список и изменение исходной коллекции внутри цикла.
- Не реализовывать пользовательские функции, lambdas/predicate subgraphs сейчас. Подготовить registry для дальнейшего расширения.

## 7. Game Events и Group Roster

Использовать существующий общий реестр событий STEP 06. Добавить adapters нормализованных типизированных payloads независимые от Graph Editor, behavior и конкретного сценария.

Не переносить retail WoW signatures вслепую. Проверить оригинальные 3.3.5a FrameXML / Blizzard_CombatLog, события, varargs и фактическую web-реализацию. В 3.3.5a базовый COMBAT_LOG_EVENT_UNFILTERED обычно передаёт payload в аргументах event callback; не требовать современного CombatLogGetCurrentEventInfo, если он отсутствует. Учитывать отсутствие/вариации API Lasthavens. Документировать подтверждённые сигнатуры, fallback и UNAVAILABLE. Не симулировать игровые события как реальный операторский тест.

### 7.1. Roster

Общий нормализованный snapshot текущей группы:

- участники с Guid, Name и при наличии Class/UnitToken; включить текущего игрока ровно один раз; Count = количество участников с учётом player (solo = 1 при готовом игроке);
- опционально raid через legacy API, но поведение party/solo обязательно; режим raid тестировать отдельно и не объявлять PASS без проверки;
- старые PARTY_MEMBERS_CHANGED, RAID_ROSTER_UPDATE и подходящие lifecycle/unit events (проверить на 3.3.5a); не делать полный scan на каждый боевой event;
- current roster query: Group.Count, Group.Members, Group.ContainsGuid; отдельные GameData sources/read/subscribe либо typed event adapter с тем же общим кешем. Недоступность roster не равна пустой группе.
- On Group Changed: old/new count, countChanged, old/new immutable membership snapshot или нормализованные joined/left; одно событие на реальное изменение набора GUID, не на каждый шумный native event. Если состав изменился при том же количестве, membership обновляется и countChanged=false. При первичной загрузке baseline не должен создавать ложный запрос очистки. Для группы/рейда определить одинаковую семантику подсчёта и отразить ограничения.
- При обработке боевых событий принадлежность источника к текущей группе фиксируется по корректному snapshot на момент приёма данного события, а не по произвольно позднему чтению roster из очереди. Неподтверждённое membership сообщать явно. Не добавлять NPC и питомца отдельной строкой как игрока. Атрибуция питомца владельцу — только при достоверной связи GUID; в MVP допустимо отдельно исключить pet damage и задокументировать ограничение, оставить payload и архитектурную возможность расширить. Не угадывать владельца по имени, class или позиции.

### 7.2. События журнала боя

Обязательный каталог: On Damage, On Heal, On Resurrection (или On Resurrection Cast/Offer, если семантика доступного события ограничена). Для расширения системы также добавить нормализованные On Combat Started/Ended, On Spell Cast и On Aura Applied/Removed (при доступном подтверждённом контракте; отсутствие API отображать явно, а не возвращать молча пустые данные). Переиспользовать Player.InCombat source/state, не дублировать watcher. Унифицированный Event Registry, metadata и порт-подписи.

Поля для событий урона/лечения/воскрешения:

| Поле | Тип / смысл |
|---|---|
| Kind / Subevent | Конкретный нормализованный тип, исходный subevent при наличии |
| Timestamp | Число с документированной единицей и источником времени |
| SourceGuid, SourceName | Строки, наличие данных явно |
| DestGuid, DestName | Строки, наличие данных явно |
| SourceIsGroupMember | Boolean + availability, snapshot на момент event |
| SpellID / SpellName | Идентификатор / строка при наличии; не выдумывать SpellID для SWING |
| Amount | Число, фактическое поле combat log; для Damage/Heal |
| Overkill / Overhealing | Число/availability (нормализовать отрицательные sentinel) |
| Critical и прочие доступные признаки | Типизированные поля; корректно обработать nil/false |
| EffectiveAmount | Если точная семантика подтверждена — вычисляемое значение по документированному контракту; raw Amount тоже сохраняется |

Урон: минимум SWING_DAMAGE, RANGE_DAMAGE, SPELL_DAMAGE, SPELL_PERIODIC_DAMAGE, плюс SPELL_DAMAGE_SHIELD / DAMAGE_SHIELD / DAMAGE_SPLIT и прочие только после сверки legacy событий и необходимости. Не учитывать MISSED как урон, не складывать одновременно одинаковые события из COMBAT_LOG_EVENT и COMBAT_LOG_EVENT_UNFILTERED. Не дедуплицировать одинаковое время/amount — два действительных удара могут совпадать. Использовать единственный подходящий источник и честно описать наблюдаемую полноту combat log. Не вычислять глобальную статистику сервера, только данные, видимые клиенту.

Исцеление: SPELL_HEAL и SPELL_PERIODIC_HEAL; raw amount, overhealing, effective amount по подтверждённой семантике. Воскрешение: SPELL_RESURRECT, если доступно; точно различать событие предложения/применения и факт принятого воскрешения. Не называть счётчик «успешные воскрешения», если клиент сообщает только cast/offer. Подходящий счётчик должно быть возможно собрать и назвать в графе.

Не хранить все события в SavedVariables или неограниченном буфере, не логировать боевые события в чат по умолчанию. При невалидном/missing payload — bounded диагностика с количеством отказов и возможностью сверить пример, не выдумывать GUID, ability ID, amount.

### 7.3. Поток событий и производительность

Здесь фундаментальное отличие event stream от предыдущих state snapshots.

- Один нативный combat-log listener на Runtime, общий parser, регистрация по нужным подпискам. Отфильтровывать ненужные subevents и при необходимости scope (например, только текущие участники группы) до постановки в очередь; сохранять возможность подписки на события других доступных unit.
- Нормализовать payload один раз, fan-out только подписанным активным graph instances. Сохранять детерминированный порядок доставки в пределах экземпляра; immutable payload не переиспользовать с мутированием между invocations.
- Нельзя применять latest-value coalescing к Damage/Heal/Resurrect и другим occurrence events. Каждый принятый event должен быть обработан ровно один раз в каждой соответствующей подписке (если runtime не отменён). Допустимо batching обработки за кадр, но не заменять 10 hit events одним последним event.
- При большом потоке scheduler использует bounded queues и budgets; не блокировать UI, не расширять очередь бесконечно. Известный лимит очереди v0.6.0 = 32 на тестированный instance; проанализировать его достаточность для combat stream. Настроить ограниченный буфер и fair scheduling между экземплярами, проверить burst и длительную нагрузку. Не отключать защитные лимиты.
- Overflow/drop: явный счётчик по типу/instance, статус incomplete/loss в диагностике, нельзя выдавать неполные суммы за полную статистику. При штатном тестовом потоке не терять события. Зафиксировать размер очереди, throughput mock, максимальную задержку в тесте, обработанные/отклонённые counts; это не browser benchmark.
- При pause Edit, unload, disable и удалении графа очищать очереди и подписки по контракту, не доставлять stale events в новый instance. Пока граф остановлен, события не накапливаются для скрытого replay. Повторный Play начинает новое наблюдение; сохранить state в пределах scope и явно описать промежутки, в которые сбор не шёл.
- Изменения variables в потоке событий не должны вызывать полный re-sort/rebuild UI на каждый удар. Для будущих views использовать coalescable state-change notification. Уже в 07 диагностический watch и Text leader обновлять разумно, не превращать чтение snapshot в O(N²) на каждый frame.

## 8. Редактор типов, переменных и нод

Добавить реальные UI операции, не только backend API:

- вкладка/панель Types: создать record, добавить/переименовать field, выбрать тип и default, проверить/удалить; при использовании — явная защита удаления или подтверждённый migration workflow без потери ссылок.
- Graph Variables и Scene Variables: создание, выбор scope, тип через picker (включая Map<String, Record>, List<Record>), валидный default (пустая коллекция доступна кнопкой; сложный редактор entries defaults не обязателен в 07), rename, удаление при отсутствии ссылок; показать ссылки и использование.
- Graph Editor: контекстное меню совместимых нод в зависимости от typed port, Record field picker, variable selector, generic type arguments, typed event payload fields. При смене типа/field не оставлять активную невалидную связь; атомарно отклонить или явно уведомить и дать восстановить.
- Для variable Get/Set и event payload types применять существующую динамическую metadata ports архитектуру; не создавать отдельный hardcoded UI для каждого пользовательского типа.
- Отображать TypeRef понятным текстом: String, PlayerStatistics, Map<String, PlayerStatistics>. Поддерживать поиск по имени/категории и ясные ошибки несовместимых портов. Ссылки хранятся по ID.
- В Play доступен **read-only runtime inspector** для выбранного graph instance/scene: значения переменных, просмотр record fields, ограниченный/страничный список или Map entries, count, collection version, последние events/status/drop counts. Переиспользовать /wuis graphs либо ввести документированную команду /wuis state. Не заставлять переходить в Edit и приостанавливать программу ради просмотра. Не выводить огромные payloads и не обновлять весь UI при каждом event.
- Интеграция с movable/resizable workspace, resetui, Shift Peek, focus и caret. Сохранение после перезапуска, safe Edit/Play, отсутствие дубликатов controls/wires. В 07 не переделывать Graph Editor UX полностью, если текущий рабочий; исправлять выявленные регрессии.

## 9. Интеграционные сценарии 07 (без пользовательского Lua)

Обязательные сценарии должны быть доступны через визуальный интерфейс; предоставить шаги ручной сборки и demo, созданное стандартным model API. Demo не добавлять/запускать автоматически, не подменять недостающие ноды Lua handlers.

### A. Счётчик кликов

Обычный Button → Click → Add(Get Variable Counter, 1) → Set Variable. Второй Behavior/объект читает scene Counter через On Changed и обновляет Text (Number to Text). Reset кнопка сбрасывает. Два экземпляра графа с instance Counter независимы. Edit/Play сохраняют runtime-состояние в загруженной сцене; reload переинициализирует default.

### B. Пользовательская структура и словарь

Создать PlayerStatistics и scene Statistics: Map<String, PlayerStatistics>. На On Damage:
1. Branch на SourceIsGroupMember и доступность нужных полей.
2. Получить существующий record по SourceGuid либо новый default record.
3. Обновить Guid, Name и Damage = previous + event.Amount (или EffectiveAmount, если доступно и явно выбрано); сохранить через Upsert.
4. Map.Values → Filter damage > 0 → SortByField Damage descending. Показать лидера и число через Text; при пустом списке — явный fallback.

Повторные события того же GUID накапливаются в одной записи. Два одноимённых игрока с разными GUID не сливаются. При выходе игрока старые данные остаются. Не учитывать новые события ушедшего источника как игрока текущей группы. При возвращении запись продолжается. При недоступном roster/amount/payload выводится диагностируемый status, а не ложный ноль.

### C. Несколько метрик

Добавить On Heal и On Resurrection и записывать их в тот же пользовательский record в отдельные поля; метрики не затирают друг друга. Отобразить лидера по Healing отдельно. Счётчик воскрешений подписан по точной семантике события, не обещает подтверждённый revive, если это лишь offer. Допустимо получить NOT TESTED на конкретном live event при отсутствии возможности ручного теста. Mock scenarios обязательны.

### D. Изменение состава и ручная очистка

On Group Changed → Branch(countChanged) → Set Scene Boolean PendingReset=true + Set Text «Состав изменился. Очистить статистику?». Обычная кнопка «Очистить» → Clear Map → Reset PendingReset, другая «Оставить» → Reset PendingReset без очистки. Новые события продолжают поступать независимо от PendingReset. Смена участника при том же count не очищает и не запрашивает reset, но membership обновляется. Повторные запросы не накапливают модальные окна. Здесь пока используются обычные Text/Button, не реализовывать универсальный модальный Dialog до STEP 09.

### E. Коллекции и ForEach

Собрать список значений словаря, отсортировать, ограниченно пройти ForEach и вывести имена/числа в локальный trace или объединённую строку локального Text; не автоматически публиковать в чат. Проверить порядок, пустые коллекции, удаление, clear и bounded iteration. Demos могут использовать искусственные input values из обычных графов для проверки типов, но live combat events не считать протестированными ими.

### F. Производительность и безопасность

Несколько collector/watch graphs делят один нативный listener/roster cache, но имеют собственные scopes. В бою обновляются только безопасные существующие визуальные компоненты. Не создавать protected frames или менять SecureAction/KeyBinding. Вход в Edit запрещён в бою. State changes сами никогда не кастуют, не используют предметы, не меняют protected actions, не публикуют chat. Для события с ошибочным payload/graph ошибка изолирована; остальные графы работают.

## 10. Модель и Storage

Следующая schema (предположительно 6, проверить реализацию): добавить реестр типов, декларации графовых и scene variables. Миграция 5 → новая схема добавляет пустые structures/variables без удаления graph resources, node IDs, edges, Behavior assignments, прежних привязок, geometry, textures, editor layout. Миграции со старых схем продолжают работать через существующий pipeline.

Сериализуются только declarations/defaults/type descriptors и программа; не сохранять runtime state, события, коллекции накопленной статистики, subscriptions, error counters или native refs. Валидация unknown type/version, missing field/variable ref, incompatible schema, удаление используемых типов, dangling ports. Сохранить исходные данные неизвестной версии без исполнения затронутого графа. Схема должна быть расширяемой для будущих function signatures, template data context и persistent variables.

## 11. Тесты

Использовать Lua 5.1.5, существующую mock suite (runtime/core/components/editor/layout/data/graph), новые state/records/collections/events тесты. Проверить Lua syntax, сборку, CRC/TOC, регрессии прежде принятых этапов.

Минимальное покрытие:
- schema migration, roundtrip типов/defaults/variables, стабильные IDs, rename, type mismatch, unknown ref, deletion used items, recursive type/depth/size checks; graph persistence без runtime values.
- Record field operations, false/0/missing, GUID strings, Map repeated upsert/get/remove/clear, List indices/bounds, типизация generics, sort tie break, filter, empty lists, invalid/NaN, no unintended alias mutations. Никаких full-map копий на hit: измерить структуру операций или profiler mock/инструментированные копирования.
- instance isolation, shared scene variables, defaults, pause/restart, explicit reset, scene unload and new activation, graph reassignment, variable change notifications, no-op, scheduler invalidation/memoization, feedback loops/budget и error isolation.
- ForEach: iteration order, per-body event scope, done, empty, source modified by body, bounded iterations, budget overflow.
- legacy payload variants damage/heal/melee/spell/periodic/rez, missing API/flags/args, two identical actual events не склеиваются, current membership snapshot при смене roster, same name/different GUID, join/leave/rejoin, same count replacement, initial baseline; raid support — если реализован.
- два графа подписаны на event → один listener/parse per event; deactivation cleanup, no stale delivery; shared GameData adapters 05/06 работают; отсутствие лишних event handlers.
- replay synthetic event sequences с известным ожидаемым результатом по GUID и метрикам. Например, 5 000+ смешанных событий (удар, лечение, смена группы, одинаковые timestamps, неучитываемый NPC) с пакетами обычной и burst нагрузки в разумных пределах принятого scheduler. При штатном потоке точное совпадение totals/counts, no drop; отдельно принудительное превышение лимита подтверждает диагностику/drop counter, bounded memory, не зависает. Не подгонять тест только под маленькую очередь. Указать фактический профиль и результаты.
- Editor: creation/rename/delete types and fields, scope selection, generic types, variable nodes, event ports, connections, validation, runtime inspector, focus, picker, workspace и повторное открытие; mock — не подтверждение реального нативного визуала.
- не менее 10 циклов после прогрева: scene load/unload, Edit/Play, editor windows, state views, listener subscriptions, event queues. Численные counters для non-native state resources и Frame/Texture/FontString/handlers. Сохранение ограниченных пулов допустимо; после выгрузки не должно оставаться активных instances, subscriptions, owners, queues/state scopes этой сцены. Trace и diagnostics имеют пределы.
- Старые A–E 06 и Data Binding 05 продолжают работать; ни одно runtime state mutation/event не меняет project revision или SavedVariables. Протестировать безопасное обновление в бою с mock protection, отсутствие protected calls/taint bypass, регрессия HunterButton/SecureAction/KeyBinding.

Не объявлять полноценную игровую приёмку на основании mock. Не утверждать, что записи combat log полны для всех участников/дистанций или что event parser переносим на browser, пока не проверено. WebPolls.lua учитывать отдельно при повторении.

## 12. Ручная приёмка

README должен включить визуальные пошаговые инструкции по реальному UX, names/ports/config, diagrams или таблицы проводов A–F и команды диагностики. Не требовать /run или ручного изменения базы. Предоставить ACCEPTANCE.md с PASS / FAIL / NOT TESTED и шагами воспроизведения.

1. Импорт 0.7.0, миграция, старые графы/Behavior/Data Binding/UI, прежние действия.
2. Создание/переименование структуры, fields, выбор Map/List generic type, defaults, защита удаления/несовместимых ссылок.
3. Instance/Scene Variables визуально, счётчик обычных кликов, две области видимости, reset и On Changed, runtime inspector.
4. Map/Record операции, GetOrDefault, Upsert, смена field, GUID, сохранение независимых записей. Sort/Filter и ForEach на тестовых данных.
5. On Combat Started/Ended, Spell Cast/Aura events по фактической доступности, типизированный payload.
6. On Damage в реальной игре: обычная атака, дальняя/заклинание, периодическая способность если доступна; compare source/dest/amount/учёт со штатным видимым боевым журналом. Не требовать невозможный сценарий конкретного класса.
7. On Heal (прямое и периодическое, если доступно), effective/raw amount. On Resurrection согласно доступной семантике; отдельные статусы NOT TESTED при отсутствии возможности.
8. Group Roster: solo, party join/leave, Count/ContainsGuid, сохранение прежних результатов ушедшего, возвращение, смена состава без изменения count если возможно; raid — отдельно, при наличии.
9. Сценарий B/C: несколько участников и накопление, независимые Damage/Healing/Resurrections, сортированный лидер и отсутствие записи для источника вне группы. Сценарий D: запрос через Text, оставить/очистить; новые события не уничтожают pending reset.
10. В Play проверить inspector, counts/trace/errors/event loss diagnostics. Показывать реальные данные, не писать в проект. Сбор при обычном бое без заметного лага/спама, безопасные visual setters.
11. Edit/Play без потери совместимого state, выключение/включение Behavior, unload/reload scope; /reload и restart страницы — графы и declarations сохранены, runtime статистика сброшена в defaults как запланировано.
12. Старые UI/графы, SecureAction/KeyBinding/HunterButton, регрессия, cleanup и 10 циклов, отсутствие новых blocked action/taint.
13. Отдельно TextureProbe, если ещё не проверен: сама L и ромб в Texture после выбора, reload и restart. Статус эксперимента независим.

Разделить независимые проверки, чтобы отсутствие group/raid/rez/heal возможностей не маскировалось общим PASS. Указать все воспроизводимые ограничения и реально выполненные тесты. До оператора все live results NOT TESTED.

## 13. Поставка, Git, документация

- Обновить AGENTS.md, README, docs/nodegraph-model.md, docs/nodegraph-runtime.md, docs/nodegraph-editor.md; добавить docs/game-events.md, docs/variables-and-collections.md.
- Документировать типизацию и семантику runtime state, ownership, snapshot/version, WotLK adapter contracts, event loss handling, ограничения текущего scope и roadmap 08–10.
- report/STEP_07_EVENTS_STATE_COLLECTIONS/REPORT.md, TESTS.md, GIT.md, ACCEPTANCE.md.
- Версия 0.7.0, artifacts/WoWUIStudio-0.7.0.zip, резервный no-probe согласно прежнему workflow при необходимости, контрольные суммы и проверка состава.
- Коммиты по логически завершённым проверенным изменениям. Не создавать remote без разрешения. STEP 07 остаётся в feature branch до подтверждения игровой приёмки. Не начинать STEP 08. Не менять main после принятия STEP 06 и не уничтожать чужие изменения.
- Итоговый отчёт кратко: возможности, выполненные тесты и числа, фактические ограничения, ZIP, ручные инструкции, Git status.

## 14. Definition of Done

- STEP 06 принят по фактическому сообщению оператора, не сфабрикованы индивидуальные PASS.
- Пользователь может визуально создавать типы, переменные и типизированные коллекции; state изолирован/разделяется по выбранному scope.
- Реальные normalized combat/roster events подключены к универсальному Event Registry и безопасному executor.
- Сценарии A–F достижимы средствами графов, без специального PlayerStatistics/DamageMeter Lua. Есть реальные инструкции ручной сборки.
- Очереди событий не коалесцируют occurrence events, overflow явно наблюдаем; точность агрегации и lifecycle подтверждены локальными тестами.
- Backward compatibility, сохранение definitions, безопасный state, bounded runtime, документация и ZIP готовы; весь непроверенный Lasthavens функционал остаётся NOT TESTED.

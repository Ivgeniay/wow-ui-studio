# WoWUIStudio 0.12.0

[Visual Editor](docs/visual-editor.md) и Runtime Core для русского браузерного клиента Lasthavens WotLK 3.3.5a, сборка 12340. Стандартные панели остаются на месте. Ядро работает на любом классе. Тринадцать компонентов поддерживают графику, ввод и визуальные программы Behavior. Демо создаётся только по команде. В новой базе активна одна пустая сцена Main.

[Модель, API и жизненный цикл](docs/runtime-core.md) · [Компоненты](docs/built-in-components.md) · [Layout](docs/layout-system.md) · [Отчёт STEP 04.3](report/STEP_04_3_RECT_TRANSFORM_LAYOUT/REPORT.md)

[Модель графа](docs/nodegraph-model.md) · [Исполнитель](docs/nodegraph-runtime.md) · [Редактор графов](docs/nodegraph-editor.md) · [Лист приёмки](report/STEP_09_SAFE_DELETE_DIALOGS_CHAT/ACCEPTANCE.md)

## STEP 12 · Урон питомцев и руководство

[Установить 0.12.0](artifacts/WoWUIStudio-0.12.0.zip) · [Обмен и макросы](docs/scene-sharing.md) · [CURRENT](docs/dialogs-chat.md) · [Проверить в игре](report/STEP_12_IN_GAME_MANUAL/ACCEPTANCE.md) · [Отчёт](report/STEP_12_IN_GAME_MANUAL/REPORT.md)

Оператор функционально принял STEP 11C, версия 0.11.2. Индивидуальные результаты не переданы. [Архив](artifacts/history/WoWUIStudio-0.11.2.zip) · [История](report/STEP_11C_SCENE_SHARING/ACCEPTANCE.md). Приёмка 0.12.0 ожидается.

**Существующая таблица.** Сохраните резервную копию. Вне боя откройте `/wuis edit`, выберите саму сцену в дереве → «Учёт урона питомца». Проверьте граф и восемь замен → «Применить 8 замен». Заголовок, положение, псевдоним, группа узлов, канал и топ сохраняются. Для несовместимого графа используйте [ручное подключение](docs/combat-statistics.md). При импорте старого WUIS1 копия требует отдельного доверия.

**Новое демо.** В Edit выполните `/wuis statsdemo create`. Если демо уже существует, команда только выберет его. В Play очистите статистику, дайте ударить только питомцу. Ожидается одна строка владельца. Сравните с журналом, добавьте собственный урон, откройте новый отчёт и закройте без отправки. В `/wuis help` найдите «питомец». Разбор [CreditGuid и диагностики](docs/game-events.md) объясняет, почему без подтверждённого GUID питомца зачёта нет.

## Обмен сценами и отчёты

1. В Edit выберите сцену → «Экспорт» → «Выделить всё». Скопируйте текст. В «Проект» → «Импорт сцены» вставьте пакет или отдельную пронумерованную часть и нажмите «Проверить». Сверьте состав и действия. «Импортировать копию» создаёт выгруженную сцену.
2. Проверьте копию и её макросы. Для включения выберите «Проверить действия и доверие», подтвердите доверие и нажмите «Загрузить». В свойствах задайте свободный псевдоним stats. Нажмите строку готового макроса для копирования.
3. В Play проверьте `/wuis stats status`, `/wuis stats off`, `/wuis stats on`, `/wuis stats toggle`. Скрытая сцена продолжает сбор. Выгрузка сбрасывает суммы. Удобна также команда `/wuis scene "Статистика боя" toggle` с именем вашей сцены.
4. В новой статистике «Отчёт» берёт адрес активного поля ввода. Прочитайте заголовок и текст, затем закройте окно. Для проверки ничего отправлять не требуется. Старые сцены сохраняют выбор канала.

## Справка

Оператор функционально принял [0.11.1b](artifacts/history/WoWUIStudio-0.11.1b.zip) с замечаниями к объяснениям и крупным схемам. [История STEP 11B](report/STEP_11B_NODEGRAPH_UX/REPORT.md). Наблюдение в Play ранее оставалось NOT TESTED.

В `/wuis help` ищите «записать результат проверки», «снятие эффекта» или «изменение счётчика». Колесо над схемой меняет масштаб у курсора, рядом листает статью. Тяните фон или карточку ЛКМ. Дважды нажмите на фон для обзора. Диагностика доступна по `/wuis help debug`, закрытие по `/wuis help close`.

Вне боя откройте `/wuis help` или «Справка» в Toolbar. Начните со статьи Click. Для проверки реального графа откройте Behavior и нажмите ПКМ по ноде. Поиск понимает «мышь», object, Map.Upsert, «урон» и «прозрачность». Иллюстрации работают локально и не запускают игровые действия.

[Руководство](docs/in-game-manual.md) · [Inspector](docs/inspector.md) · [Canvas](docs/visual-editor.md) · [NodeGraph](docs/nodegraph-editor.md)

В «Вид» нажимайте «Контуры» для смены режима. Во время изменения размера проверяйте подпись под рамкой. В Shape раскройте диагностику для сравнения метода и непрозрачности. В графах тяните от входа или выхода. В меню «Режим» доступны рамка, группы и поиск. Для реальных значений откройте `/wuis graphs` в Play. STEP 12 остаётся отдельным будущим аудитом.

## STEP 11A · Рабочее пространство

Оператор визуально проверил 11A с замечаниями. [Отчёт](report/STEP_11A_EDITOR_WORKSPACE/REPORT.md).

Вне боя откройте `/wuis edit`. Слева выберите сцену и объект в Иерархии или ресурс в Проекте. Справа откроются свойства. В меню «Вид» находятся контуры, сетка, приглушение, изоляция выбранной ветки и сброс компоновки. Для выхода используйте «Выйти из Edit» или `/wuis play`. Команда `/wuis resetui` сохраняет сцены и графы.

Отдельная HunterButton удалена. Старые настройки игнорируются. Пользовательские SecureAction сохранены.

[Общие контролы и каталог](docs/visual-editor.md) · [Прозрачность](docs/shapes-and-masks.md) · [Заголовки старой статистики](docs/combat-statistics.md) · [Отчёт](report/STEP_11A_EDITOR_WORKSPACE/REPORT.md)

## Combat Statistics · 0.10.0

Вне боя выполните по очереди `/wuis edit`, `/wuis statsdemo create`, `/wuis play`. Нанесите один удар без питомца, сверьтесь с журналом. «Отчёт» для непустого рейтинга откроет CURRENT, «Закрыть» отменит просмотр. «Очистить» требует отдельного подтверждения. Суммы живут до выгрузки сцены или перезагрузки клиента. В Edit сбор приостановлен. Для группы или рейда канал выбирают в Chat.PreviewList.

[Сборка с пустой сцены и все соединения](docs/combat-statistics.md) · [Проверки](report/STEP_10_COMBAT_STATISTICS/TESTS.md) · [Приёмка](report/STEP_10_COMBAT_STATISTICS/ACCEPTANCE.md)

Если панель пропала, проверьте в Edit загрузку сцены и назначение Behavior, затем `/wuis graphs` и `/wuis views`. Для потерянных окон есть `/wuis resetui`. Повторный create выбирает готовую сцену без перезаписи. При ошибке создания проверьте конфликт имени PlayerStatistics и оставшиеся объекты в Hierarchy. Перед удалением сохраните копию базы. В Edit закройте форму, выполните `/wuis statsdemo remove` или выберите сцену → «Удалить сцену». Изучите план и внешние ссылки, отмените при сомнении. После подтверждения восстановление правок возможно из резервной копии. Для нового примера повторите create.

## Shape Lab · 0.9.2

В Edit сравните `/wuis shapedemo a` и `/wuis shapedemo b`. Подтверждено отображение Shape Lab и TextureProbe в 0.9.1. Новая альфа требует проверки.

[Shape и Mask](docs/shapes-and-masks.md) · [Результаты mock](report/STEP_09_2_SHAPE_QUALITY/TESTS.md) · [Лист приёмки](report/STEP_09_2_SHAPE_QUALITY/ACCEPTANCE.md)

После установки проверьте `/wuis` и прежние сцены, затем выполните `/wuis edit` и `/wuis shapedemo create`. На холсте сравните Quickshot, круг, овал, капсулу и полосы. У Mask в Инспекторе переключайте Auto и Strips для круга и овала. Примените изменения и посмотрите результат. Для прокрутки строк перейдите в `/wuis play`. Команда `/wuis shapes` выводит методы и счётчики, `/wuis shapes ui-12` фильтрует по ID объекта. Для удаления вернитесь в Edit, закройте форму компонента, выполните `/wuis shapedemo remove` и проверьте план перед подтверждением.

На собственном объекте добавьте Shape для панели либо Texture → Mask для картинки. Отключите Mask для возврата к исходнику. Клик, выделение и потомки сохраняют прямоугольную геометрию. Полосы экспериментальны. Игровая приёмка 0.9.2 ожидается.

## Установка

[Игровая приёмка 0.9.0](#игровая-приёмка-step-09) · [Game Data](docs/game-data-binding.md) · [Текстуры](docs/texture-catalog.md) · [Отчёт](report/STEP_09_SAFE_DELETE_DIALOGS_CHAT/REPORT.md)

1. В Chrome откройте [Lasthavens Addon Manager](https://github.com/Jamba777/lasthavens-addon-manager#add-and-manage-addons).
2. Нажмите **Import ZIP** и выберите `artifacts/WoWUIStudio-0.12.0.zip` без распаковки.
3. Включите **Enabled** и перезагрузите страницу [Lasthavens](https://lasthavens.com/).
4. Войдите любым персонажем.

При обновлении внешняя база остаётся версии 1. Проект переходит на схему 7. При миграции с 0.7.0 сохраняются графы, переменные и ID, добавляется пустой реестр templates. Новые ID ui-N не используются повторно. История удалений версии 0.2.0 неизвестна. Не откатывайте базу к старой версии аддона во время проверки.

## Игровая приёмка STEP 09

**0.9.0 · NOT TESTED в Lasthavens.** Начните с [листа приёмки A–D](report/STEP_09_SAFE_DELETE_DIALOGS_CHAT/ACCEPTANCE.md). В нём отдельно проверяются старая сцена, обе операции удаления и внешние ссылки. [Устройство плана](docs/delete.md) · [Диалоги, вкладки и чат](docs/dialogs-chat.md) · [Локальные тесты](report/STEP_09_SAFE_DELETE_DIALOGS_CHAT/TESTS.md)

После обновления проверьте `/wuis` (0.12.0), `/wuis core` (схема 7). Вне боя откройте `/wuis edit`. Выберите тестовую сцену в Иерархии → «Удалить сцену». Для View Lab можно также выполнить `/wuis viewdemo remove`. В Инспекторе сверьте название, состав и раскрываемые ресурсы. «Отмена» и Esc ничего не удаляют. «Да, удалить» применяет весь план. Если есть конфликты, раскройте владельца. «Показать» открывает ноду или объявление. После закрытия графа нажмите «Пересчитать удаление». Можно сразу нажать «Выбрать замену…» и строку цели. Проверяйте список правок перед подтверждением. Удаление необратимо.

### Report Lab без группы

1. В Edit выполните `/wuis reportdemo create`, затем `/wuis play`. Если старые сцены закрывают пример, предварительно выгрузите их в Edit. Выгрузка сбрасывает временные данные этих сцен.
2. Нажмите «Данные» → «Очки». В таблице две видимые строки из четырёх. «Отчёт» открывает LOCAL с текстом «Лис 100 • Мир 60 • Кит 35». Закройте окно. «Раунды» → «Отчёт» даёт «Мир 5 • Яр 4 • Лис 2». Повторная кнопка отчёта обновляет снимок.
3. «Смена числа» дважды обновляет размер тестовой группы. «Оставить» сохраняет таблицу. «Очистить» → «Очистить» сбрасывает обе вкладки. «Данные» заново вносит примеры.
4. Диагностика — `/wuis dialogs`, `/wuis views`, `/wuis graphs`. Для правки в Edit выберите Report Lab → Control → Behavior → «Открыть граф». Для удаления используйте `/wuis reportdemo remove` в Edit либо Иерархию и «Да, удалить».

### Как собрать граф вручную

В загруженной пользовательской сцене создайте объект Control с Behavior → «Создать и назначить». На отдельных объектах создайте обычные Button. В графе нажимайте ПКМ по пустому месту, вводите ключ, нажимайте «Поиск». Константы подтверждайте «ОК». У Click выбирайте «Цель • Button». Назначайте граф только одному контроллеру для каждой управляемой пары панелей.

**Подтверждение.** Через Scene Variables создайте Statistics типа Map<String, Number> или используйте свою Map. Все следующие узлы должны быть в одном графе. У Dialog.Confirm задайте key = clear, title = Очистить статистику?, message = Удалить все записи?, yes = Очистить, no = Оставить. У On.DialogResult задайте тот же key. Для локального запуска подключите Click.exec прямо к Dialog.Confirm.enter. Реальная ветка состава использует первую пару проводов таблицы.

| Выход | Вход |
|---|---|
| On.GroupChanged.exec и countChanged | Первый Branch.enter и condition соответственно |
| Первый Branch.yes | Dialog.Confirm.enter |
| On.DialogResult.exec и confirmed | Второй Branch.enter и condition |
| Второй Branch.yes | Map.Clear (Scene Statistics).enter |
| Variable.Changed (Scene Statistics).exec | Set.CollectionView.Items.enter, вместе со Start.exec |

Оставьте no свободным. Для других реакций есть Boolean declined и cancelled. Первое чтение группы не создаёт события. При той же численности обновляется membership. Сбор продолжается до ответа, Map.Clear очищает актуальные данные. Для Map<String, Number> соедините Variable.Get.value → Map.Values.source → через выход value к List.Sort.source → через value к Set.CollectionView.Items.value с List<Number>. Выберите шаблон Number и ключ Index.

**Вкладки.** Создайте два родителя с заголовками и дочерними CollectionView. Для каждой вкладки используйте один и тот же Map.Values и отдельный List.SortByField по своему числовому полю с descending. Подайте каждый отсортированный value на свой Set.CollectionView.Items.value. У первого Set соедините next с enter второго. В шаблонах выберите соответствующие Item и FirstItem, как в примере STEP 08 ниже. Создайте Boolean Rounds. Соедините каждый Click.exec → Variable.Set.enter, Boolean false или true → value, Set.next → UI.ScrollTo.enter. Цель прокрутки — соответствующий CollectionView, value = 1. Start.exec через Sequence.first и Variable.Changed (Rounds).exec идут на UI.Visible.enter второй панели, её next — на UI.Visible.enter первой. Цели — Transform родителей. Variable.Get (Rounds).value подключите к value второй панели и через NOT.value к value первой. Sequence.second запускает выдачу списков.

**Три строки отчёта.** В «Граф» → Types / Variables → Instance Variables создайте Report типа List<String>. Выберите один из двух отсортированных списков через Flow.Select с сигнатурой List вашего Record, condition = Variable.Get (Rounds).value. Его value подайте в List.Take.source (count = 3), затем Take.value → List.ForEach.source.

- Отдельный Click.exec → List.Clear (Report).enter → через next к List.ForEach.enter. Из body ведите провод к List.Append (Report).enter.
- List.ForEach.item → Record.GetField.record для имени и двух метрик. Значения метрик подайте на Select.Number.yes и no с тем же condition. Select.Number.value → NumberText.value. Два String.Concat с входами a и b объединяют имя, String с пробелом и NumberText.value. Результат → List.Append.value.
- List.ForEach.done → Chat.PreviewList.enter, Variable.Get (Report).value → Chat.PreviewList.value. Для одной строки используйте Chat.Preview.value типа String. Оставьте channel = LOCAL. Для добровольного теста PARTY или RAID сначала прочитайте [правила отправки](docs/dialogs-chat.md).

## Игровая приёмка STEP 08

**0.8.0 · оператор обнаружил блокирующую ошибку удаления. Полная приёмка не завершена.** [Лист оператора](report/STEP_08_TEMPLATES_COLLECTION_VIEW_LAYOUT/ACCEPTANCE.md) · [Устройство шаблонов и View](docs/templates.md) · [Локальные измерения](report/STEP_08_TEMPLATES_COLLECTION_VIEW_LAYOUT/TESTS.md)

После обновления проверьте `/wuis` (0.12.0), `/wuis core` (схема 7), старые ID, привязки и компоновку. Вне боя выполните по очереди `/wuis edit`, `/wuis viewdemo create`, `/wuis play`. Команда создаёт отдельную загруженную сцену **View Lab**. Обе коллекции изначально пусты. При возврате из Edit значения сохраняются до выгрузки.

| Нажмите по очереди | Что должно появиться |
|---|---|
| A +100, B +60, C +25 | 1 Лис 100, 2 Мир 60, 3 Лис 25. Ключи A, B, C |
| B +90 | Мир 150, Лис 100, Лис 25. Заполнение 100%, 66,7%, 16,7% |
| Убрать B, C = 0 | Сначала A и C, затем только A. Нулевую запись отфильтровал граф |
| Очистить, C +30 | Сначала пусто, затем 1 Лис 30 с полной полосой |
| Append пять раз | Четыре видимых «Яблоко». Колесо над строкой или вертикальный жест трекпада показывает пятое без Shift |
| Remove, Set, Clear | Удалится первый элемент, затем останется одна «Груша», затем пусто |

Сверяйте `/wuis views`, `/wuis views ui-25` (подставьте ID объекта) и `/wuis graphs`. Нажмите сообщение в верхней панели Edit или красную строку графа для вывода текста в локальное окно чата. Длинные подписи также видны при наведении. Для удаления выйдите из шаблона, выполните `/wuis edit` из Play, затем `/wuis viewdemo remove`. Подтвердите план удаления в Инспекторе. Общие ресурсы сохраняются, внешние конфликты показываются до подтверждения.

### A. Строка рейтинга с нуля

1. В Edit нажмите «+ Сцена», «Загрузить». У сцены откройте Scene Variables → Types. Создайте Entry через «+ Record». По очереди задайте имя и «Тип • Number» → String для Guid и Name, оставьте Number с default 0 для Damage. Каждый раз нажимайте «+ Поле». В Scene Variables создайте Totals через «Тип • Number» → Map<String, Entry> → «+ Variable». Вернитесь кнопкой «Назад».
2. Выберите сцену → «+ Объект», имя Bar → «Имя • ОК». В «+ Transform» задайте Width 320, Height 28, «Применить». Через «+ Компонент» добавьте ProgressBar, оставьте min 0, max 100, value 60. Для каждого ребёнка выбирайте Bar заново и нажимайте «+ Объект». Добавьте каждому Text. Оставьте центр и Position Y 0, высоту 28. Задайте Place ширину 40 и Position X −138, Name ширину 180 и X −25, Amount ширину 88 и X 111. В полях используйте обычный минус. Подтверждайте каждую форму.
3. Выберите Bar → «Создать шаблон из ветки». Внизу Inspector введите Ranking, нажмите «Тип → создать» и Entry. Появится дерево «Шаблон / Ranking». На каждом ребёнке раскройте «+ Text», прокрутите до «Данные / text» и нажмите «text • Статическое». У Place выберите Index, у Name — Item.Name, у Amount — Item.Damage. Точность 0. Для своего оформления задайте префикс или суффикс и «Применить формат • text».
4. В корне шаблона откройте «+ ProgressBar». Для max выберите FirstItem.Damage, для value — Item.Damage. min остаётся статическим. Проверьте «Просмотр ×1» и «Просмотр ×3». Нажмите «Сохранить шаблон». Вы вернётесь к Bar. Снимите флаг «Включён» у исходника либо удалите эту ветку. «К сцене без сохранения» отменяет изменения открытого ресурса.
5. Снова выберите сцену и создайте отдельный объект Ranking размером 320 × 148. «+ Компонент» → CollectionView → «Шаблон» → Ranking. У «Scene List» оставьте «Граф», у «Ключ» выберите Guid. Укажите Vertical, Stretch, размер 28, интервал 2, отступы 0, Scroll. «Применить». Проверьте «Пример ×3» и «Пример ×0». Для повторной правки используйте «Открыть шаблон» либо «Проект → Шаблоны».
6. Добавьте на Ranking Behavior → «Создать и назначить». В пустом месте графа ПКМ → введите ключ → «Поиск» → выберите вариант с нужной сигнатурой. Провода тяните от выхода к входу. У Number и String введите значение и нажмите «ОК». Подключите следующие порты.

| Выход | Вход |
|---|---|
| Variable.Get (Scene Totals).value | Map.Values (Map<String, Entry>).source |
| Map.Values.value | List.FilterByField (List<Entry>, Damage).source |
| Number 0.value | Filter.compare, переключите op на > |
| Filter.value | List.SortByField (List<Entry>, Damage).source, descending включён |
| Sort.value | Set.CollectionView.Items (List<Entry>).value, цель self |
| Start.exec и Variable.Changed (Scene Totals).exec | Оба к тому же Set.CollectionView.Items.enter |

7. Для A создайте рядом отдельный объект с Button, Text и Behavior. На его графе подключите Click.exec → Map.Upsert (Scene Totals).enter. String «A» → Upsert.key и Map.Get.key. Variable.Get (Totals).value → Map.Get (Map<String, Entry>).source. Map.Get.value → Record.GetField (Entry, Damage).record → выход value к Add.a. Number 100 → Add.b. Record.Create (Entry).value подайте на record первого из трёх Record.WithField. У них поля Guid, Name и Damage по порядку. Соедините каждый value со следующим record. На входы value подайте соответственно String «A», String «Лис», Add.value. Последний выход value → Upsert.value.
8. Повторите на отдельных кнопках для B/Мир/60, C/Лис/25, B/Мир/90 и C/Лис/30. Для C = 0 вместо Add подайте Number 0 прямо на Damage. Для «Убрать B» подключите Click.exec → Map.Remove.enter, String «B» → key. Для «Очистить» используйте Click.exec → Map.Clear.enter. В обоих случаях выберите Scene Totals. Перейдите в Play.

### B. Горизонтальные подписи и обычный контейнер

Создайте Scene Variable Tags типа List<String>. Превратите объект 96 × 26 с Text в шаблон Tag типа String. В «Данные / text» выберите Item. Назначьте Tag объекту с CollectionView 400 × 26, выберите Scene List → Tags, ключ Index, Horizontal, размер 96, интервал 4, Stretch и Scroll. Установите все отступы 0. Для этого View отдельный Behavior не требуется.

На отдельных обычных кнопках соедините Click.exec с enter у List.Append, List.Remove или List.Clear для Tags. На Append.value подайте String «Яблоко», на Remove.key — Number 1. Для Set добавьте вторую Scene List<String> Preset. Соедините Click.exec → List.Clear (Preset).enter, Clear.next → List.Append (Preset).enter, Append.next → Variable.Set (Tags).enter. String «Груша» → Append.value, Variable.Get (Preset).value → Set.value. Не удаляйте из пустого списка.

Для обычной раскладки добавьте на другой объект Layout, создайте внутри три ребёнка с Texture и Text. Измените направление, интервал, отступы и выравнивание. Переставьте детей в Hierarchy, выключите среднего, затем сам Layout. Исходные Transform должны восстановиться. Статические заголовки и кнопки располагайте отдельно от повторяемой ветки.

### C. Бой

В копии сценария A создайте отдельный объект Collector с Behavior и соберите [цепочку B из STEP 07](#b-запись-словарь-и-лидер) для Entry и Totals. Достаточно Guid, Name, Damage. Проверьте все флаги доступности из той инструкции. On.Damage.SourceGuid идёт на оба key и Guid, SourceName на Name, Amount на Add.b. Сохраняйте запись через Map.Upsert только по Branch.yes. Оставьте граф Ranking из A. Очистите Totals перед боем, оставайтесь в Play. Сравните первое и повторное попадания с журналом, отдельно проверьте группу и смену лидера. Выход игрока сам по себе строку не удаляет. Зафиксируйте dropped, unknown и ошибки из диагностики. В Edit сбор остановлен. Упражнение с Source учитывает только прямой урон игроков. Для зачёта питомца используйте [вариант с Credit](docs/combat-statistics.md).

## Игровая приёмка STEP 07

**0.7.0 · принята функционально оператором.** [Лист по независимым проверкам](report/STEP_07_EVENTS_STATE_COLLECTIONS/ACCEPTANCE.md) · [События](docs/game-events.md) · [Каталог переменных и коллекций](docs/variables-and-collections.md) · [Локальные измерения](report/STEP_07_EVENTS_STATE_COLLECTIONS/TESTS.md)

Перед импортом запишите прежние ID сцен, Behavior и графов, расположение и клавиши. После импорта проверьте `/wuis` (0.12.0), `/wuis core` (схема 7), `/wuis bindings`, `/wuis graphs`. Сверьте старую сцену и примеры STEP 05–06.

**Быстрая проверка без боя.** Вне боя выполните `/wuis edit`, затем по желанию `/wuis statedemo`. Команда однократно создаёт и загружает редактируемую сцену Click Lab. Перейдите в `/wuis play`. Нажмите ЛКМ на A дважды, ПКМ на B один раз. Внизу ожидается LeftButton • 2. В `/wuis graphs` нажмите строку Behavior, сверяйте ID с Edit. У двух Input разные Clicks (2 и 1) и общая Totals с двумя записями. В View проверьте trace имён по порядку. «Очистить Totals» возвращает тире и сохраняет локальные Clicks. Графы доступны через Behavior → Открыть граф. Для отключения выгрузите сцену. Для полного удаления снимите назначения, удалите три ресурса через «Граф», затем сцену и тип Click с её ID.

### Как собрать граф вручную

1. В `/wuis edit` выберите «+ Сцена», переименуйте и загрузите. Через «+ Объект» добавляйте отдельные объекты, разносите их на холсте. В «+ Компонент» выбирайте Text для вывода, обычный Button для клика и Behavior для программы. Добавьте Text с подписью на кнопку. Не используйте SecureAction. На объекте-сборщике достаточно Transform и Behavior.
2. У Behavior нажмите «Создать и назначить». У существующего ресурса «Назначить» меняет ссылку, «Открыть граф» открывает назначенный. Вкладка «Граф» → «Types / Variables» открывает декларации. Для общей переменной можно также выбрать сцену в дереве → Scene Variables. Задайте имя, нажмите «Тип • Number», выберите тип, задайте default и нажмите «+ Variable». Для коллекции создаётся пустое значение. В Instance Variables доступна только программа текущего графа.
3. ПКМ в пустом месте → введите ключ → «Поиск». Выберите строку с областью и именем, типом или полем. «Граф» возвращает к списку. Узлы размещайте по столбцам. Для смены сигнатуры нажмите на заголовок узла и строку со стрелкой в инспекторе. При ошибке останутся прежние провода. Снимайте связь кнопкой «Разорвать». Длинные имена портов и типы видны при наведении. Протяните выход на свободное место для списка совместимых входов.
4. Ниже стрелка соединяет правый выход с левым входом. У события управляющий выход exec, у эффекта вход enter и выход next. У константы и большинства вычислений выход value. Укажите число в Number и нажмите «ОК». По одному выходу данных можно сделать несколько проводов. Для двух действий последовательно используйте next или Sequence. Данные события доступны лишь на его ветви. Перед Play добейтесь Ready и проверьте правильность self у визуального setter.

### A. Два счётчика

Создайте сценовую переменную Counter типа Number с default 0. На кнопке создайте граф Input, в нём одноимённую Instance Counter. На второй кнопке назначьте тот же Input. Третий объект с Text получит View, четвёртый с Button получит Reset.

| Граф | Провода |
|---|---|
| Input | Click.exec → Variable.Set (Scene Counter).enter. Variable.Get (Scene Counter).value → Add.a, Number 1 → Add.b, Add.value → Set.value |
| Input | Set.next → второй Variable.Set (Instance Counter).enter. Повторите сложение с **отдельным** Get экземпляра и отдельным Add |
| View | Start.exec и Variable.Changed (Scene Counter).exec → один Set.Text.text.enter. Variable.Get (Scene Counter) → NumberText.value → Set.Text.text.value. У NumberText precision 0 |
| Reset | Click.exec → Variable.Reset (Scene Counter).enter |

В Play нажмите первую дважды и вторую один раз. Ожидается общий текст 3, в снимках локальные 2 и 1. Проверьте Edit → Play, выключение и повторное включение Behavior. Reset меняет общий текст на 0. Повторный Reset не добавляет Changed. Выгрузка и загрузка сцены или /reload обнуляют оба счётчика.

### B. Запись, словарь и лидер

1. В графе Collector откройте Types. Введите PlayerStatistics → «+ Record». В форме полей последовательно добавьте Guid и Name (String), Damage, Healing и Resurrections (Number, 0) через «+ Поле». Выберите строку поля для переименования. Для возврата к полям используйте Types → имя → «Поля». Создайте Scene Variables → Statistics типа Map<String, PlayerStatistics>. Пробное удаление занятой структуры должно показать ссылки.
2. В таблице M означает выбранный Map, R означает PlayerStatistics. Каждый WithField получает предыдущую запись через record. Не нужно временной переменной. На первом обращении Map.Get выдаст default записи и found=false.

| Ветка Collector | Провода |
|---|---|
| Допуск | On.Damage.exec → Branch.enter. Соедините AND попарно слева направо через a,b в порядке SourceIsGroupMemberAvailable, SourceIsGroupMember, SourceGuidAvailable, SourceNameAvailable, AmountAvailable. Результат → Branch.condition |
| Чтение | Variable.Get (Statistics) → Map.Get (M).source. On.Damage.SourceGuid → Map.Get.key и Map.Upsert (Statistics).key |
| Поля | Map.Get.value → Record.WithField (R, Guid).record, SourceGuid → value. Полученную запись → WithField (Name).record, SourceName → value |
| Сумма | Map.Get.value → Record.GetField (Damage).record → Add.a, Amount → Add.b. Выход WithField (Name) → WithField (Damage).record, Add → его value |
| Запись | Branch.yes → Map.Upsert.enter. Выход WithField (Damage) → Map.Upsert.value. Ветка no может остаться пустой |

3. На отдельном Text с Behavior создайте граф Leader. В нём Start.exec и Variable.Changed (Statistics).exec подключите к Set.Text.text.enter. Используйте одного владельца поля на объекте. Данные берите из свежего Get.

| Этап Leader | Провода и настройки |
|---|---|
| Список | Variable.Get (Statistics) → Map.Values (M).source → List.FilterByField (List<R>, Damage).source. Нажмите op до >, подайте Number 0 на compare |
| Порядок | Filter.value → List.SortByField (Damage).source, descending включён. Sort.value → List.Get.source, Number 1 → index |
| Строка | List.Get.value → два Record.GetField.record для Name и Damage. Name → String.Concat.a. Damage → NumberText с prefix « • » и precision 0 → String.Concat.b |
| Пусто | List.Get.found → Select.String.condition, Concat → yes, String «—» → no. Select.value → Set.Text.text.value |

В Play сравните обычную атаку, дальнюю или заклинание и периодический урон с журналом. Для проверки конкретного порта временно подключите через Sequence ещё Log.Number к Amount или Log.String к Subevent. Выход Log доступен локально в trace. При недоступном roster или ошибке разбора проверьте диагностику F. Тире означает пустой список учитываемых записей. Сравните повторные удары одного GUID, двух одноимённых участников при возможности, выход и возвращение. Ушедший сохраняет результат. Новые события вне состава его не увеличивают.

### C. Несколько метрик

В том же Collector создайте две независимые цепочки B с собственными ветками Exec и входами данных, общей остаётся Statistics. Для On.Heal замените Damage на Healing, Amount на EffectiveAmount и проверяйте EffectiveAmountAvailable. Для проверки исходных значений прочитайте Amount и Overhealing с проверкой доступности. На новом объекте повторите Leader с полем Healing в Filter, Sort и GetField. Для On.ResurrectionOffer увеличивайте Resurrections на Number 1, уберите проверку AmountAvailable. Подпись «Предложения воскрешения». Убедитесь, что цифры в остальных полях сохранены. Если событие недоступно, оставьте его NOT TESTED.

### D. Изменение состава и решение пользователя

Объявите Scene Boolean PendingReset со значением false. На объекте с Text создайте следующий граф.

- On.GroupChanged.exec → Branch.enter, countChanged → condition. yes → Variable.Set (PendingReset).enter, Boolean true → value.
- Start.exec и Variable.Changed (PendingReset).exec → Set.Text.text.enter. Подайте Get (PendingReset) на Select.String.condition, строки «Состав изменился. Очистить статистику?» и «» на yes и no, результат на Set.Text.text.value.
- Отдельная кнопка «Очистить» связывает Click.exec → Map.Clear (Statistics).enter → next → Variable.Reset (PendingReset).enter. У «Оставить» Click сразу выполняет Reset.

Первичный снимок не вызывает запроса. Для контроля подключите Group.Count к NumberText через проверку available, Group.ContainsGuid.guid к строке наблюдаемого GUID, Group.Members к ForEach и Record.GetField (GroupMember, Guid). Используйте Start и On.GroupChanged для чтения. Solo даёт 1, player встречается один раз. При обычном входе и выходе ожидается вопрос. При замене без изменения размера вопрос не возникает. Запрос не останавливает Collector. Проверьте оба решения, затем рейд отдельно.

### E. Перебор

В Leader замените прямой переход к setter на Start.exec и Changed.exec → List.ForEach.enter. Подайте Sort.value на source. body → Log.String.enter, item → Record.GetField (Name).record, имя → Log.String.value. Подключите Log.String.next к Log.Number.enter, index к его value. done → прежний Set.Text.text.enter. Проверьте индексы с 1, порядок и пустой список. Связь item с вычислением после done должна отклоняться. Максимум 64 элемента за вызов, сложное тело может исчерпать 256 операций раньше. В этом случае снимите перебор для проверки лидера.

Для проверки List отдельно создайте Instance List<Number>. Соедините Click.exec → List.Append.enter, Number 5 → List.Append.value, List.Append.next → Log.Number.enter. Подайте Variable.Get → List.Count.source и List.Count.value → Log.Number.value. На другой ветке Click с явной целью второй Button подключите List.Remove с key 1, на третьей List.Clear. Проверьте Count, List.IsEmpty и отсутствие частичной записи при удалении за границей.

### F. Безопасность и диагностика

Подключите On.CombatStarted и On.CombatEnded к отдельным Log.Boolean с их value. Для On.SpellCast, On.AuraApplied, On.AuraRemoved повторите проверку с Log.String и Subevent. В бою проверьте Text или ProgressBar на обычном объекте, физические кнопки и клавиши. Edit должен быть недоступен. Сразу после боя выполните `/wuis graphs`, выберите ID Behavior, нажимайте «Обновить» и прокручивайте колесом. При наведении видна полная строка. Доступны версии, количество и первые 12 элементов, ошибки, вызовы и последние 32 строки trace. Можно открыть `/wuis graphs ui-N` с ID Behavior или сцены.

Сравните parsed, rejected, membership?, Roster, pending, errors и dropped до и после. При INCOMPLETE, muted, ошибках полезной нагрузки или паузе в сборе пометьте интервал неполным. Зафиксируйте подтормаживания и сообщения клиента, отдельно WebPolls.lua. Десять раз повторите вход в Edit, открытие графа, Play, снимок и выгрузку. После /reload и после перезапуска страницы проверьте прежние ID, defaults, провода, положение окон, отсутствие накопленных значений и дубликатов обработчиков.

## Игровая приёмка STEP 06

STEP 05 принят оператором, **21/21 PASS**. STEP 06 принят функционально на 0.6.0. Проверенные ноды работают, регрессий не обнаружено. Индивидуальные статусы не выставлялись. Для повторной проверки используйте следующие шаги. Скопируйте [шаблон PASS / FAIL / NOT TESTED](report/STEP_06_NODEGRAPH_FOUNDATION/ACCEPTANCE.md). До обновления запишите ID, размеры, привязки и клавиши прежней сцены. После импорта проверьте `/wuis` (0.12.0), `/wuis core` (схема 7), `/wuis components` (включая Layout и CollectionView). Сверьте сцену и текстуры. Запишите исходные показатели `/wuis bindings` и `/wuis graphs`. Закройте снимок кнопкой «Закрыть».

### Рабочее место

1. Вне боя выполните `/wuis edit`. Нажмите «+ Сцена», задайте имя Lab, «Имя • ОК», «Загрузить». Для каждого корневого объекта выберите Lab, затем «+ Объект». Назовите его, раскройте Transform, задайте Width 220 и Height 28, «Применить». Разнесите объекты мышью. Компоненты добавляйте через «+ Компонент». Для Text задайте отличимый статический текст и нажмите «Применить».
2. Добавьте Behavior. В его поле вместо Graph укажите имя программы и нажмите «Создать и назначить». Для повторного входа раскройте «+ Behavior» и нажмите «Открыть граф». Запишите ID Behavior. В списке ресурсов подпись открывает общий документ, соседняя кнопка «Назначить» меняет ссылку. «Снять граф» освобождает ссылку.
3. Нажмите ПКМ в свободной точке, введите ключ узла, нажмите «Поиск» и выберите точную строку. Например, Start находится в Events, String в Constants, Set.Text.text в Components. Можно также нажать «+ Узел». Входы слева, выходы справа. Золотой > обозначает управление, цветная точка обозначает данные. Подсказка показывает тип. Тяните выход ЛКМ на вход. Для создания подключённого узла отпустите выход на свободном месте и выберите строку с нужным входом. Запись `Start.exec → Set.enter` ниже означает один такой провод.
4. Заголовок выбирает и перемещает узел. Подтвердите простое поле Enter или уйдите с него. Esc отменяет ввод. Булевы значения и перечисления меняются кликом. Чтобы снять связь, нажмите «Разорвать» под нужной строкой. Для удаления узла нажмите «Удалить узел», затем подтверждение. «Граф» показывает имя, список узлов и возврат к масштабу 100%. Выбор узла в списке перемещает его в поле зрения.
5. Сдвиньте фон ЛКМ, измените масштаб колесом, проверьте концы проводов. Переместите окно за верхнюю полосу и измените размер за //. Закройте и откройте его. Проверьте `/wuis resetui` с неприменённым вводом. Сбрасывается компоновка, ввод отменяется, сохранённый граф остаётся.
6. Подтверждённые операции сохраняются сразу. Для проверки выполните `/wuis play`, затем `/wuis graphs`. Нажмите строку Behavior или введите `/wuis graphs ui-42` со своим ID. Прокрутите снимок колесом. «Обновить» делает следующий снимок. Проверьте номер активации (#), self, calls, ops, errors, overflow, subs, owns, значения портов и trace. В Edit исполнение остановлено, видны статические значения и прямые привязки. Для продолжения сборки снова войдите в Edit.

### A · Текст цели

1. Создайте объект A с Text «Резерв A» и Behavior, граф Target. Добавьте Start. Потяните exec на пустое место и выберите Set.Text.text → enter. Этот узел назовём S1. Оставьте цель self. Создайте String со значением «Граф запущен». Соедините `String.value → S1.value`.
2. В Play проверьте начальный текст. В Edit снова откройте Target. Создайте Watch.Unit.Name, щёлкайте unit до target, включите useFallback и задайте fallback «Нет цели». Добавьте **второй** Set.Text.text (S2). Соедините `Watch.exec → S2.enter` и `Watch.value → S2.value`.
3. В Play без цели ожидается «Нет цели». В снимке Start идёт раньше Watch, поэтому первая надпись может не успеть отрисоваться. Выберите две разные цели, снимите цель. Проверьте имя и возврат к «Нет цели». В Edit снимите связь Start с S1 и попробуйте подключить Start к S2. Ожидается отказ event scope из-за чтения данных другого события. Верните S1.

### B · Условный цвет

Создайте B с Text «Здоровье» и Behavior, граф Health. Все цели self. В Watch.Unit.Health.Percent оставьте player. Создайте Less, Number со значением 50, Select.Color, два Color и Set.Text.color. В четырёх ячейках Color задайте RGBA красного 1 0 0 1 и зелёного 0 1 0 1. Каждый цвет подтвердите «ОК».

| Выход | Вход |
|---|---|
| Watch.exec | Set.enter |
| Watch.value | Less.a |
| Number.value | Less.b |
| Less.value | Select.condition |
| Красный Color.value | Select.yes |
| Зелёный Color.value | Select.no |
| Select.value | Set.value |

В Play ниже 50% ожидается красный, от 50% зелёный. Проверьте при уроне и лечении в бою. Для проверки ветвей вне боя меняйте порог в Edit на 101 и 0, затем верните 50. Для проверки Logic вставьте NOT между Less и Select, убедитесь в инверсии и восстановите исходную связь.

### C · Обычный клик

1. Создайте Result с Text. На отдельном C добавьте Text «ЛКМ / ПКМ», Button с обоими фильтрами и Behavior, граф Mouse. Оставьте C без SecureAction. Создайте Click с целью self, Boolean со значением true, Branch, Sequence, Set.Text.text, Get.Text.text и Log.String.
2. У Set нажмите «Цель • Text • self» и выберите строку Result. Для Get в таком же меню поставьте каретку в пустое поле у «Object ID». Наведите на Result в дереве, удерживайте Shift, нажмите ЛКМ, отпустите Shift и нажмите «Object ID». Проверьте совпадение целевых ID компонентов.
3. Соедините `Click.exec → Branch.enter`, `Boolean.value → Branch.condition`, `Branch.yes → Sequence.enter`, `Sequence.first → Set.enter`, `Click.mouse → Set.value`, `Sequence.second → Log.enter`, `Get.value → Log.value`. Оставьте no свободным.
4. В Play нажмите ЛКМ и ПКМ по C. В Result последовательно видны LeftButton и RightButton. Снимок показывает по одному вызову на физический клик и Log после Set с новым текстом. При Boolean=false счётчик растёт, Branch идёт в no, Result не меняется. Верните true.

### D · Прогресс

1. Создайте D с ProgressBar и Behavior, граф Range. Добавьте Set.Progress, Number 0 и четыре источника с unit player. Оба выхода exec от Watch.Unit.Health.Current и Watch.Unit.Health.Maximum подключите к **одному** Set.enter. Соедините `Number.value → Set.min`, `Read.Unit.Health.Current.value → Set.value`, `Read.Unit.Health.Maximum.value → Set.max`.
2. Рядом создайте объект Legacy с ProgressBar. Через «+ Связь • max» выберите Unit.Health.Maximum и «Применить связь». Аналогично для value выберите Unit.Health.Current. Проверьте совпадение полос в Play при изменениях здоровья и максимума.
3. В Range временно подключите Number 0 также к max. В Play ожидаются ошибка диапазона и статическая полоса D, Legacy продолжает работать. Верните Read на max. Добавьте D прямую связь value как у Legacy. В Play получите конфликт Binding с ID, освобождены все выходы Range. В Edit раскройте «Связь» у D, нажмите «Снять связь», проверьте восстановление в Play.

### E · Общая программа

Создайте E с Text «Резерв E» и Behavior. Напротив Target нажмите «Назначить». В Play A и E обновляются совместно. В снимках разные self и activation, у обоих один graphId. Сравните `/wuis bindings` до и после назначения. Увеличивается число подписок, количество наблюдений Unit.Name для target остаётся прежним. Выключите Behavior на E, вернитесь в Play. E покажет свой резерв, A продолжит работу. Включите обратно. Попытка удалить Target через «Граф» при наличии ссылок должна дать отказ.

### Отказы, сохранение и очистка

1. На новом объекте Test добавьте Behavior и создайте пустой граф Errors. Создайте Log.Number без проводов, закройте и откройте программу, затем проверьте отказ запуска в Play. Соедините `Start.exec → Log.enter`, `Divide.value → Log.value`, подайте Number 1 на a и Number 0 на b. В Play проверьте divide by zero, ID узла и продолжение работы A–E. Замените b выходом той же единицы. Проверьте Log 1. Попытайтесь заменить b строкой, затем подключить Divide.value к собственному a. Для цикла из двух узлов добавьте Add, подайте Divide.value в Add.a и попробуйте вернуть Add.value в Divide.a. Ожидается отказ с сохранением прежних связей. Удалите Add и убедитесь в исчезновении провода.
2. В Errors добавьте SpellID. Выделите значение в поле, наведите на точный ранг в книге, Shift+ЛКМ, отпустите Shift, «ОК». Проверьте ID и сохранность каретки при повторном Shift. Добавьте AssetID, нажмите строку Asset, выберите игровую иконку и «Применить текстуру». Проверьте сохранённую ссылку. Эти константы можно оставить без потребителей.
3. На другом объекте с обычным Button назначьте Mouse. В Play один экземпляр удерживает Result.text, второй сообщает owner Behavior. Снимите второе назначение. Временно выключите Text на Result, проверьте Unavailable у Mouse. Включите обратно.
4. В Play проверьте физический ввод по инструкции STEP 05, включая прежние KeyBinding. Дополнительно создайте под объектом с SecureAction обычный дочерний Text с графом Health, проверьте обновления в бою. Зафиксируйте taint, blocked action, Lua-ошибки и возможный отказ setter. Отдельно войдите в бой из Edit с открытым графом. Инструменты закрываются, повторный Edit запрещён, клавиши и запуск графов восстанавливаются после боя. Автодействий быть не должно.
5. Запишите положения окна, узлов, viewport, связи, ID и статические значения. Выполните `/reload`, затем отдельно полностью перезапустите страницу. При каждом входе проверьте свежие данные и новый trace, отсутствие повторных действий, сохранение геометрии, ссылок и резервов в Edit.
6. В Edit выберите Lab и нажмите «Выгрузить». В Play сравните `/wuis graphs` и `/wuis bindings` с исходными счётчиками. Повторите «Загрузить» и выгрузку десять раз, проверяя Play. После проверки снимите ссылки на программы, откройте только тестовые графы по имени, «Граф» → «Удалить граф» → подтверждение. Удалите только Lab через «Удалить сцену» и «Да, удалить». Не удаляйте рабочие сцены.
7. Для отдельной сверки в Play вне боя вызовите `/wuis graphdemo create`, затем `/wuis graphdemo load`. Слева от центра появятся два текста цели, цветной текст, обычная кнопка с результатом и две полосы. Сравните с A–E, проверьте `/wuis graphdemo status`, `/wuis graphdemo unload`, повторный load и `/wuis graphdemo remove`. Ресурсы, используемые другими сценами, останутся. Демо создаётся только явно.
8. **Отдельно проверьте TextureProbe** на Texture 128×128 в полном ZIP. Выберите «Аддон • тест» → Probe, примените и осмотрите сам объект в Play. Видны ли бирюзовая L и розовый ромб после выбора, `/reload` и перезапуска страницы? Запишите [фактический результат](docs/texture-catalog.md#проверка-собственного-файла) в лист оператора. Наличие записи в каталоге само по себе отрисовку не подтверждает.

## Игровая приёмка STEP 05

STEP 04.3 закрыт оператором, **12/12 PASS без замечаний**. Оператор принял STEP 05, **21/21 PASS**. Запись TextureProbe найдена в каталоге. Отрисовка L и ромба отдельно не подтверждена, EXPERIMENT: Custom texture — NOT TESTED. До импорта запишите ID, размеры, позиции, клавиши и вид старых текстур проекта 0.4.3. Сохраните скриншот. Не удаляйте рабочие сцены.

1. Установите полный ZIP по инструкции выше. Проверьте `/wuis` (0.12.0), `/wuis core` (готов, схема 7), старые объекты, геометрию, клавиши, старые path и spell. Запишите исходные счётчики `/wuis bindings`.
2. Вне боя откройте `/wuis edit`. Нажмите «+ Сцена», введите Live, «Имя • ОК», «Загрузить». Для каждого индикатора выбирайте Live в дереве, затем «+ Объект», «+ Компонент» и нужный тип. Разведите объекты мышью. Для полос и текста в Transform задайте Width 220 и Height 28, нажмите «Применить». Запишите ID объектов.
3. Для здоровья добавьте ProgressBar. Оставьте Минимум 0. Нажмите «+ Связь • max». В списке выберите Unit.Health.Maximum, unit оставьте player, «Применить связь». Аналогично задайте value → Unit.Health.Current. Можно выбрать категорию «Юнит» или вписать Health над списком и нажать «Поиск». Сравните с игровым здоровьем до и после урона и лечения. Проверьте и Edit, и Play. Команда `/wuis bindings ui-12` с вашим ID показывает числа.
4. На второй полосе повторите max и value с Unit.Mana.Maximum и Unit.Mana.Current. Потратьте и восстановите ману. На классе без маны ожидается Unavailable и статическая полоса. Для основной энергии или ярости попробуйте Unit.Power.Maximum и Unit.Power.Current.
5. На Text введите «Нет цели» и нажмите «Применить». Через «+ Связь • text» выберите Unit.Name, раскройте player и выберите target, «Применить связь». На втором Text задайте Unit.Health.Percent, unit target, формат NumberText, precision 0, suffix %. Выберите разные цели, снимите цель, выберите снова. Сверьте имена, проценты и возврат к резервному тексту. На fillColor полосы здоровья выберите Unit.Health.Percent, player, NumberColor. Поставьте threshold между наблюдаемыми значениями. При значении не ниже порога цвет yes, ниже — no.
6. Для питомца попробуйте Unit.Exists с unit pet и BooleanText, задайте yes «Есть» и no «Нет». На другом Text проверьте Unit.Health.Current для pet при наличии питомца и после его исчезновения. Без питомца Exists даёт «Нет», здоровье недоступно.
7. Добавьте Texture. Нажмите «Выбрать текстуру». В «Заклинаниях» найдите имя или ID, щёлкните по ячейке и нажмите «Отмена». Откройте снова и подтвердите «Применить текстуру». Проверьте сохранность слоя, цвета, геометрии, настроек SecureAction и Cooldown. В поле «Цвет» настройте RGBA в диапазоне 0…1 и нажмите «Применить». Для возврата к белому задайте четыре единицы.
8. Для этой Texture откройте «+ Связь • color», выберите Aura.Present, filter debuff, unit target. Откройте книгу, поставьте каретку в пустое поле spellId, наведите на нужный ранг «Метки охотника» вне дерева, удерживайте Shift и нажмите ЛКМ на слоте. Отпустите Shift. Проверьте точный ID, BooleanColor, yes белый, no серый. Нажмите «Применить связь». Наложите эффект вручную и дождитесь исчезновения. На Text проверьте Aura.Stacks для доступного суммируемого эффекта с соответствующими filter, unit и ID. Без стаков возможен 0 при наличии эффекта.
9. Для Text выберите Spell.Cooldown.Remaining, укажите изученный ранг через книгу, NumberText, precision 1, suffix « с». В Play вручную примените способность. Счётчик должен дойти до 0.0. Для Spell.Cooldown.Ready настройте BooleanText. Сравните с игровым откатом, включая возможный GCD. Проверьте Spell.Cooldown.Duration на том же ранге.
10. Откройте существующую связь по строке «Связь». Для числового value строковый Unit.Name отсутствует. Проверьте отказ при spellId −1 в настройке заклинания. Смените источник и отмените. Измените резервное значение при активной связи, выделите часть текста, дождитесь обновлений, нажмите и отпустите Shift. Каретка и черновик должны сохраниться. Нажмите «Применить», затем «Связь» и «Снять связь». Проверьте резерв и повторное подключение.
11. В окне текстур раскройте «Заклинания >». Проверьте «Иконки игры», поиск по техническому имени и страницы < и >. Выберите по очереди образцы «UI» и «Цвет». Для сплошного цвета измените RGBA. Переместите окно за заголовок, измените размер за //, закройте и откройте его. При фокусе в поиске Shift временно скрывает инструменты. `/wuis resetui` отменяет выбор и восстанавливает компоновку без изменений сцены.
12. Для эксперимента на отдельной Texture выполните [проверку Probe](docs/texture-catalog.md#проверка-собственного-файла). Ожидаются бирюзовая L, розовый ромб и жёлтый квадрат. Проверьте полный перезапуск страницы, затем `/reload`. Запишите отдельный результат.
13. Проверьте бой. На тестовом объекте с SecureAction и его потомке разместите живые индикаторы. Для проверки ввода назначьте изученный spell на ЛКМ и свободную клавишу через KeyBinding. В Play проверьте физический клик и клавишу, изменения текста, заливки и оттенка. В бою `/wuis edit` должен отклоняться. Отдельно войдите в бой из Edit с открытым окном. Инструменты и черновики закрываются, клавиши проекта восстанавливаются после боя. Запишите любые taint, blocked action и Lua-ошибки. Автоматических действий быть не должно.
14. Запишите ID и настройки. Выполните `/reload`, затем отдельно перезапустите страницу. При каждом входе сверьте проект, геометрию, источники, ID ресурсов, резервные значения и свежие данные при другой цели. В Edit выберите Live, «Выгрузить», проверьте `/wuis bindings`, «Загрузить». Повторите десять раз, открывая Inspector и каталог. Сравнивайте активные subscriptions, observations и ticker с исходными, накопительные updates не обнуляются. Для очистки выберите только Live, «Удалить сцену», проверьте имя и количество объектов, «Да, удалить». Убедитесь, что нет дубликатов, спама и замедления.

### Шаблон оператора

Замените каждое NOT TESTED на PASS или FAIL только после проверки. К FAIL приложите шаги, ID, сообщение и скриншот. При отсутствии класса, питомца или эффекта оставьте соответствующую строку NOT TESTED. Ошибку WebPolls.lua записывайте отдельно с моментом появления, её источник не установлен.

```text
Импорт и запуск 0.12.0                 NOT TESTED
Миграция и ID                         NOT TESTED
Геометрия старого проекта             NOT TESTED
Старые клавиши                        NOT TESTED
Legacy path                           NOT TESTED
Legacy spell                          NOT TESTED
Health current/max                    NOT TESTED
Mana current/max                      NOT TESTED
Отсутствие маны                       NOT TESTED
Основной Power                        NOT TESTED
Target Name и смена цели              NOT TESTED
Target Health.Percent и NumberText    NOT TESTED
Снятие цели и восстановление          NOT TESTED
Pet при наличии                       NOT TESTED
Pet при отсутствии и BooleanText      NOT TESTED
Aura.Present и BooleanColor           NOT TESTED
Aura.Stacks                           NOT TESTED
Cooldown.Remaining                    NOT TESTED
Cooldown.Duration                     NOT TESTED
Cooldown.Ready и GCD                  NOT TESTED
NumberColor                           NOT TESTED
Выбор источника и фильтр типов        NOT TESTED
Ошибочный ID                          NOT TESTED
Отмена связи                          NOT TESTED
Каретка и черновик                    NOT TESTED
Снятие связи и возврат резерва        NOT TESTED
Shift+ЛКМ Spell ID                    NOT TESTED
Каталог заклинаний                    NOT TESTED
Поиск и страницы                      NOT TESTED
Отмена выбора текстуры                NOT TESTED
Применение и сохранность действий     NOT TESTED
Иконки игры                           NOT TESTED
UI-текстуры                           NOT TESTED
Цвет RGBA                             NOT TESTED
Перемещение и размер окна             NOT TESTED
Shift-hide                            NOT TESTED
resetui                               NOT TESTED
Бой ProgressBar                       NOT TESTED
Бой Text                              NOT TESTED
Бой Texture                           NOT TESTED
Защищённый объект и потомок           NOT TESTED
Физический клик                       NOT TESTED
Горячая клавиша                       NOT TESTED
Запрет структурных операций           NOT TESTED
Выход из Edit при начале боя          NOT TESTED
Ошибки, taint и blocked action        NOT TESTED
/reload                               NOT TESTED
Перезапуск страницы                   NOT TESTED
Выгрузка и диагностика                NOT TESTED
Повторная загрузка и стабильность     NOT TESTED
Удаление сцены                        NOT TESTED
EXPERIMENT: Custom texture             NOT TESTED
```

Для последней строки используйте SUPPORTED / NOT SUPPORTED / NOT TESTED.

## Игровая приёмка STEP 04.3

До импорта сохраните скриншот проекта 0.4.2 с ID, размером окна, масштабом UI и полями вложенного объекта. Если возможно, используйте пример с scale родителя 2 и ребёнка 0.5, x=20, y=−10 у ребёнка. Рабочий проект удалять не нужно. После установки отмечайте каждый пункт **PASS / FAIL / NOT TESTED**. Измерения ниже в единицах UIParent. Введите `/wuis layout ui-12` со своим ID объекта. Сравните rect и actual в порядке left, bottom, width, height.

1. Проверьте `/wuis` (0.12.0), `/wuis core` (готов, схема 7). Сверьте со скриншотом положения, размеры, ID, порядок, клавиши, панели. В примере позиция ребёнка станет (10,−5), обе оси scale 0.5. Внешний вид при том же окне должен сохраниться.
2. Вне боя откройте `/wuis edit`, «+ Сцена», имя Layout, «Имя • ОК», «Загрузить», «+ Объект». Назовите корень A. Раскройте Transform. Проверьте 64×64, Position (0,0), оба Anchor и Pivot (0.5,0.5), Scale (1,1). Добавьте Texture. Задайте Width 200, Height 100. Сравните Scale (1,1), (2,2), (2,0.5) через «Применить». Ожидаются 200×100, 400×200 и 400×50 вокруг одного центра. Верните (1,1).
3. Выберите A, создайте ребёнка B 40×30 с Position (10,0). При центральных привязках левый край относительно A равен 90. Увеличьте A до 400×200, ожидайте 190. Задайте B оба Anchor и Pivot (0,0), Position (10,10). При возврате A к 200×100 левый и нижний отступы остаются 10. Повторите с (1,1) и Position (−10,−10) для правого и верхнего краёв.
4. На B нажмите Stretch X. Задайте Pivot (0.5,0.5), Position (0,0), Size Delta X −20, Height 30. Ожидается 180×30. Для Stretch Y задайте Width 40 и Size Delta Y −20, ожидается 40×80. Для Stretch XY с обеими дельтами −20 ожидается 180×80, после изменения A до 400×200 — 380×180. При A 10×10 размер B станет 1×1. Верните A к 200×100, проверьте восстановление 180×80.
5. Задайте A Scale (2,0.5). Для B поставьте оба Anchor и Pivot (0,0), Position (10,20), обе Size Delta (40,30), Scale (1,1) одним применением. Ожидается 80×15 со смещением (20,10) от левого нижнего угла A. При Scale B (0.5,2) ожидается 40×30 с тем же смещением. Создайте под B объект C 16×16 с Scale (1.5,0.75), ожидается 24×12. Сдвиньте A вправо на 20, все три сместятся на 20. Измените только Width A, размеры B и C сохранятся.
6. На B сравните масштабирование с Pivot (0,0) и (0.5,0.5). Золотая точка остаётся неподвижной при правках Scale. Выберите TOPRIGHT, затем Stretch XY, примените каждый вариант. Прямоугольник сохраняется, зелёные точки показывают новые привязки. Попробуйте Anchor Min X больше Max X и нулевой Scale Y. Убедитесь в отказе и отмените черновик.
7. При неравных масштабах A и B задайте B Pivot (0.25,0.8). Переместите B мышью, затем тяните правую нижнюю ручку. Проверьте неподвижность верхнего левого угла, совпадение предпросмотра, рамки и клика. Повторите с Escape и со сменой размера окна во время жеста. Проверьте выбор C без графики и Shift + ЛКМ для Object ID в поле Text.
8. Добавьте на B Texture, Text, ProgressBar, Cooldown с известным spellId, Button и SecureAction. Назначьте на ЛКМ изученное заклинание и свободную клавишу через KeyBinding. В Play на подходящей цели проверьте физический клик внутри каждого края, отсутствие срабатывания снаружи, клавишу и свип. Сравните выравнивание текста, пропорции глифов, заполнение полосы и иконку. Учитывайте восстановление способности.
9. Перенесите C в A и обратно в Hierarchy, поменяйте порядок. Локальные поля сохраняются. Проверьте перемещение панелей, Shift Peek, Spell ID, Item ID и Object ID из дерева. После `/wuis resetui` проект остаётся прежним.
10. Войдите в естественный бой из Edit с незавершённым жестом. Проверьте закрытие инструментов, отказ повторного Edit и мутаций, отсутствие blocked action и taint. Если возможно, измените окно Chrome дважды. После боя ожидается геометрия последнего окна, восстановлены клавиши, режим Play.
11. Выполните `/reload`, затем отдельно перезапустите страницу. Сверьте ID, родство, значения всех полей, границы и действия. Измените размер окна и отдельно UI scale. Проверьте позиции корней, растяжение, совпадение клика и рамки.
12. Повторите 10 циклов Edit/Play, смены родителя, масштаба, drag, resize, выгрузки и загрузки тестовой сцены. Проверьте отсутствие дубликатов, лишних перехватов мыши, ошибок и спама. Выгрузите тестовую сцену.

При расхождении приложите ID, значения полей вдоль цепочки, viewport и UI scale, вывод команды, ожидаемые границы и скриншот. WebPolls.lua записывайте отдельно, источник неизвестен. [Математика и ограничения Layout](docs/layout-system.md).

## Игровая приёмка STEP 04.2

Оператор принял STEP 04 (21/21) и 0.4.2 (17/17 PASS). Первоначальный FAIL Object ID в 0.4.1 исправлен и подтверждён в 0.4.2. Серия закрыта. Ниже сохранены сценарии регрессии для текущей версии.

1. После импорта проверьте `/wuis` (0.12.0), `/wuis core` (схема 7), старые сцены, ID и настройки. Проверьте `/wuis edit`, `/wuis play`, снова Edit. Нажмите «+ Сцена», задайте имя UX, «Имя • ОК», «Загрузить». Через «+ Объект» создайте A и под ним B. Разведите рамки. Запишите ID и Transform.
2. Потяните ЛКМ заголовки «Иерархия», «Инспектор» и область WUIS. Измените размеры боковых окон за // справа внизу. Проверьте перекрытие, колесо, поля и сворачивание кнопками верхней панели. Откройте книгу и сумки. Перенесите B на прежнее место панели.
3. Измените размеры, сверните одну панель. Выполните `/reload`, затем отдельно перезапустите страницу. Каждый раз ожидается Play, после `/wuis edit` прежняя компоновка. Измените размер окна Chrome и масштаб UI. Проверьте доступность заголовков и «Выйти из Edit».
4. Перекройте и сверните панели. Выполните **`/wuis resetui`**, затем проверьте «Сбросить расположение» и команду из Play. Сброс отменяет черновики в Edit, разворачивает панели и возвращает исходную геометрию. Из Play редактор не открывается. После перезапуска сверьте сцены, ID, компоненты, позиции, привязки.
5. На A добавьте «+ Компонент» → Text. Сначала без каретки нажмите Shift. Панели остаются. В поле введите «До цели после», выделите «цели». Уведите мышь из дерева, удержите Shift. Панели исчезают (Peek). Отпустите без клика, проверьте выделение. Повторите с Escape, затем заново зажмите Shift.
6. Откройте книгу **до установки каретки** или кнопкой микроменю уже при удержании Shift. В поле spellId компонента Cooldown выделите значение. При Peek нажмите ЛКМ на подсвеченной иконке изученного заклинания. Отпустите Shift, сверьте число для двух рангов по диагностике ниже.
7. Повторите с заклинанием и предметом на штатной панели действий. Проверьте пустой слот и макрос. При отказе ожидается пояснение, текст прежний. Если подсветки нет, не нажимайте на игровую кнопку, запишите проблему.
8. Откройте сумку до фокуса либо при Peek. Выберите предмет в подсвеченном слоте. Сверьте Item ID. Для всех штатных источников проверьте отсутствие применения, захвата курсором и ссылки в чате. Проверьте иконку, перекрывающую рамку B.
9. В поле Text объекта A наведите мышь на **название B до нажатия Shift**. Дерево остаётся до отпускания. С Shift нажмите ЛКМ по B. Отпустите, выведите курсор из дерева, снова удержите Shift и нажмите на рамку B. Оба раза нужен ID B, даже для иконки заклинания. Выбор A сохраняется, перенос не начинается.
10. Повторите в середине русской строки, с выделением, в числе и многострочном поле macro без применения макроса. Проверьте повторные клики, каретку и фокус после отпускания. «Применить» принимает валидное значение, Object ID в числе отклоняется. Escape в форме отменяет черновик.
11. Перенесите B в корень сцены, перед A и внутрь A. На пустом объекте добавьте KeyBinding. Ожидается SecureAction перед ним с пустыми действиями. Настройте известное заклинание и свободную клавишу. Проверьте физический клик и клавишу в Play, паузу в Edit и Peek. В Play проверьте обычные Shift-клики книги, панели и сумок.
12. При естественном начале боя в Peek проверьте закрытие инструментов, отмену и отказ `/wuis edit`. Выполните `/wuis resetui`. Редактор остаётся закрытым, клавиши проекта восстанавливаются после боя. Запишите taint и blocked action при появлении.
13. После `/reload` и отдельного перезапуска проверьте порядок, parentId, ID, свойства и привязки. Повторите десять циклов Edit, перемещение, Peek, вставка, выход. Проверьте ошибки, дубликаты и зависание. WebPolls.lua записывайте отдельно, причина неизвестна.

### Диагностика выбора

Перед воспроизведением включите `/wuis pick debug on`, после него `/wuis pick debug off`. По умолчанию выключено. Пришлите поле, источник, шаги, состояние Shift, подсветку, строки WUIS pick с номером слота и ID, ошибки и по возможности снимок. В журнал не выводится текст макроса. Ручной ввод ID не подтверждает выбор мышью.

### Диагностика книги

Вне Edit откройте нужную страницу. Для верхней левой иконки выполните в чате `/run local b=SpellButton1 local s=SpellBook_GetSpellID(b:GetID()) local l=GetSpellLink(s,SpellBookFrame.bookType) print(s,l and l:match("Hspell:(%d+)"),l)`. Для правой верхней замените 1 на 2, далее номера идут парами по строкам. Первое число — слот, второе — ожидаемый ID. Повторите на той же странице и с тем же показом рангов в Edit. При сбое запишите вкладку, страницу, ранг, номер кнопки, результат команды или ошибку, состояние каретки, подсветки и строки статуса. Ручной ввод не засчитывается за PASS.

## Ручная приёмка

Регрессия STEP 03. Оператор принял 0.3.0 с результатом 21/21 PASS без замечаний.

1. После установки проверьте `/wuis` (0.12.0), `/wuis core` (готов, схема 7), `/wuis components` (тринадцать типов). Сверьте прежнюю геометрию и активность сохранённых сцен. Без создания демо новых элементов нет.
2. Дважды введите `/wuis demo create`, затем `/wuis demo status`. Одна новая сцена BuiltInDemo, enabled=false, loaded=false, value=60/100, key=-. Запишите ID сцены, объектов и компонентов. Знак + означает фактическую активность, знак − или дефис означает отсутствие активности.
3. Дважды выполните `/wuis demo load`. Справа от центра одна панель с заголовком, полосой 60%, русской подписью, обычной кнопкой и иконкой выстрела. Панели игры сохранены. В status ожидаются x=245, y=80 и активные экземпляры. При единственной Main до теста счётчики core теперь 2/2, 4/4 и 15/15.
4. Введите `/wuis demo value 25`, затем `/wuis demo value 101`. Полоса сократится до четверти и останется такой после отказа. Нажмите ЛКМ и ПКМ по обычной кнопке. По одному сообщению LeftButton и RightButton, без применения способностей.
5. Охотником на подходящих противниках проверьте иконку справа. ЛКМ выполняет Чародейский выстрел, ПКМ и Shift+ЛКМ накладывают метку. Проверьте вне боя и в бою. После выстрела виден ход перезарядки до завершения, включая возможную общую перезарядку. При необходимости выходите из боя между проверками.
6. В бою введите по очереди `/wuis demo create`, `/wuis demo load`, `/wuis demo unload`, `/wuis demo remove`, `/wuis demo value 60`, `/wuis demo binding F8`. Каждый раз ожидается Combat Lockdown. Status, core и components читаются, значения и действия прежние.
7. Вне боя убедитесь в настройках игры, что F8 свободна, или замените её на другую свободную клавишу. Выполните `/wuis demo binding F8`. Ожидается bound=true. Физически нажмите F8 на подходящей цели. Затем попробуйте `/wuis demo binding W`, если W занята движением. Ожидается отказ с причиной, движение и F8 сохранены.
8. Введите `/reload`, затем отдельно перезапустите страницу и войдите снова. После каждого запуска сравните `/wuis demo status` с записями. ID, положение, 25/100, enabled=true, loaded=true, key=F8, bound=true сохраняются. Убедитесь в отсутствии автодействий и дубликатов, повторите обычный клик и физическую проверку F8.
9. Вне боя выполните `/wuis demo unload`. Панель исчезает, F8 свободна. Перезапустите страницу. В status ожидаются оба флага false, key=F8 и bound=false. Выполните `/wuis demo load`, проверьте восстановление клавиши. Введите `/wuis demo binding` без аргумента, убедитесь в key=-, bound=false и отсутствии действия по F8.
10. Вне боя отдельно выполните `/wuis demo macro` и нажмите ЛКМ на иконке. В чате ожидается WUIS macro OK. Для предмета используйте `/wuis demo item 6948` только если есть камень возвращения и вы готовы к перемещению. Допустим другой известный ID доступного предмета. Иконка и таймер остаются от выстрела. Само назначение ничего не использует. Нажмите ЛКМ только при осознанном согласии на эффект. Верните выстрел через `/wuis demo spell`. Отмечайте непроверенные сценарии NOT TESTED.
11. Введите `/wuis demo remove`, затем `/reload`, `/wuis demo create`, `/wuis demo status`. ID новые, значение 60, клавиша пустая, сцена выключена. Повторите remove и /reload. Остаётся исходный UI. Проверьте отсутствие новых Lua-ошибок, taint, blocked action и спама. При повторении WebPolls.lua запишите отдельно текст и момент появления.

### Регрессия smoke STEP 02

Счётчики ниже приведены для одной пустой Main без демо.

1. Вне боя выполните `/wuis core`. Ожидаются «готов», схема 7, сцены 1/1, объекты и компоненты 0/0. Слева число активных, справа общее количество.
2. Дважды выполните `/wuis smoke create`, затем `/wuis smoke status`. Запишите ID `wuis-smoke`, `wuis-probe`, `wuis-position`, значение x=137 и enabled=false, active=false. В core ожидаются сцены 1/2.
3. Дважды выполните `/wuis smoke load`. В core ожидаются 2/2, 1/1, 1/1. В status оба флага true. Дополнительной графики нет.
4. Выполните `/reload`, затем отдельно перезапустите страницу и войдите снова. После каждого запуска сравните `/wuis smoke status` и `/wuis core` с шагом 3, включая ID и x.
5. В бою проверьте чтение core и status. Попробуйте `/wuis smoke unload`, `/wuis smoke remove`, `/wuis smoke create` и `/wuis smoke load`. Каждый раз ожидается Combat Lockdown. После боя состояние должно остаться прежним.
6. Вне боя дважды выполните `/wuis smoke unload`. Сцены 1/2, объекты и компоненты 0/1. Проверьте оба false и x=137 после `/reload` и перезапуска страницы. Повторите load и проверьте шаг 3.
7. Выполните `/wuis smoke remove` и `/reload`. Ожидаются «Smoke отсутствует» в status и исходные счётчики. Проверьте отсутствие дубликатов, спама и новых ошибок. Если повторится WebPolls.lua, запишите текст, счётчик и момент появления отдельно.

## Особенности клиента

Оператор подтвердил работу UnitDebuff по индексам 1–40, выбора макроса в PreClick вне боя и условия [combat]. В клиенте GetSpellTexture(3044) не сработал. Используем первое и третье значения GetSpellInfo(1130) и GetSpellInfo(3044) для локализованных имён и текстур. Резервная иконка — INV_Misc_QuestionMark.

Проверки отдельной кнопки относятся к истории STEP 01. В 0.12.0 для проверки защищённых действий используйте пользовательский SecureAction или явный BuiltInDemo. После входа в бою инициализация ждёт выхода из Combat Lockdown.

## Сборка и проверки

Из корня проекта выполните команды с Lua и luac версии 5.1 и Python 3. Для одной сборки достаточно команды Python со scripts/build.py.

```sh
luac -p addon/WoWUIStudio/*.lua tests/*.lua
lua tests/runtime.lua
lua tests/core.lua
lua tests/components.lua
lua tests/editor.lua
lua tests/layout.lua
lua tests/data.lua
lua tests/graph.lua
lua tests/groups.lua
lua tests/manual.lua
lua tests/sharing.lua
lua tests/scenes.lua
lua tests/statistics.lua copy
lua tests/statistics.lua groups
lua tests/statistics.lua pets
lua tests/state.lua
lua tests/events.lua
lua tests/views.lua
lua tests/events.lua views
lua tests/delete.lua
lua tests/dialogs.lua
lua tests/ui.lua
lua tests/chat.lua
lua tests/current.lua
lua tests/report.lua
lua tests/shapes.lua
lua tests/signals.lua
lua tests/statistics.lua
lua tests/opacity.lua
python3 scripts/build.py
python3 tests/archive.py
shasum -a 256 artifacts/WoWUIStudio-0.12.0.zip
```

В artifacts/ создаётся один полный ZIP с TGA. Локальные тесты используют имитацию WoW API. Отчёты этапов находятся в `report/`. Перед коммитом выполните все команды по порядку.

При наличии прежнего ZIP дополнительно проверьте переход с 0.10.0, 0.11.0, 0.11.1b и 0.11.2. Команды используют временную папку и mock.

```sh
old=$(mktemp -d)
unzip -q artifacts/history/WoWUIStudio-0.10.0.zip -d "$old"
lua tests/upgrade.lua "$old/WoWUIStudio"
unzip -q artifacts/history/WoWUIStudio-0.11.0.zip -d "$old/11a"
lua tests/upgrade.lua "$old/11a/WoWUIStudio" 0.11.0
unzip -q artifacts/history/WoWUIStudio-0.11.1b.zip -d "$old/11b"
lua tests/upgrade.lua "$old/11b/WoWUIStudio" 0.11.1b
unzip -q artifacts/history/WoWUIStudio-0.11.2.zip -d "$old/11c"
lua tests/upgrade.lua "$old/11c/WoWUIStudio" 0.11.2
lua tests/statistics.lua manual > "$old/tables.md"
python3 -c 'from pathlib import Path as P; import sys; assert P("docs/combat-statistics.md").read_text().endswith(P(sys.argv[1]).read_text())' "$old/tables.md"
```

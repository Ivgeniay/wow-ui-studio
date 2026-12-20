# Combat Statistics · 0.12.0

## Учёт урона питомца

В новой сцене удар игрока A на 100 и два удара его обычного питомца P на 40 и 10 дают 150 у A. Если первым атаковал P, при доступном имени игрока сразу появится его имя. Рейтинг, максимум полосы и новый отчёт используют одну сумму. Открытый предпросмотр остаётся снимком. Зачёт требует сообщения журнала и [подтверждения владельца](game-events.md). По цели, классу и имени связь не устанавливается. Нет гарантии для призывов, ловушек, тотемов и недоступных участников.

**Сохранить настроенную таблицу.** Сделайте резервную копию данных. Вне боя в Edit выберите строку сцены → «Учёт урона питомца». Сверьте ID и имя графа, On.Damage, исходные и новые выходы, ID узлов и входы. Прокрутите список до «Применить 8 замен» или нажмите «Отмена». До подтверждения действует прежняя схема. Сохраняются существующие ID проводов, оформление, переменные, местоположение, псевдоним, группы, настройки топа и чата. Прошлые события не пересчитываются. «Credit уже подключён» означает, что повторять операцию не нужно.

Обновление ищет один назначенный On.Damage, цепочку проверок, чтение и запись одной карты, накопление Damage и выбор Guid и Name. Порядок нод, название графа и наличие манифеста значения не имеют. Изменённые поля, лишний провод события, несколько назначений, общий граф или ошибка компиляции могут потребовать ручной проверки. Для общего графа сначала [экспортируйте и импортируйте отдельную копию](scene-sharing.md). У новой копии другие ID и нет псевдонима. Обновление не даёт ей доверия и не загружает её.

**Подключить вручную.** В Edit откройте Session → Events → Behavior → «Открыть граф». Выберите On.Damage. Наведите мышь для полного названия порта. Перетащите ЛКМ новый выход справа на соответствующий занятый вход слева. Ниже номера только для эталонной таблицы.

| Старый выход | Новый выход | Куда |
|---|---|---|
| SourceIsGroupMemberAvailable | CreditIsGroupMemberAvailable | первый Branch.condition (6) |
| SourceIsGroupMember | CreditIsGroupMember | второй Branch.condition (7) |
| SourceGuid | CreditGuid | Map.Get.key (13), Select.String.no при отсутствии записи (20), Record.WithField(Guid).value (24), Map.Upsert.key (27) |
| SourceNameAvailable | CreditNameAvailable | Select.String.condition (19) |
| SourceName | CreditName | Select.String.yes (19) |

Проверьте все восемь входов до Play. Не смешивайте ключи чтения и записи. Сохраните проверки AmountAvailable и Amount > 0, прежнюю ветку имени и единственный Exec к Upsert. Для прямого урона игроков используйте исходную колонку целиком. В новом графе 121 узел из 128. При смене питомца вопрос об очистке не нужен. При выходе участника отклоните очистку, если хотите сохранить историю.

## Заголовки

В новых сценах заголовки идут без декоративного префикса. В старой сцене выберите Combat Statistics в Иерархии → «Заголовки • предварительный просмотр». Сверьте ID графов и надписи. «Исправить заголовки» меняет только подтверждённые константы. При повторном открытии уже исправленные строки исчезнут из списка. «Отмена» оставляет данные как есть.

Если подходящих строк нет, откройте Session → View 1, View 2 или View 3 → Behavior → «Открыть граф». Найдите String, подключённый к value узла Set.Text.text для Panel 1, 2 или 3 → Heading.Text. В исходной схеме это узлы 13 и 14. Уберите только префикс перед нужным названием, нажмите «ОК». Проверьте в Play. Сцену пересоздавать не нужно.

Готовый пример создают в Edit командой `/wuis statsdemo create`. Ниже описана самостоятельная сборка. Начинайте в проекте со свободным именем PlayerStatistics. Если пример уже создан, используйте его тип или выберите другое имя типа во всех сигнатурах.

## Сцена и данные

Вне боя откройте `/wuis edit`, нажмите «+ Сцена», задайте имя Combat Statistics, «Имя • ОК», «Загрузить». Выберите сцену → Scene Variables → Types. Введите PlayerStatistics и нажмите «+ Record». Добавьте по одному полю кнопкой «+ Поле». Для первых двух в «Тип • Number» выберите String.

| Поля | Тип | Default |
|---|---|---|
| Guid, Name | String | пустая строка |
| Damage, Healing, ResurrectionOffers | Number | 0 |

Откройте Scene Variables, создайте каждое объявление через «+ Variable». После добавления переменной форму заполняют заново.

| Имя | Тип | Начало |
|---|---|---|
| Statistics | `Map<String, PlayerStatistics>` | пусто |
| Tab | Number | 0 |
| Incomplete, MissingHeal | Boolean | false |
| Rows1, Rows2, Rows3 | `List<PlayerStatistics>` | пусто |

## Панель

Выбирайте родителя и нажимайте «+ Объект». Для корня выберите сцену. В «+ Transform» оставьте центральные anchors и pivot, Scale 1, задайте Position X/Y и Width/Height по таблице, нажмите «Применить». Размеры и позиции локальные. Затем используйте «+ Компонент». Подтверждайте каждую форму. Порядок детей можно повторить по таблице.

| Родитель | Имя | X, Y | Размер | Компоненты |
|---|---|---|---|---|
| Сцена | Session | 0, 0 | 410×336 | Shape Auto, Rounded Rectangle, radius 20, stroke 3, цвет рамки (0.25,0.65,0.76,1), фон (0.025,0.055,0.1,0.96) |
| Session | Статистика сессии | 0, 146 | 370×24 | Text с именем объекта |
| Session | Урон, Лечение, Воскрешения | −130, 0, 130 соответственно по X, Y 116 | 124×26 | Каждая кнопка получает Shape radius 6, Text с именем объекта и Button |
| Session | Отчёт, Очистить | −98 и 98, Y −141 | 184×26 | Те же три компонента |
| Session | Panel 1, Panel 2, Panel 3 | 0, 4 | 380×180 | Только Transform. В Play видна выбранная панель |
| Каждая Panel | Heading | 0, 84 | 375×24 | Text пустой, заголовок задаёт Start |
| Каждая Panel | Пусто | 0, 0 | 360×26 | Text «По этой метрике ещё нет событий» |
| Каждая Panel | List | 0, −9 | 380×154 | CollectionView по инструкции ниже |
| Session | Edit • сбор приостановлен | 0, −105 | 380×24 | Text с именем объекта |
| Session | View 1, View 2, View 3, Status, Events | 0, 0 | 8×8 | По одному Behavior на объект |

Цвет кнопок (0.08,0.24,0.34,1), активной вкладки (0.04,0.52,0.56,1). В Edit панели накладываются друг на друга, выбирайте List в Иерархии. Защищённые действия не нужны.

## Строки

Повторите сборку для трёх метрик. Создайте на уровне сцены Bar 380×26 с горизонтальным ProgressBar, min 0, max 100, value 60, fillColor (0.08,0.43,0.58,0.9). Его дети с Text имеют Y 0 и высоту 24. Создайте Rank с X −166 и шириной 40, Name с X −46 и шириной 182, Value с X 117 и шириной 130. Установите соответственно RIGHT, LEFT, RIGHT.

Bar → «Создать шаблон из ветки» → введите название → «Тип → создать» → PlayerStatistics. В «+ Text» каждого ребёнка выберите «Данные / text» → «text • Статическое». Для Rank задайте Index, для Name задайте Item.Name, для Value задайте Item с полем метрики. Точность 0. В «+ ProgressBar» задайте value из Item, max из FirstItem с тем же полем. «Просмотр ×3», затем «Сохранить шаблон». Удалите исходный Bar через план. Примените параметры List в Inspector.

| Панель | Шаблон и граф View / … | Поле | Scene List |
|---|---|---|---|
| Panel 1 | Урон | Damage | Rows1 |
| Panel 2 | Лечение | Healing | Rows2 |
| Panel 3 | Предложения воскрешения | ResurrectionOffers | Rows3 |

Для каждого CollectionView выберите соответствующие шаблон и Scene List, ключ Guid, Vertical, Stretch, Scroll, размер 26, интервал 2, нижний отступ 16 для счётчика, остальные 0. Высота 154 вмещает пять строк, 98 вмещает три. В контексте строки Key равен GUID, Count включает невидимые элементы, Index начинается с единицы. FirstItem указывает на лидера при любой прокрутке.

## Как читать таблицы соединений

У View 1–3, Status и Events откройте «+ Behavior» → введите соответствующее имя графа → «Создать и назначить». В Events дополнительно откройте «Граф» → Types / Variables → Instance Variables и создайте Report типа `List<String>` с пустым default. Назначайте граф сбора только одному Behavior.

ПКМ на пустом холсте → ключ узла → «Поиск». Выбирайте указанную сигнатуру, поле и переменную из каталога. Для target откройте «Цель», выберите компонент нужного объекта, сверяя ID в Иерархии. В таблице путь заканчивается типом компонента. Номера локальны для каждой таблицы и служат для сборки. Сначала расставьте узлы, затем перетяните каждый выход на указанный вход. Один выход данных можно вести к нескольким входам. Например, 5.CreditGuid → 13.key в Events соединяет On.Damage и Map.Get. Порты Exec тоже перечислены.

Подтверждайте числа, строки и RGBA кнопкой «ОК» рядом с полем. Кавычки в таблицах обозначают границы строк, сохраняйте пробелы внутри них. Перечисления и Boolean меняются кликом. У FilterByField переключите op с = на >. У SortByField включите descending. Подключённый провод заменяет литерал соответствующего входа. Убедитесь в статусе Ready каждого графа, закройте редактор и выполните `/wuis play`.

## Что проверять и изменять

- Session / Events + Report использует [общий журнал](game-events.md). Damage суммирует положительный Amount без вычитания overkill. Heal принимает EffectiveAmount, адаптер уже вычел overhealing. Полностью избыточное лечение даёт ноль. Неизвестный EffectiveAmount отмечается отдельно. SPELL_RESURRECT показывает предложение, принятие неизвестно.
- Проверяется принадлежность GUID при приёме, включая одиночного игрока. Для урона ключом служит CreditGuid. Для лечения и предложений воскрешения остаётся SourceGuid участника. Map.Get при found=false возвращает defaults записи. Record.WithField обновляет GUID, имя и одну сумму. Без имени виден GUID или предыдущее имя. При следующем вкладе с именем строка обновится. Два совпавших события засчитываются дважды.
- View / … реагирует на Start и изменения Statistics. Map.Values даёт порядок ключей, стабильная сортировка сохраняет его при равных суммах. Фильтр > 0 исключает нулевого лидера. Вкладки получают данные и в скрытом состоянии. Click выбирает Tab и сбрасывает только нужную прокрутку. События журнала не объединяются.
- On.GroupChanged реагирует на замену состава, countChanged открывает вопрос только при изменении числа. Один key confirm объединяет запросы. До подтверждения сбор продолжается. On.DialogResult в той же FIFO-очереди отделяет старые события от новых. Esc и отказ оставляют суммы. Chat.Cancel закрывает просмотр текущего Behavior при сбросе и смене состава или доступности.
- Session / Status показывает паузу в Edit, «Состав?» при недоступном списке и неполноту при потере очереди, пропуске неизвестной принадлежности, неизвестном лечении или отказе добавить 513-й GUID. Сброс очищает флаги сессии. Исторический счётчик drops у Behavior остаётся до выгрузки. Ошибочные обязательные поля, отклонённые адаптером до графа, видны отдельно в rejected. Клиент может не получить удалённые события вообще.
- Для топ-3 выберите Events → Behavior → «Открыть граф» → «Граф» → List.Take, введите count 3 и нажмите «ОК». По умолчанию 5. Отчёт сортируется по текущей метрике на Click независимо от прокрутки. В новой сцене Chat.PreviewList использует CURRENT. Для существующей сцены откройте Session → Events → Behavior → «Открыть граф» → Chat.PreviewList → channel. Выберите CURRENT, LOCAL, PARTY вне рейда либо RAID в рейде. Для переноса используйте [экспорт сцены](scene-sharing.md). Для пустого списка остаётся локальное сообщение. Отправка каждой страницы до 240 байт требует физического нажатия «Отправить». [Ограничения чата](dialogs-chat.md).
- Если событие есть, а строки нет, сверьте Play, загрузку, `/wuis graphs` и `/wuis graphs ID_Behavior`. Найдите Events, проверьте parsed, rejected, membership?, Damage, petMatched, CreditIsGroupMemberAvailable, положительность и Statistics. Затем проверьте Rows1–3 у View, текущий Tab, ключ и `/wuis views`. При конфликте владельца снимите вторую запись поля. Для графики используйте `/wuis shapes`. Повторный запуск в Play сохраняет совместимые значения. Выгрузка и /reload начинают новую сессию.

## Пять графов

Таблицы получены из сохранённых документов командой `lua tests/statistics.lua manual`.


### View / Лечение

| № | Узел | Параметры | Выход → вход |
|---|---|---|---|
| 1 | Number | value = 1 | 1.value → 2.value<br>1.value → 6.b |
| 2 | Variable.Set | var = Tab | 2.next → 4.enter |
| 3 | Click | target = Session/Лечение.Button | 3.exec → 2.enter |
| 4 | UI.ScrollTo | target = Session/Panel 2/List.CollectionView<br>value = 1 |  |
| 5 | Variable.Get | var = Tab | 5.value → 6.a |
| 6 | Equal.Number |  | 6.value → 7.value<br>6.value → 10.value |
| 7 | UI.Visible | target = Session/Panel 2.Transform<br>value = true | 7.next → 11.enter |
| 8 | Start |  | 8.exec → 7.enter |
| 9 | Variable.Changed | var = Tab | 9.exec → 7.enter |
| 10 | BooleanColor | no = 0.08, 0.24, 0.34, 1<br>yes = 0.04, 0.52, 0.56, 1 | 10.value → 11.value |
| 11 | Set.Shape.fillColor | target = Session/Лечение.Shape |  |
| 12 | Start |  | 12.exec → 14.enter |
| 13 | String | value = «Лечение» | 13.value → 14.value |
| 14 | Set.Text.text | target = Session/Panel 2/Heading.Text |  |
| 15 | Variable.Get | var = Statistics | 15.value → 16.source |
| 16 | Map.Values | kind = `Map<String, PlayerStatistics>` | 16.value → 17.source |
| 17 | List.FilterByField | field = Healing<br>kind = `List<PlayerStatistics>`<br>op = «>» | 17.value → 19.source |
| 18 | Number | value = 0 | 18.value → 17.compare |
| 19 | List.SortByField | descending = true<br>field = Healing<br>kind = `List<PlayerStatistics>` | 19.value → 20.value |
| 20 | Variable.Set | var = Rows2 | 20.next → 25.enter |
| 21 | Start |  | 21.exec → 20.enter |
| 22 | Variable.Changed | var = Statistics | 22.exec → 20.enter |
| 23 | Variable.Get | var = Rows2 | 23.value → 24.source |
| 24 | List.IsEmpty | kind = `List<PlayerStatistics>` | 24.value → 25.value |
| 25 | UI.Visible | target = Session/Panel 2/Пусто.Transform<br>value = true |  |

### View / Предложения воскрешения

| № | Узел | Параметры | Выход → вход |
|---|---|---|---|
| 1 | Number | value = 2 | 1.value → 2.value<br>1.value → 6.b |
| 2 | Variable.Set | var = Tab | 2.next → 4.enter |
| 3 | Click | target = Session/Воскрешения.Button | 3.exec → 2.enter |
| 4 | UI.ScrollTo | target = Session/Panel 3/List.CollectionView<br>value = 1 |  |
| 5 | Variable.Get | var = Tab | 5.value → 6.a |
| 6 | Equal.Number |  | 6.value → 7.value<br>6.value → 10.value |
| 7 | UI.Visible | target = Session/Panel 3.Transform<br>value = true | 7.next → 11.enter |
| 8 | Start |  | 8.exec → 7.enter |
| 9 | Variable.Changed | var = Tab | 9.exec → 7.enter |
| 10 | BooleanColor | no = 0.08, 0.24, 0.34, 1<br>yes = 0.04, 0.52, 0.56, 1 | 10.value → 11.value |
| 11 | Set.Shape.fillColor | target = Session/Воскрешения.Shape |  |
| 12 | Start |  | 12.exec → 14.enter |
| 13 | String | value = «Предложения воскрешения» | 13.value → 14.value |
| 14 | Set.Text.text | target = Session/Panel 3/Heading.Text |  |
| 15 | Variable.Get | var = Statistics | 15.value → 16.source |
| 16 | Map.Values | kind = `Map<String, PlayerStatistics>` | 16.value → 17.source |
| 17 | List.FilterByField | field = ResurrectionOffers<br>kind = `List<PlayerStatistics>`<br>op = «>» | 17.value → 19.source |
| 18 | Number | value = 0 | 18.value → 17.compare |
| 19 | List.SortByField | descending = true<br>field = ResurrectionOffers<br>kind = `List<PlayerStatistics>` | 19.value → 20.value |
| 20 | Variable.Set | var = Rows3 | 20.next → 25.enter |
| 21 | Start |  | 21.exec → 20.enter |
| 22 | Variable.Changed | var = Statistics | 22.exec → 20.enter |
| 23 | Variable.Get | var = Rows3 | 23.value → 24.source |
| 24 | List.IsEmpty | kind = `List<PlayerStatistics>` | 24.value → 25.value |
| 25 | UI.Visible | target = Session/Panel 3/Пусто.Transform<br>value = true |  |

### Session / Status

| № | Узел | Параметры | Выход → вход |
|---|---|---|---|
| 1 | Group.Count |  | 1.available → 2.condition |
| 2 | Select.String |  | 2.value → 12.a |
| 3 | String | value = «» | 3.value → 2.yes<br>3.value → 7.no<br>3.value → 10.no |
| 4 | String | value = «Состав? » | 4.value → 2.no |
| 5 | Variable.Get | var = Incomplete | 5.value → 7.condition |
| 6 | String | value = «Неполные данные» | 6.value → 7.yes |
| 7 | Select.String |  | 7.value → 11.a |
| 8 | Variable.Get | var = MissingHeal | 8.value → 10.condition |
| 9 | String | value = « • лечение недоступно» | 9.value → 10.yes |
| 10 | Select.String |  | 10.value → 11.b |
| 11 | String.Concat |  | 11.value → 12.b |
| 12 | String.Concat |  | 12.value → 13.value |
| 13 | Set.Text.text | target = Session/Edit • сбор приостановлен.Text |  |
| 14 | Start |  | 14.exec → 13.enter |
| 15 | Variable.Changed | var = Incomplete | 15.exec → 13.enter |
| 16 | Variable.Changed | var = MissingHeal | 16.exec → 13.enter |
| 17 | On.GroupAvailability |  | 17.exec → 13.enter |

### Session / Events + Report

| № | Узел | Параметры | Выход → вход |
|---|---|---|---|
| 1 | Boolean | value = true | 1.value → 2.value<br>1.value → 3.value |
| 2 | Variable.Set | var = Incomplete |  |
| 3 | Variable.Set | var = MissingHeal | 3.next → 2.enter |
| 4 | On.QueueLoss |  | 4.exec → 2.enter |
| 5 | On.Damage |  | 5.exec → 6.enter<br>5.CreditIsGroupMemberAvailable → 6.condition<br>5.CreditIsGroupMember → 7.condition<br>5.AmountAvailable → 8.condition<br>5.Amount → 9.a<br>5.CreditGuid → 13.key<br>5.CreditNameAvailable → 19.condition<br>5.CreditName → 19.yes<br>5.CreditGuid → 20.no<br>5.Amount → 22.b<br>5.CreditGuid → 24.value<br>5.CreditGuid → 27.key |
| 6 | Branch |  | 6.no → 2.enter<br>6.yes → 7.enter |
| 7 | Branch |  | 7.yes → 8.enter |
| 8 | Branch |  | 8.no → 2.enter<br>8.yes → 11.enter |
| 9 | Greater |  | 9.value → 11.condition |
| 10 | Number | value = 0 | 10.value → 9.b<br>10.value → 32.b<br>10.value → 78.b<br>10.value → 82.compare<br>10.value → 85.compare<br>10.value → 88.compare |
| 11 | Branch |  | 11.yes → 18.enter |
| 12 | Variable.Get | var = Statistics | 12.value → 13.source<br>12.value → 14.source<br>12.value → 34.source<br>12.value → 49.source<br>12.value → 81.source |
| 13 | Map.Get | kind = `Map<String, PlayerStatistics>` | 13.found → 17.a<br>13.found → 20.condition<br>13.value → 21.record<br>13.value → 23.record<br>13.value → 24.record |
| 14 | Map.Count | kind = `Map<String, PlayerStatistics>` | 14.value → 16.a |
| 15 | Number | value = 512 | 15.value → 16.b |
| 16 | Less |  | 16.value → 17.b<br>16.value → 35.b<br>16.value → 50.b |
| 17 | OR |  | 17.value → 18.condition |
| 18 | Branch |  | 18.no → 2.enter<br>18.yes → 27.enter |
| 19 | Select.String |  | 19.value → 25.value |
| 20 | Select.String |  | 20.value → 19.no |
| 21 | Record.GetField | field = Name<br>kind = `PlayerStatistics` | 21.value → 20.yes |
| 22 | Add |  | 22.value → 26.value |
| 23 | Record.GetField | field = Damage<br>kind = `PlayerStatistics` | 23.value → 22.a |
| 24 | Record.WithField | field = Guid<br>kind = `PlayerStatistics` | 24.value → 25.record |
| 25 | Record.WithField | field = Name<br>kind = `PlayerStatistics` | 25.value → 26.record |
| 26 | Record.WithField | field = Damage<br>kind = `PlayerStatistics` | 26.value → 27.value |
| 27 | Map.Upsert | var = Statistics |  |
| 28 | On.Heal |  | 28.exec → 29.enter<br>28.SourceIsGroupMemberAvailable → 29.condition<br>28.SourceIsGroupMember → 30.condition<br>28.EffectiveAmountAvailable → 31.condition<br>28.EffectiveAmount → 32.a<br>28.SourceGuid → 34.key<br>28.SourceNameAvailable → 37.condition<br>28.SourceName → 37.yes<br>28.SourceGuid → 38.no<br>28.EffectiveAmount → 40.b<br>28.SourceGuid → 42.value<br>28.SourceGuid → 45.key |
| 29 | Branch |  | 29.no → 2.enter<br>29.yes → 30.enter |
| 30 | Branch |  | 30.yes → 31.enter |
| 31 | Branch |  | 31.no → 3.enter<br>31.yes → 33.enter |
| 32 | Greater |  | 32.value → 33.condition |
| 33 | Branch |  | 33.yes → 36.enter |
| 34 | Map.Get | kind = `Map<String, PlayerStatistics>` | 34.found → 35.a<br>34.found → 38.condition<br>34.value → 39.record<br>34.value → 41.record<br>34.value → 42.record |
| 35 | OR |  | 35.value → 36.condition |
| 36 | Branch |  | 36.no → 2.enter<br>36.yes → 45.enter |
| 37 | Select.String |  | 37.value → 43.value |
| 38 | Select.String |  | 38.value → 37.no |
| 39 | Record.GetField | field = Name<br>kind = `PlayerStatistics` | 39.value → 38.yes |
| 40 | Add |  | 40.value → 44.value |
| 41 | Record.GetField | field = Healing<br>kind = `PlayerStatistics` | 41.value → 40.a |
| 42 | Record.WithField | field = Guid<br>kind = `PlayerStatistics` | 42.value → 43.record |
| 43 | Record.WithField | field = Name<br>kind = `PlayerStatistics` | 43.value → 44.record |
| 44 | Record.WithField | field = Healing<br>kind = `PlayerStatistics` | 44.value → 45.value |
| 45 | Map.Upsert | var = Statistics |  |
| 46 | On.ResurrectionOffer |  | 46.exec → 47.enter<br>46.SourceIsGroupMemberAvailable → 47.condition<br>46.SourceIsGroupMember → 48.condition<br>46.SourceGuid → 49.key<br>46.SourceNameAvailable → 52.condition<br>46.SourceName → 52.yes<br>46.SourceGuid → 53.no<br>46.SourceGuid → 58.value<br>46.SourceGuid → 61.key |
| 47 | Branch |  | 47.no → 2.enter<br>47.yes → 48.enter |
| 48 | Branch |  | 48.yes → 51.enter |
| 49 | Map.Get | kind = `Map<String, PlayerStatistics>` | 49.found → 50.a<br>49.found → 53.condition<br>49.value → 54.record<br>49.value → 56.record<br>49.value → 58.record |
| 50 | OR |  | 50.value → 51.condition |
| 51 | Branch |  | 51.no → 2.enter<br>51.yes → 61.enter |
| 52 | Select.String |  | 52.value → 59.value |
| 53 | Select.String |  | 53.value → 52.no |
| 54 | Record.GetField | field = Name<br>kind = `PlayerStatistics` | 54.value → 53.yes |
| 55 | Add |  | 55.value → 60.value |
| 56 | Record.GetField | field = ResurrectionOffers<br>kind = `PlayerStatistics` | 56.value → 55.a |
| 57 | Number | value = 1 | 57.value → 55.b<br>57.value → 79.b<br>57.value → 118.b |
| 58 | Record.WithField | field = Guid<br>kind = `PlayerStatistics` | 58.value → 59.record |
| 59 | Record.WithField | field = Name<br>kind = `PlayerStatistics` | 59.value → 60.record |
| 60 | Record.WithField | field = ResurrectionOffers<br>kind = `PlayerStatistics` | 60.value → 61.value |
| 61 | Map.Upsert | var = Statistics |  |
| 62 | On.GroupChanged |  | 62.exec → 63.enter<br>62.countChanged → 66.condition |
| 63 | Chat.Cancel |  | 63.next → 66.enter |
| 64 | On.GroupAvailability |  | 64.exec → 65.enter |
| 65 | Chat.Cancel |  |  |
| 66 | Branch |  | 66.yes → 67.enter |
| 67 | Dialog.Confirm | key = «confirm»<br>message = «Число участников изменилось. Очистить статистику?»<br>no = «Оставить»<br>title = «Очистить статистику?»<br>yes = «Очистить» |  |
| 68 | Click | target = Session/Очистить.Button | 68.exec → 69.enter |
| 69 | Dialog.Confirm | key = «confirm»<br>message = «Все три показателя будут сброшены.»<br>no = «Оставить»<br>title = «Очистить статистику?»<br>yes = «Очистить» |  |
| 70 | On.DialogResult | key = «confirm» | 70.exec → 71.enter<br>70.confirmed → 71.condition |
| 71 | Branch |  | 71.yes → 72.enter |
| 72 | Chat.Cancel |  | 72.next → 73.enter |
| 73 | List.Clear | var = Report | 73.next → 74.enter |
| 74 | Map.Clear | var = Statistics | 74.next → 75.enter |
| 75 | Variable.Reset | var = Incomplete | 75.next → 76.enter |
| 76 | Variable.Reset | var = MissingHeal |  |
| 77 | Variable.Get | var = Tab | 77.value → 78.a<br>77.value → 79.a |
| 78 | Equal.Number |  | 78.value → 91.condition<br>78.value → 101.condition<br>78.value → 109.condition |
| 79 | Equal.Number |  | 79.value → 90.condition<br>79.value → 100.condition<br>79.value → 108.condition |
| 80 | String | value = «Урон» | 80.value → 91.yes |
| 81 | Map.Values | kind = `Map<String, PlayerStatistics>` | 81.value → 82.source<br>81.value → 85.source<br>81.value → 88.source |
| 82 | List.FilterByField | field = Damage<br>kind = `List<PlayerStatistics>`<br>op = «>» | 82.value → 83.source |
| 83 | List.SortByField | descending = true<br>field = Damage<br>kind = `List<PlayerStatistics>` | 83.value → 101.yes |
| 84 | String | value = «Лечение» | 84.value → 90.yes |
| 85 | List.FilterByField | field = Healing<br>kind = `List<PlayerStatistics>`<br>op = «>» | 85.value → 86.source |
| 86 | List.SortByField | descending = true<br>field = Healing<br>kind = `List<PlayerStatistics>` | 86.value → 100.yes |
| 87 | String | value = «Предложения воскрешения» | 87.value → 90.no |
| 88 | List.FilterByField | field = ResurrectionOffers<br>kind = `List<PlayerStatistics>`<br>op = «>» | 88.value → 89.source |
| 89 | List.SortByField | descending = true<br>field = ResurrectionOffers<br>kind = `List<PlayerStatistics>` | 89.value → 100.no |
| 90 | Select.String |  | 90.value → 91.no |
| 91 | Select.String |  | 91.value → 96.a |
| 92 | Variable.Get | var = Incomplete | 92.value → 95.condition |
| 93 | String | value = « (неполные данные)» | 93.value → 95.yes |
| 94 | String | value = «» | 94.value → 95.no |
| 95 | Select.String |  | 95.value → 96.b |
| 96 | String.Concat |  | 96.value → 99.value |
| 97 | Click | target = Session/Отчёт.Button | 97.exec → 98.enter |
| 98 | List.Clear | var = Report | 98.next → 99.enter |
| 99 | List.Append | var = Report | 99.next → 103.enter |
| 100 | Flow.Select | kind = `List<PlayerStatistics>` | 100.value → 101.no |
| 101 | Flow.Select | kind = `List<PlayerStatistics>` | 101.value → 102.source |
| 102 | List.Take | count = 5<br>kind = `List<PlayerStatistics>` | 102.value → 103.source |
| 103 | List.ForEach | kind = `List<PlayerStatistics>` | 103.index → 104.value<br>103.item → 105.record<br>103.item → 106.record<br>103.item → 107.record<br>103.item → 111.record<br>103.body → 114.enter<br>103.done → 115.enter |
| 104 | NumberText | precision = 0<br>prefix = «»<br>suffix = «. » | 104.value → 112.a |
| 105 | Record.GetField | field = Damage<br>kind = `PlayerStatistics` | 105.value → 109.yes |
| 106 | Record.GetField | field = Healing<br>kind = `PlayerStatistics` | 106.value → 108.yes |
| 107 | Record.GetField | field = ResurrectionOffers<br>kind = `PlayerStatistics` | 107.value → 108.no |
| 108 | Select.Number |  | 108.value → 109.no |
| 109 | Select.Number |  | 109.value → 110.value |
| 110 | NumberText | precision = 0<br>prefix = « »<br>suffix = «» | 110.value → 113.b |
| 111 | Record.GetField | field = Name<br>kind = `PlayerStatistics` | 111.value → 112.b |
| 112 | String.Concat |  | 112.value → 113.a |
| 113 | String.Concat |  | 113.value → 114.value |
| 114 | List.Append | var = Report |  |
| 115 | Branch |  | 115.yes → 119.enter<br>115.no → 121.enter |
| 116 | Variable.Get | var = Report | 116.value → 117.source<br>116.value → 119.value |
| 117 | List.Count | kind = `List<String>` | 117.value → 118.a |
| 118 | Greater |  | 118.value → 115.condition |
| 119 | Chat.PreviewList | channel = «CURRENT» |  |
| 120 | String | value = «Нет данных» | 120.value → 121.value |
| 121 | Chat.Preview | channel = «LOCAL» |  |

### View / Урон

| № | Узел | Параметры | Выход → вход |
|---|---|---|---|
| 1 | Number | value = 0 | 1.value → 2.value<br>1.value → 6.b<br>1.value → 17.compare |
| 2 | Variable.Set | var = Tab | 2.next → 4.enter |
| 3 | Click | target = Session/Урон.Button | 3.exec → 2.enter |
| 4 | UI.ScrollTo | target = Session/Panel 1/List.CollectionView<br>value = 1 |  |
| 5 | Variable.Get | var = Tab | 5.value → 6.a |
| 6 | Equal.Number |  | 6.value → 7.value<br>6.value → 10.value |
| 7 | UI.Visible | target = Session/Panel 1.Transform<br>value = true | 7.next → 11.enter |
| 8 | Start |  | 8.exec → 7.enter |
| 9 | Variable.Changed | var = Tab | 9.exec → 7.enter |
| 10 | BooleanColor | no = 0.08, 0.24, 0.34, 1<br>yes = 0.04, 0.52, 0.56, 1 | 10.value → 11.value |
| 11 | Set.Shape.fillColor | target = Session/Урон.Shape |  |
| 12 | Start |  | 12.exec → 14.enter |
| 13 | String | value = «Урон» | 13.value → 14.value |
| 14 | Set.Text.text | target = Session/Panel 1/Heading.Text |  |
| 15 | Variable.Get | var = Statistics | 15.value → 16.source |
| 16 | Map.Values | kind = `Map<String, PlayerStatistics>` | 16.value → 17.source |
| 17 | List.FilterByField | field = Damage<br>kind = `List<PlayerStatistics>`<br>op = «>» | 17.value → 18.source |
| 18 | List.SortByField | descending = true<br>field = Damage<br>kind = `List<PlayerStatistics>` | 18.value → 19.value |
| 19 | Variable.Set | var = Rows1 | 19.next → 24.enter |
| 20 | Start |  | 20.exec → 19.enter |
| 21 | Variable.Changed | var = Statistics | 21.exec → 19.enter |
| 22 | Variable.Get | var = Rows1 | 22.value → 23.source |
| 23 | List.IsEmpty | kind = `List<PlayerStatistics>` | 23.value → 24.value |
| 24 | UI.Visible | target = Session/Panel 1/Пусто.Transform<br>value = true |  |

local w=WoWUIStudio
local H,E,G,S=w.Help,w.Editor,w.Graph,w.State
local pages,order={},{}
H.pages,H.order=pages,order
local function article(section,id,title,...)
    local p={id=id,title=title,section=section,blocks={...}}
    pages[id]=p
    order[#order+1]=p
end
local function link(id) return {link=id} end
local function diagram(v) return {diagram=v} end
article("Начало работы","home","Своя панель здоровья",
    "Версия 0.12.0 • Вне боя введите /wuis edit. Нажмите + Сцена, введите Здоровье → Имя • ОК → Загрузить. Выберите сцену в дереве → + Объект. В Transform задайте размер 240 x 30 и примените.",
    "Нажмите + Компонент → ProgressBar. Укажите min 0, max 100. У value нажмите + Связь, выберите Unit.Health.Percent, unit player и формат Identity. Нажмите «Применить связь».",
    "Создайте дочерний объект с Text. Свяжите text с тем же источником, выберите NumberText, precision 0 и suffix %. Подтвердите. Введите /wuis play. При половине здоровья ожидайте половину полосы и 50%.",
    "Настройки сохраняются при подтверждении. Выполните /reload, откройте Edit и найдите сцену по имени. Если окна сместились, /wuis resetui восстановит компоновку и отменит черновики.",link("color"),link("counter"),link("debug"))
article("Сцены и проект","scenes","Активность, ресурсы и удаление",
    "Галочка объекта хранит его собственную активность. Выключите предка и посмотрите причину приглушения ребёнка. Изоляция в меню «Вид» показывает выбранную ветвь для редактирования.",
    "Выгрузка сцены останавливает подписки и освобождает состояние. После загрузки снова действуют defaults. В Проекте выберите граф, тип или шаблон и проверьте «Где используется». Изменения общего ресурса затронут всех его владельцев.",
    "Для удаления выберите сцену или объект в дереве, прочтите план зависимостей. Раскройте конфликт → Показать. Проверьте владельца, нажмите Пересчитать удаление → Выбрать замену… и выберите совместимую цель. Сверьте все правки перед «Да, удалить» или нажмите «Отмена». После подтверждения понадобится резервная копия для восстановления.",link("commands"))
article("Сцены и проект","sharing","Экспорт и импорт сцены",
    "В Edit выберите сцену в дереве → Экспорт → Выделить всё. Скопируйте через Cmd+C или Ctrl+C. При обрезке нажмите Часть → и передайте все номера отдельно. WUIS1, схема 7, до 1 МиБ. Читаются версии 0.11.2 и 0.12.0. Новые пакеты открывайте в 0.12.0.",
    "В Проекте нажмите Импорт сцены. Вставьте весь пакет или очередную часть, нажмите Проверить. Сверьте состав, переименования, макросы, клавиши и чат. Только Импортировать копию сохраняет новую выключенную сцену.",
    "Изучите копию в дереве. В её свойствах нажмите Проверить действия и доверие. Разрешайте только понятные действия. Загрузите отдельно. Суммы сессии, доверие и псевдоним автора не переносятся.",link("visibility"),link("report"))
article("Команды","visibility","Макросы и видимость сцены",
    "В Edit у сцены введите свободный псевдоним stats и нажмите Псевдоним • ОК. Используйте до 24 латинских букв, цифр и _, начиная с буквы. Нажмите строку макроса для копирования.",
    'В Play введите /wuis stats status. Команда /wuis stats off прячет сцену без остановки сбора, /wuis stats on показывает или загружает. Для переключения подойдёт /wuis scene "Статистика боя" toggle. В кавычках укажите своё имя сцены.',
    "Скрытие действует до Edit, выгрузки или /reload. Выгрузка сбросит суммы. В бою переключаются только загруженные сцены без защищённых кнопок и клавиш.",link("sharing"))
article("Верстка","layout","Transform и размер на Canvas",
    "В Transform задайте Anchor и Pivot в долях 0…1. При центральной привязке позиция 0, 0 совпадает с центром родителя. Pivot определяет точку опоры, scale умножает локальный размер.",
    "Потяните нижний правый угол. Размер показан до масштабирования. При Stretch X размер равен ширине зоны между anchors плюс Size Delta X. Для родителя 300 и delta −20 получится 280. Отпустите ЛКМ для сохранения или нажмите Esc.",
    "Layout размещает детей по порядку. Задайте направление, размер, отступы и интервал в родителе. У управляемого ребёнка перемещение вручную заблокировано.",link("alpha"))
article("Компоненты","alpha","Почему у дочернего элемента 25% • прозрачность",
    "Создайте два вложенных объекта с Shape, группа 100%. В обеих заливках задайте A = 0.5. Включите у родителя «Передавать альфу детям» и примените.",
    {alpha=true},
    "Заливка родителя 50%. Ребёнок получает 0.5 и умножает на собственные 0.5 один раз. Итог 25%. Выключите передачу у родителя — ребёнок снова 50%.",
    "Frame учитывает групповую непрозрачность и передачу предков. Своя заливка действует лишь на цвет. Поэтому при Frame 100% и заливке 60% текст может оставаться ярким. В Transform группы без Shape доступна отдельная непрозрачность.",link("Set.Shape.fillColor"))
article("Компоненты","appearance","Shape, Texture, Mask и Text",
    "Добавьте Texture, выберите ресурс и задайте цвет. Для круглого портрета добавьте Mask после Texture. Маска действует на неё, дети не обрезаются. У Shape выберите Rounded Rectangle и радиус, затем цвет и толщину обводки.",
    "В разделе диагностики сравните Auto и фактический метод. Для Strips возможны ступени. Даже у круга область клика прямоугольная. Альфа 0 не отменяет клики.",
    "У Text выберите шрифт, выравнивание и цвет. Через + Связь выберите источник и преобразование. При недоступности данных проверьте резерв. У одного поля один владелец.",link("alpha"))
article("Компоненты","input","Кнопки, клавиши и вставка ID",
    "Для логики интерфейса добавьте Button. Для применения способности используйте SecureAction и действие spell на нужной кнопке. У KeyBinding задайте свободную клавишу и кнопку мыши. Действие выполняется только физическим вводом в Play.",
    "Поставьте каретку в поле Spell ID. Удерживайте Shift и щёлкните нужный ранг в книге. Для Item ID выберите предмет в сумке, для объекта — строку дерева. Отпустите Shift и проверьте значение. В бою правки запрещены.",
    "Cooldown показывает перезарядку по Spell ID, ProgressBar отображает значение между min и max. Обновление индикатора не применяет способность.",link("Click"),link("ready"))
article("Компоненты","view","Шаблон и CollectionView",
    "Создайте ветку строки с Text. Выберите «Создать шаблон из ветки», тип String и настройте text от Item. Сохраните шаблон. В другом объекте добавьте CollectionView и выберите этот шаблон.",
    "Создайте переменную сцены List<String> и назначьте её источником. Задайте размер строки 24 и проверьте три примера. В Play заполните список через List.Append. При источнике Scene не назначайте второго писателя Items.",link("List.Append"))
article("Визуальное программирование","graph","Behavior, провода и константы",
    "Добавьте Behavior и нажмите «Создать и назначить». ПКМ по фону открывает каталог. Потяните вход или выход к совместимому порту либо отпустите в пустоте и выберите противоположный порт. Esc отменяет.",
    "Exec задаёт порядок действий. Data вычисляется при чтении в текущем событии. Вход данных принимает один источник. Несколько выходов Exec могут входить в один enter. Для двух действий подряд используйте Sequence.",
    "Выберите Number, введите значение и нажмите Enter или покиньте поле. На карточке проверьте принятое число. Esc возвращает прежнее. Циклы проводов запрещены. Пределы документа — 128 узлов и 384 связи.",link("groups"),link("counter"))
article("Визуальное программирование","state","Переменные, записи и коллекции",
    "Откройте Граф → Types / Variables. В Types создайте Record Игрок и поле Damage типа Number. В Scene Variables создайте Statistics типа Map<String, Игрок>. Задайте defaults до запуска.",
    "Scene доступна объектам сцены, Instance относится к назначению Behavior. После выгрузки значения сбрасываются. В базе остаются декларации. Для правки записи используйте WithField и запишите копию обратно.",
    "Коллекция содержит до 512 элементов. List начинается с 1. В ForEach обрабатывайте до 64 элементов, используйте item только в body. События журнала обрабатываются в порядке поступления внутри Behavior. Уведомления состояния могут объединяться.",link("Map.Upsert"),link("damage"))
article("Визуальное программирование","groups","Отключение группы",
    "Режим → Рамка. Выделите ветвь A с Start, String и Set.Text.text, выберите Группы, задайте имя A и объедините. Снимите флаг на рамке. Создайте такую же ветвь B со строкой «Второй» и тем же target.",
    {groups=true},
    "В Play только B запишет «Второй». В Edit выключите B, затем включите A. При одновременной записи из разных групп включение отклоняется. Для перемещения выберите группу и тяните заголовок узла.",
    "Отключённый участок останавливает Exec на границе. Если выключить только String, у активного Set.Text.text пропадёт обязательный value. Найдите порт в «Подробнее». Подключите другой источник или верните String. При наличии явного значения входа используется оно.",
    "Команда «Разгруппировать» сохраняет узлы и провода. Удаление выделения требует подтверждения.",link("Set.Text.text"))
article("Рецепты","counter","Счётчик по клику",
    "Создайте отдельный объект на загруженной сцене. Через + Компонент по очереди добавьте Text, обычный Button с ЛКМ и Behavior. В Behavior введите имя графа Счёт, нажмите Создать и назначить, затем Открыть граф. Через Types / Variables → Instance Variables → + Variable заведите Instance Counter типа Number с default 0.",
    "Добавляйте ноды через ПКМ на фоне → введите ключ → Поиск. У Variable.Get и Variable.Set выберите Counter. Тяните ЛКМ с выхода справа на вход слева. У Number введите 1 и нажмите Enter. Подайте Variable.Get(Counter).value на Add.a, Number 1 на b. Соедините Add.value с Variable.Set(Counter).value, Click.exec с enter.",
    "Соедините Start.exec и Variable.Changed(Counter).exec с Set.Text.text.enter. Подайте Get(Counter).value в NumberText.value, precision 0, выход value в Set.Text.text.value. У Set выберите Text этого объекта. В Play два клика покажут 2. Проверьте Counter в /wuis graphs по ID Behavior.",link("debug"),link("Click"),link("Add"))
article("Рецепты","color","Красный текст при низком здоровье",
    "На объекте с Text и Behavior соедините Watch.Unit.Health.Percent.exec с Set.Text.color.enter. unit = player. Соедините value с Less.a, Number 30 с b. Less.value → BooleanColor.value, yes красный, no белый. Выход value → Set.Text.color.value. При 25% текст красный. Снимите конкурирующую Binding цвета.",link("Watch.Unit.Health.Percent"))
article("Рецепты","ready","Готовность способности",
    "У Texture задайте Spell ID изученной способности. В графе Watch.Spell.Cooldown.Ready задайте тот же spellId. Соедините exec с Set.Texture.color.enter. value → BooleanColor.value, yes белый, no серый. Выход value → Set.Texture.color.value. При недоступности включите useFallback и задайте false. Индикатор серый до готовности.",link("Watch.Spell.Cooldown.Ready"))
article("Рецепты","pets","Почему урон питомца попал в мою строку?",
    "Питомец (пет) и владелец бьют одну цель. У игрока SourceGuid = A, у питомца SourceGuid = P. В обоих случаях CreditGuid = A. При положительном Amount получаем 100 + 40 + 10 = 150. Строка одна. Если первым ударил питомец, сразу видны имя игрока и 40.",
    "В этом примере Branch проверяет CreditGuidAvailable. По yes два Log.String подряд показывают исходный GUID и ключ строки. Для игрока увидите A, A. Для питомца — P, A и на выходе события CreditFromPet = true.",
    {pets=true},
    "В рейтинге сначала проверьте CreditIsGroupMemberAvailable. При false состав или источник неизвестен. При true проверьте CreditIsGroupMember. Если он false, подтверждённого игрока нет, пропустите удар. Чужой NPC не портит статистику. Связь обычного питомца подтверждают данные клиента. По имени, цели и классу она не определяется.",
    "Для старой таблицы в Edit выберите сцену → Учёт урона питомца. Прочитайте список и нажмите Применить 8 замен или Отмена. Новая схема учитывает будущие события. Доверие импортированной копии проверяется отдельно.",
    "Вручную откройте Session → Events → Behavior → Открыть граф. На общем графе правка затронет все назначения. Сначала сделайте отдельную копию сцены. В ветви On.Damage перетяните новые выходы на прежние входы данных. Для длинного имени наведите курсор.",
    "Вместо SourceIsGroupMemberAvailable и SourceIsGroupMember подайте CreditIsGroupMemberAvailable и CreditIsGroupMember на condition первых двух Branch. Замените SourceGuid на CreditGuid в четырёх местах — Map.Get.key, Select.String.no при отсутствии записи, Record.WithField(Guid).value и Map.Upsert.key.",
    "В Select.String для имени замените SourceNameAvailable на CreditNameAvailable у condition и SourceName на CreditName у yes. Оставьте no от выбора прежнего имени или GUID. Не меняйте Amount, Exec, лечение и воскрешения.",
    "Для личного урона без питомцев оставьте все восемь Source-подключений. Для одного персонажа добавьте проверку SourceGuid через Equal.String с его GUID. Вторая ветка суммирования не нужна.",link("On.Damage"),link("damage"),link("debug"))
article("Рецепты","damage","Почему список урона обновляется",
    "В Edit выполните /wuis statsdemo create. Если демо уже существует, команда только выберет его. Для зачёта питомца откройте свойства сцены → Учёт урона питомца. Через Session → View 1 → Behavior → Открыть граф изучите View / Урон. Для сбора выберите Session → Events → Behavior → Открыть граф. В Events + Report событие On.Damage проходит проверки CreditIsGroupMemberAvailable, CreditIsGroupMember и AmountAvailable. Для положительного Amount сумма игрока обновляется через Map.Upsert по GUID.",
    "Чтобы проследить сумму, подайте Variable.Get(Statistics).value на Map.Get.source и On.Damage.CreditGuid на key. Map.Get.value → Record.GetField(Damage).record. Подайте это число и Amount в Add.a и b. В цепочке Record.WithField заполните GUID, имя и Damage результатом Add. Последнюю запись подайте на Map.Upsert.value, CreditGuid на key. В enter ведёт проверенная ветвь события.",
    "В View первый Start заполняет список. Далее Variable.Changed(Statistics) обновляет его при изменении карты. Оба exec входят в один Variable.Set(Rows1).enter.",
    {damage=1},
    "У той же записи вход value получает результат фильтра Damage > 0 и сортировки по Damage с descending = true. Вход compare подключён к Number 0.",
    {damage=2},
    "Демонстрационные суммы A=100, B=150, C=0 дают строки B, A. В обеих схемах один писатель Rows1. Второй создавать не нужно. У List проверьте переменную Rows1 и шаблон строки.",link("pets"),link("List.FilterByField"),link("report"))
article("Рецепты","reset","Смена состава и подтверждение очистки",
    "В Events + Report найдите On.GroupChanged.exec → Chat.Cancel.enter → next → Branch.enter. Подайте countChanged в condition. Из yes перейдите в Dialog.Confirm.enter с key confirm.",
    "У On.DialogResult укажите тот же key. Соедините exec и confirmed с enter и condition нового Branch. Только yes запускает Chat.Cancel, List.Clear(Report), Map.Clear(Statistics) и сброс флагов по next. Отказ сохранит суммы. Подтверждение уничтожит данные сессии.",link("On.DialogResult"))
article("Рецепты","report","Предпросмотр отчёта и топ-3",
    "В графе Events + Report найдите List.Take перед List.ForEach. Смените count с 5 на 3 и нажмите Enter. Подключение List.Take.value → List.ForEach.source сохраняется.",
    "Клик «Отчёт» очищает Report, добавляет заголовок, затем в body через List.Append добавляет строки. Из done переходите к Branch с условием List.Count(Report) > 1. Из yes в Chat.PreviewList.enter, Variable.Get(Report).value → value.",
    "Для существующей Combat Statistics откройте Session → Events → Behavior → Открыть граф → Session / Events + Report. Выберите Chat.PreviewList и смените channel на CURRENT. Для одной строки так же настраивается Chat.Preview.",
    "CURRENT берёт адрес активного ввода WoW при нажатии. Проверьте SAY, PARTY, RAID, GUILD, номер CHANNEL с именем или адресата WHISPER. Если ввод закрылся, подтвердите показанный адрес вручную или выберите Только LOCAL. При смене адреса обновите просмотр. Каждая страница требует отдельного нажатия Отправить.",
    "При LOCAL проверьте заголовок и максимум три строки без отправки. Отправка показанной страницы в группу требует физической кнопки «Отправить». Смена адресатов может отменить запрос.",link("Chat.PreviewList"))
article("Отладка","debug","От события до строки",
    "Выберите Behavior → Открыть граф → узел → Диагностика → Наблюдать при следующем Play. Или в Play вне боя введите /wuis graphs, выберите ID Behavior и нажмите «Наблюдать порты • затем Обновить». Воспроизведите событие, нажмите «Обновить». В Edit откройте тот же узел, проверьте номер события и значение у связи.",
    "Нет данных означает отсутствие наблюдения. 0 и false — полученные значения. При Unavailable проверьте available, status и fallback. При конфликте проверьте Binding, второго Behavior и группы. «Подробнее» открывает выделяемый текст ошибки.",
    "В Play вне боя откройте /wuis graphs до и после отдельного удара. Roster включает игроков. Damage и petMatched считают сообщения адаптера и совпадения с питомцем, независимо от числа Behavior. Сравните pet и последний источник. direct — игрок, pet — питомец, unmatched — нет подтверждённого игрока, unknown — нет GUID или состава.",
    "Если Damage не растёт, сверьтесь с журналом, CLEU, rejected и активностью группы узлов. При petMatched без прибавки выберите Behavior объекта Events. Сравните calls, errors, dropped и след Map.Upsert. Проверьте, остались ли Source-провода старой версии. Урон 0 пропускается.",
    "Из Statistics путь идёт через Map.Values, фильтр Damage > 0, сортировку по убыванию и Rows1 в CollectionView. Проверьте /wuis views и вкладку Урон. Откройте Отчёт заново. Для разбора скопируйте ошибку из Подробнее и запишите изменения счётчиков без имён и адресов.",
    "Нет строк урона — проверьте загрузку сцены, On.Damage, членство, Statistics, фильтр и Rows1. При INCOMPLETE проверьте dropped, доступность состава, EffectiveAmount и лимит 512 строк. При потерях очереди уменьшите нагрузку и начните новую сессию. Глубина до 48, до 256 операций на событие.",link("pets"),link("damage"))
article("Команды","commands","Команды /wuis",
    "/wuis — версия. /wuis core — статус. /wuis help — это окно. /wuis edit — переключение редактора. /wuis play — выход. /wuis resetui — сброс окон с потерей черновиков.",
    "/wuis components — типы. /wuis graphs — снимок. /wuis views — списки. /wuis shapes — методы. /wuis bindings — наблюдения. /wuis dialogs — запросы. Для /wuis layout укажите фактический ID объекта после пробела.",
    "/wuis help debug — геометрия и ошибки. /wuis help close — закрытие. /wuis pick debug on и /wuis pick debug off переключают диагностику выбора. /wuis graphs с ID Behavior открывает его снимок.",
    "/wuis demo status и /wuis smoke status проверяют примеры. /wuis graphdemo create, /wuis statedemo и /wuis viewdemo create создают учебные документы. Для проверки используйте отдельный проект. Команды удаления могут уничтожить данные.",
    "В Edit вне боя /wuis statsdemo create создаёт статистику. /wuis shapedemo create — лаборатория форм. /wuis reportdemo create — отчёты. Сначала сохраните резервную копию. remove открывает удаление примера. Чат требует отдельного подтверждения.",link("visibility"),link("report"),link("home"))
for _,key in ipairs(S.Keys(G.defs)) do
    local d=G.defs[key]
    article("Альманах нод",key,key,d.manual.description)
    local p=pages[key]
    p.category=d.section
    local related=({Map="damage",List="damage",Variable="counter",Debug="debug",Chat="report"})[d.category]
    p.index=d.search.." "..(related and pages[related].title or "").." "..(({["Log.Boolean"]="записать результат проверки",["On.AuraRemoved"]="снятие эффекта",["Variable.Changed"]="изменение счётчика"})[key] or "")
end
function H.matches(p,q)
    if p.category and not p.indexed then
        local sample=H.Example(p.id)
        p.index=p.index.." "..E.portSummary(sample.defs[sample.main])
        p.indexed=true
    end
    return E.lower(p.title.." "..p.section.." "..(p.index or "").." "..p.blocks[1]):find(E.lower(q),1,true)
end
local meanings={
    ["Variable.Changed"]={
        exec="запускает обработчик изменения", count="число элементов коллекции, для числа всегда 0",
        previous="значение до записи", value="значение после записи",
        version="номер изменения, начинается с 0 и растёт при каждой фактической записи нового значения",
        varId="ID изменённой переменной", scope="область хранения Instance или Scene",
        present="true при уведомлении о записи"},
    Click={exec="запускает обработчик клика",mouse="имя кнопки мыши, например LeftButton",
        object="ссылка на объект, по которому кликнули"}
}
local values={
    ["Log.Boolean"]="ответ проверки для журнала",["Variable.Set"]="новое значение переменной",
    ["Variable.Get"]="текущее значение переменной",["Map.Upsert"]="запись для добавления или замены",
    ["Map.Get"]="найденная запись или начальное значение типа",["Chat.PreviewList"]="строки отчёта в порядке вывода",
    ["Chat.Preview"]="текст для проверки перед отправкой",["UI.Visible"]="true показывает, false скрывает ветку",
    ["UI.ScrollTo"]="номер первой строки с единицы",["List.Append"]="новый элемент в конце списка",
    ["On.GroupChanged"]="новый состав группы",["On.GroupAvailability"]="доступен ли состав группы"
}
local glossary={
    previous="предыдущее значение",version="номер обновления",present="есть данные",
    a="первый операнд",b="второй операнд",condition="условие выбора ветви",yes="при true",no="при false",
    enter="импульс запуска от события или действия",next="продолжение после выполнения",exec="старт ветки при событии",
    first="первая ветка",second="после первой ветки",done="после перебора",body="для каждого элемента",
    item="текущий элемент",index="позиция с единицы",count="число элементов",source="исходная коллекция",
    record="исходная запись",compare="образец для проверки поля",found="есть ли совпадение",guid="уникальный код участника",
    field="поле записи",kind="тип данных",var="переменная графа или сцены",target="цель в сцене",
    available="получены ли данные",status="состояние источника",fallback="замена при отсутствии данных",
    useFallback="разрешить замену",filter="вид эффекта",unit="персонаж или цель",spellId="номер заклинания",
    prefix="перед числом",suffix="после числа",precision="знаков после запятой",descending="сначала большие",
    channel="куда предложить публикацию",op="условие отбора",min="нижняя граница",max="верхняя граница",
    message="текст вопроса",title="заголовок вопроса",cancelled="окно закрыто",confirmed="ответ да",declined="ответ нет",
    oldCount="прежний размер группы",newCount="новый размер группы",countChanged="изменилось ли число участников",
    CreditGuid="GUID подтверждённого игрока для ключа строки",CreditName="имя игрока для подписи строки",
    CreditIsGroupMember="есть подтверждённый игрок в составе при приёме",CreditFromPet="удар подтверждённого питомца, false для игрока",
    SourceGuid="уникальный код источника",DestGuid="уникальный код получателя",SourceName="имя источника",
    DestName="имя получателя",SourceIsGroupMember="источник в группе в момент приёма",
    SpellID="номер заклинания",SpellName="название заклинания",Amount="величина в очках",EffectiveAmount="полезное лечение в очках",
    Critical="критическое попадание",Overkill="избыточный урон в очках",Overhealing="избыточное лечение в очках",
    Kind="вид события",Subevent="исходное событие журнала",Timestamp="метка времени в секундах"
}
local function meaning(key,k,dir)
    if meanings[key] and meanings[key][k] then return meanings[key][k] end
    if k=="key" and key=="List.Remove" then return "номер строки с единицы" end
    if k=="key" then return key:find("^Map") and "ключ строки словаря" or "метка связи вопроса с ответом" end
    if k=="value" and values[key] then return values[key] end
    if k=="value" then return dir==">" and "результат для следующей ноды" or dir=="<" and "данные из выхода того же типа" or "постоянное значение" end
    if k:match("Available$") then return "true, если известно поле "..k:gsub("Available$","") end
    return assert(glossary[k],k)
end
local function instructions(v,add)
    local names,items,wires={},{},{}
    for i,n in ipairs(v.g.nodes) do
        local label=i..". "..n.type
        names[n.id]=i
        for _,k in ipairs(S.Keys(n.config)) do
            local val=n.config[k]
            if k=="var" then
                local variable=v.defs[n.id].variable
                val=variable.name.." ("..S.Label(v.data,variable.type)..")"
            elseif k=="kind" then val=S.Label(v.data,val)
            elseif k=="field" then
                local _,record=S.Parts(n.config.kind)
                val=S.Record(v.data,record).fields[val].name
            elseif val=="self" and k=="target" then val="компонент на том же объекте" end
            label=label.." "..k.."="..(val=="" and "выберите в редакторе" or w.Bindings.Describe(val))
        end
        items[i]=label
    end
    for i,e in ipairs(v.g.edges) do
        wires[i]=names[e.from].."."..e.out.." → "..names[e.to].."."..e.input
    end
    add("В Edit добавьте в граф Behavior (программы объекта) следующие ноды. "..table.concat(items," · "))
    add("Соедините порты по номерам нод. "..table.concat(wires," · "))
end
local function card(p,entry)
    local key=p.id
    local v=entry.sample or H.Example(key)
    local d=v.defs[v.main]
    local blocks={p.blocks[1],
        d.subscribe and "Событие • работает при активном Behavior в Play." or d.run and
        "Действие • выполняется при поступлении Exec." or "Данные • вычисляются при чтении выхода."}
    local function add(b) blocks[#blocks+1]=b end
    local description=w.Bindings.Describe
    local defaults=G.Config(d)
    for _,k in ipairs(S.Keys(d.fields)) do
        local f=d.fields[k]
        local actual=G.Find(v.g,v.main).config[k]
        local setting=f.choices and " • "..table.concat(f.choices,", ") or ""
        if f.component then setting=" • "..f.component.." в той же сцене" end
        local default=description(defaults[k])
        if k=="var" and d.variable then actual=d.variable.name.." ("..d.scope..", "..S.Label(v.data,d.variable.type)..")" end
        if k=="kind" then actual=S.Label(v.data,actual) end
        if k=="field" then
            local _,record=S.Parts(G.Find(v.g,v.main).config.kind)
            actual=S.Record(v.data,record).fields[actual].name
        end
        local required=(k=="kind" or k=="var" or k=="field") and " • выберите обязательно" or " • можно оставить исходное"
        add(k.." — "..meaning(key,k).." • "..f.type..required.." • по умолчанию "..(default=="" and "пусто" or default)..setting.." • пример "..description(actual))
    end
    local first=v
    if key=="Click" then first=H.Fragment(v,1,1,{{5,5}}) end
    add(diagram(first))
    instructions(v,add)
    if d.fields.target then add("Добавьте компонент "..d.fields.target.component.." на объект с Behavior или выберите его в той же сцене. self означает тот же объект.") end
    if key:match("^Watch%.") then
        add("Измените источник в игре. В примере Log.Boolean записывает доступность при обновлении. При true можно читать value. Для заклинания выберите известный ID из книги.")
    elseif key:match("^Read%.") then
        add("Перед Play выберите существующую цель или своё заклинание. Итог содержит снимок при запуске. Для недоступного источника задайте useFallback и резервное значение.")
    elseif d.category=="List" and not entry.sample then
        add("Список начинается пустым. Для примеров с данными вставьте перед основной веткой List.Append по одному разу на элемент. Соедините Start с первым enter, затем каждый next со следующим enter. Для записей задайте Damage через Record.WithField. После удаления первой строки в списке из одного элемента останется 0 строк.")
    elseif d.category=="Map" and key~="Map.Upsert" and not entry.sample then
        add("Начните с пустого словаря. Для заполненного примера соедините Start с Map.Upsert и ведите его next к действию на схеме. Для двух ключей вставьте два Upsert подряд.")
    end
    if key=="Log.Boolean" then
        add("Соедините Start.exec → Log.Boolean.enter и Boolean(true).value → Log.Boolean.value. В Play откройте /wuis graphs, выберите ID Behavior. В конце снимка найдите trace (журнал выполнения), строку с ID ноды и Log true. В Edit замените true на false и снова перейдите в Play. Log false означает отрицательный ответ. Если строки нет, проверьте запуск, провод enter и обновите снимок.")
    elseif key=="On.Damage" then
        add("При CreditGuidAvailable два Log.String показывают сначала источник, затем игрока. Для питомца ожидайте разные GUID. Без подтверждения ветка ничего не запишет. Проверяйте доступность имени отдельно. Положительный Amount включает overkill.")
        add(link("pets"))
    elseif key=="On.AuraRemoved" then
        add("Выберите вместо 21562 ID своего эффекта и дождитесь снятия в Play. SourceGuid обозначает наложившего, DestGuid — получателя. GUID — уникальный код персонажа. AND пропускает совпадение только при известном SpellID. Второй AND проверяет DestGuidAvailable. По yes ищите код получателя в Log. Для своего индикатора добавьте сравнение DestGuid с нужным кодом через Equal.String перед UI.Visible(false).")
    elseif key=="Map.Upsert" then
        add("Создайте тип Игрок с Damage (Number, 0), Name (String, Аня) и Active (Boolean, true). Данные — Map<String,Игрок>, Входvalue — Игрок. После Start проверьте через Map.Count и Log.Number на next, что строка одна.")
    elseif key=="Chat.PreviewList" or key=="Chat.Preview" then
        add("На объекте с Behavior добавьте обычный Button с ЛКМ. Соедините Click.exec с enter. В новой статистике выбран CURRENT. Для проверки без отправки выберите LOCAL.")
        if key=="Chat.PreviewList" then
            add("По Start добавьте строку Лис через List.Append. Подайте список из Variable.Get на value. При пустом списке появится сообщение об отсутствии данных.")
        else
            add("На value подайте выход String со значением Лис.")
        end
        add("В Play нажмите кнопку и проверьте текст Лис в окне LOCAL. Закройте окно.")
    end
    add("Перейдите в Play. "..(d.evaluate and "Start запишет вычисленный результат в переменную Итог." or d.subscribe and "Вызовите событие и проверьте строку Log." or "Проследите выполнение от входа enter.").." Откройте /wuis graphs и выберите ID Behavior. Exec передаёт управление. false и 0 — значения. При available или …Available = false данные неизвестны, проверьте флаг через Branch.")
    if d.outputs.Subevent then add("Источник — журнал боя. Срабатывание зависит от сообщений клиента. При отсутствии данных не читайте связанный выход.") end
    if d.subscribe then add("События поступают только во время активности. При переполнении очереди возможны пропуски. Ищите INCOMPLETE в диагностике.") end
    if key=="Variable.Changed" then
        local wire=v.g.edges[2]
        if not entry.sample then
            add("Запишите 2 в числовую переменную Счётчик с начальным значением 0 через Variable.Set. При первой смене Variable.Changed передаст previous = 0, value = 2, version = 1 и count = 0. Жёлтый exec запускает Log.Number, голубой value передаёт в журнал число 2.")
        else
            add("При изменении «"..d.variable.name.."» выход exec запускает журнал. Вход value журнала получает "..wire.out..".")
        end
        add("У коллекций выходов previous и value нет. Для коллекций читайте значение через Get.")
    end
    for _,dir in ipairs({"<",">"}) do
        local fields=dir=="<" and d.inputs or d.outputs
        for _,k in ipairs(S.Keys(fields)) do
            local kind=fields[k]
            local requirement=dir==">" and "Выход" or d.literal and d.literal[k] and "Вход с default" or "Обязательный вход"
            add({port=v.main..dir..k,label=requirement.." • "..k.." • "..S.Label(v.data,kind)
                .." — "..meaning(key,k,dir)..(requirement=="Вход с default" and " "..description(defaults[k]) or ""),target=first})
        end
    end
    if key=="Click" then
        add("ЛКМ даёт LeftButton. Сравните mouse через Equal.String с этой строкой и подайте результат на Branch.condition. По yes запишите object в переменную Источник типа ObjectRef. Для ПКМ получите RightButton и ветвь no. Чтобы увидеть обе кнопки в /wuis graphs, вставьте Log.String между Click.exec и Branch.enter через next и соедините mouse с Log.String.value.")
        local practical=H.Click()
        add(diagram(practical))
        instructions(practical,add)
    end
    local related={}
    for _,n in ipairs(v.g.nodes) do
        if n.type~=key and not related[n.type] then related[n.type]=true add(link(n.type)) end
    end
    local recipes={Map="damage",List="damage",Chat="report",Variable="counter",UI="view",Group="reset",
        Components="color",Record="state",["Game Data"]="ready",Events="debug"}
    if d.category=="Chat" then add(link("sharing")) end
    if d.category=="Debug" then add(link("debug")) end
    if d.category=="Events" and d.outputs.Subevent then add(link("damage")) end
    add(link(key=="Click" and "counter" or recipes[d.category] or "graph"))
    return blocks
end
function H.blocks(entry)
    local p=assert(pages[entry.id])
    if p.category then return card(p,entry) end
    if p.id=="groups" then
        local result={}
        for i,b in ipairs(p.blocks) do result[i]=type(b)=="table" and b.groups and diagram(H.Alternatives()) or b end
        return result
    end
    if p.id=="pets" then
        local result={}
        for i,b in ipairs(p.blocks) do result[i]=type(b)=="table" and b.pets and diagram(H.Example("On.Damage")) or b end
        return result
    end
    if p.id~="damage" then return p.blocks end
    local v=H.Damage()
    local blocks={}
    for i,b in ipairs(p.blocks) do
        if type(b)=="table" and b.damage==1 then b=diagram(H.Fragment(v,1,3,{{265,52},{6,5},{6,90}}))
        elseif type(b)=="table" and b.damage==2 then
            b=diagram(H.Fragment(v,1,8,{{500,261},{0,0},{0,0},{5,8},{250,8},{500,8},{748,125},{250,125}}))
            table.remove(b.diagram.g.nodes,3)
            table.remove(b.diagram.g.nodes,2)
            table.remove(b.diagram.g.edges,2)
            table.remove(b.diagram.g.edges,1)
        end
        blocks[i]=b
    end
    return blocks
end

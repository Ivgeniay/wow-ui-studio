local w=WoWUIStudio
local H,E,S,G=w.Help,w.Editor,w.State,w.Graph
local purpose={
    Start="При активации Behavior один раз запускает exec. Запишите начальное значение до первого изменения.",
    Click="Обычный Button вызывает exec при отпускании разрешённой кнопки. mouse — строка LeftButton или RightButton. object — ObjectRef владельца Button. Это ID объекта сцены, отличный от ID компонента и шаблона.",
    Number="Введите 7 и подтвердите Enter. value отдаёт число 7 для расчётов.",
    String="Строка «Привет» попадёт в Итог без преобразования. Предел String — 256 байт UTF-8.",
    Color="Задайте RGBA 0.2, 0.7, 1, 1. Получите непрозрачный голубой цвет для Text или Shape.",
    Boolean="При false выберите выход no у Branch. После переключения на true сработает yes.",
    SpellID="Задайте 3044 через Shift и точный слот книги. Получите числовой SpellID для сравнения без применения способности.",
    AssetID="Выберите solid. Значение — постоянная ссылка на сплошную текстуру.",
    Add="Сумма 6 и 2 равна 8.",Subtract="Разность 6 и 2 равна 4.",Multiply="Произведение 6 и 2 равно 12.",
    Divide="6 / 2 даёт 3. При b = 0 вычисление прервётся.",Min="Меньшее из 6 и 2 равно 2.",Max="Большее из 6 и 2 равно 6.",
    Clamp="Ограничьте 2 диапазоном 0…10. Итог 2. При min > max возникнет ошибка.",
    Greater="6 > 2 даёт true.",Less="6 < 2 даёт false.",GreaterOrEqual="6 >= 2 даёт true.",LessOrEqual="6 <= 2 даёт false.",
    AND="Оба входа true дают true. При false на a второй вход не читается.",OR="При true на a итог true, b не читается.",
    NOT="Инвертирует true в false.",Branch="При condition = true импульс enter идёт только в yes. Для false сработает no.",
    Sequence="Подключите два Log.Number. Сначала выполнится вся ветвь first, затем second.",
    NumberText="Преобразуйте 2 в строку. При precision = 1 и suffix = % получите 2.0%.",
    BooleanText="Для true вернётся строка yes, для false — no. Задайте «Готово» и «Ждите».",
    BooleanColor="Для true вернётся цвет yes, для false — no. Назначьте зелёный и красный.",
    ["String.Concat"]="Соедините две строки «Лис». Итог «ЛисЛис», разделитель добавляйте явно.",
    ["Map.Upsert"]="Выберите словарь. Для ключа Лис вставьте запись, повторите с новым Damage. Значение заменится, число ключей останется 1.",
    ["Map.Remove"]="Удалите ключ Лис из заполненного словаря. HasKey для него вернёт false.",
    ["Map.Clear"]="Очистите словарь по enter. Count вернёт 0. Содержимое сессии будет потеряно.",
    ["Map.Count"]="Считает ключи. Для пустой карты результат 0.",["Map.Keys"]="Вернёт список ключей в порядке сортировки. Для B и A получите A, B.",
    ["Map.Values"]="Для ключей B и A вернёт список значений сначала A, потом B. Для рейтинга затем сортируйте по метрике.",
    ["Map.Get"]="У отсутствующего ключа found = false и value по умолчанию. Проверьте found через Branch.",
    ["Map.HasKey"]="Подайте пустой словарь и ключ Лис. Получите found = false.",
    ["List.Count"]="Длина пустого списка равна 0.",["List.Append"]="Добавьте один элемент в пустую переменную. Count станет 1.",
    ["List.Clear"]="По enter удаляет все элементы списка. После очистки IsEmpty вернёт true.",
    ["List.Remove"]="Заранее добавьте элемент и удалите его по индексу 1. Позиции начинаются с 1.",
    ["List.IsEmpty"]="Пустой список даёт true. Подключите к UI.Visible для подписи «Пусто».",
    ["List.Get"]="Для индекса 1 пустого списка found = false. Нулевой индекс вызовет ошибку.",
    ["List.Take"]="Из пяти строк при count = 3 получите первые три. Сначала отсортируйте рейтинг.",
    ["List.ForEach"]="По enter для каждого из двух элементов выполнит body с index 1 и 2, затем done один раз. Предел 64. item доступен внутри body. Вложение запрещено.",
    ["List.Sort"]="При descending = false числа 3 и 1 вернутся как 1, 3. Исходный список сохранится.",
    ["List.SortByField"]="Выберите Damage и descending = true. Записи 100 и 150 вернутся в порядке 150, 100. При равенстве сохраняется исходный порядок.",
    ["List.FilterByField"]="Для Damage выберите op > и compare 0. Из 100 и 0 останется 100. Для строк и логики доступно только равенство.",
    ["Record.Create"]="Создаёт значение по defaults типа. У демонстрационного игрока Damage = 0.",
    ["Record.GetField"]="Выберите поле Damage. Из новой записи игрока получите число 0.",
    ["Record.WithField"]="Запишите 2 в Damage. На выходе копия с новым полем, в исходной записи осталось 0.",
    ["Variable.Get"]="Считывает значение выбранной переменной по запросу. До первой записи у Number с default 0 вернёт 0.",
    ["Variable.Set"]="Запишите 2 в Number и прочитайте через Get после next. Получите 2.",
    ["Variable.Reset"]="Возвращает default. Для счётчика с начальным нулём результат 0.",
    ["Variable.Changed"]="После изменения счётчика с 0 на 2 получите уведомление и новую version. Повтор той же записи не меняет версию. Для коллекций читайте значение через Get.",
    ["UI.Visible"]="true показывает подготовленную обычную панель. Скрытие сохраняет данные. У защищённой ветви операция запрещена.",
    ["UI.ScrollTo"]="В CollectionView с overflow Scroll укажите позицию 2. Проверьте сдвиг на длинном списке.",
    ["Dialog.Confirm"]="По enter открывает вопрос. Используйте тот же key у On.DialogResult. Подтверждение даёт confirmed = true.",
    ["On.DialogResult"]="Для того же key у Dialog.Confirm нажмите отрицательную кнопку. Получите declined = true. При отмене проверьте cancelled.",
    ["Chat.Cancel"]="Закрывает ожидающий предпросмотр этого Behavior. Сообщение не отправляется.",
    ["On.QueueLoss"]="При переполнении очереди Behavior сигнализирует о потере. Подключите к установке флага «Неполные данные».",
    ["On.CombatStarted"]="При переходе в бой value = true.",["On.CombatEnded"]="При выходе из боя value = false.",
    ["On.GroupAvailability"]="При потере доступа к составу value = false. Отложите расчёт членства.",
    ["On.GroupChanged"]="При переходе от двух участников к трём oldCount = 2, newCount = 3, countChanged = true. Замена игрока может сохранить число.",
    ["Group.Count"]="При доступном составе из двух игроков выдаёт 2.",["Group.Members"]="Даёт снимок списка GroupMember. Для двух участников List.Count вернёт 2.",
    ["Group.ContainsGuid"]="Подайте GUID текущего участника. При доступном составе получите true.",
    ["On.Damage"]="Удар на 100 при AmountAvailable даёт Amount = 100. Для рейтинга проверьте источник и членство при приёме.",
    ["On.Heal"]="При лечении на 100 с избытком 30 EffectiveAmount равен 70 при доступных полях.",
    ["On.SpellCast"]="При успешном применении заклинания проверьте доступность его ID перед сравнением.",
    ["On.ResurrectionOffer"]="Учитывает предложение воскрешения. Один запрос ещё не подтверждает принятие.",
    ["On.AuraApplied"]="После наложения эффекта проверьте GUID получателя и ID ауры.",
    ["On.AuraRemoved"]="После снятия эффекта проверьте GUID получателя и снимите метку в своей карте.",
    ["Set.Progress"]="Одновременно установите min 0, max 10, value 2. Полоса заполнится на 20%."
}
local function describe(key,d)
    local prefix,suffix=key:match("^([^.]+)%.(.+)")
    if purpose[key] then return purpose[key] end
    if prefix=="Equal" then return "При одинаковых входах "..suffix.." вернёт true. Для Color сравниваются все четыре канала." end
    if prefix=="NotEqual" then return "Одинаковые значения "..suffix.." дают false. Измените b для результата true." end
    if prefix=="Select" or key=="Flow.Select" then return "Условие true вернёт yes выбранного типа. Вход no при этом не читается." end
    if prefix=="Log" then return "Передайте значение "..suffix.." в value. Найдите его в trace этого Behavior, затем сработает next." end
    if prefix=="Read" or prefix=="Watch" then
        return d.hint.." • "..(prefix=="Watch" and "Обновление источника запускает exec." or "Читает снимок источника по запросу.")..
            " На доступном источнике available = true, value содержит результат. При отсутствии данных проверьте status или задайте useFallback."..
            (key:find("Percent") and " Диапазон 0–100." or key:find("Cooldown") and " Время в секундах, Ready логический." or "")
    end
    if prefix=="Get" then return "Считывает действующее "..suffix.." у target. После записи через Set получите обновлённое значение. Проверьте активность компонента." end
    if prefix=="Set" then return "Записывает value в "..suffix.." выбранного target до снятия назначения. Проверьте результат на компоненте. Активная Binding или другой владелец вызовет конфликт." end
    if prefix=="Chat" then return "Подайте текст из Click в "..key..". В LOCAL увидите предпросмотр без отправки. Для PARTY и RAID требуется отдельное физическое подтверждение каждой страницы." end
    error("Нет описания "..key)
end
H.describe=describe
for key,d in pairs(G.defs) do
    d.manual={description=describe(key,d),example=function() return H.Example(key) end}
end

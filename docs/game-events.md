# Игровые события 0.12.0

## Источники и пределы проверки

Сигнатуры сопоставлены с [Blizzard_CombatLog.lua 3.3.5](https://github.com/wowgaming/3.3.5-interface-files/blob/master/Blizzard_CombatLog/Blizzard_CombatLog.lua#L2168), в частности с [разбором SWING](https://github.com/wowgaming/3.3.5-interface-files/blob/master/Blizzard_CombatLog/Blizzard_CombatLog.lua#L2255) и [исцеления](https://github.com/wowgaming/3.3.5-interface-files/blob/master/Blizzard_CombatLog/Blizzard_CombatLog.lua#L2331-L2347). События состава сверены с [PartyMemberFrame](https://github.com/tekkub/wow-ui-source/blob/3.3.5/FrameXML/PartyMemberFrame.lua) и [RaidFrame](https://github.com/tekkub/wow-ui-source/blob/3.3.5/FrameXML/RaidFrame.lua). В Lasthavens Web формат, дальность, полнота, API рейда и нагрузка ещё **NOT TESTED**. Сравните с видимым журналом. Отсутствие потерь в очереди не гарантирует, что сервер сообщил обо всех участниках.

Единственный источник журнала COMBAT_LOG_EVENT_UNFILTERED. После frame,event ожидаются timestamp, subevent, sourceGUID, sourceName, sourceFlags, destGUID, destName, destFlags и хвост события. Используем varargs 3.3.5a без hideCaster, raidFlags и современных функций. Не объединяем с фильтрованным журналом. Поля flags допускают nil и не определяют членство. Две одинаковые записи обрабатываются дважды. Неизвестные и неподписанные subevent пропускаются до построения payload. На один вход приходится один разбор и рассылка подписчикам одного неизменяемого набора данных.

| Узел Graph.events | Событие и хвост |
|---|---|
| On.Damage | SWING_DAMAGE сразу с amount. RANGE_DAMAGE, SPELL_DAMAGE, SPELL_PERIODIC_DAMAGE с префиксом spellId, spellName, school. После префикса amount, overkill, school, resisted, blocked, absorbed, critical. Overkill −1 трактуется как отсутствие избытка, возвращается 0 |
| On.Heal | SPELL_HEAL или SPELL_PERIODIC_HEAL. После префикса amount, overhealing, absorbed, critical. EffectiveAmount = Amount − Overhealing, если 0 ≤ Overhealing ≤ Amount |
| On.ResurrectionOffer | SPELL_RESURRECT со spell-префиксом. Считаем сообщение о заклинании, принятие и фактическое возвращение к жизни неизвестны |
| On.SpellCast | SPELL_CAST_SUCCESS, без попыток и прерываний |
| On.AuraApplied / On.AuraRemoved | SPELL_AURA_APPLIED / SPELL_AURA_REMOVED. Обновления времени и стеки отдельно не считаются |
| On.CombatStarted / On.CombatEnded | PLAYER_REGEN_DISABLED / PLAYER_REGEN_ENABLED через общий Player.InCombat в GameData. Выходы exec и value Boolean. Начальное состояние доступно через Read.Player.InCombat |
| On.GroupChanged | Изменение множества GUID. exec, oldCount, newCount, countChanged, previous и value типа List<GroupMember> |

Все узлы журнала имеют exec, Kind и Subevent (String), Timestamp (Number, секунды самого журнала, без перевода в GetTime), SourceGuid, SourceName, DestGuid, DestName, SpellName (String), SpellID (тип SpellID), SourceIsGroupMember (Boolean). Название в payload взято из записи. Damage и Heal дополнительно дают Amount, Critical, у Damage есть Overkill, у Heal есть Overhealing и EffectiveAmount. Каждое поле после Timestamp имеет одноимённый флаг с суффиксом Available. У SWING отсутствует SpellID. Для Critical явное false сохраняется, nil означает неизвестность. Ошибочные timestamp, flags и обязательный amount приводят к отказу и увеличивают rejected. Для необязательного значения проверяйте доступность первым входом AND или отдельным Branch. Чтение отсутствующего значения прекращает вызов. MISSED, отражение и разделённый урон в каталог не включены.

## Группа

В режиме solo/party сканируются player и party1…N по GetNumPartyMembers. В рейде при наличии GetNumRaidMembers используются player и raid1…N с устранением повтора GUID. Лимиты 4 спутника и 40 участников рейда. Питомцы не входят в список игроков. GroupMember содержит Guid, Name, UnitToken и Class (пустая строка при отсутствии). Первый валидный снимок задаёт исходный состав без Changed. Пока есть подписки, пересчёт запускают PARTY_MEMBERS_CHANGED, RAID_ROSTER_UPDATE, PLAYER_ENTERING_WORLD и UNIT_NAME_UPDATE для соответствующих токенов. Повторный набор GUID не вызывает событие. Замена участника с тем же размером даёт countChanged=false. При неполном наборе данные недоступны, следующий валидный набор сравнивается с последним успешным.

Group.Count, Group.Members и Group.ContainsGuid (вход guid) возвращают available, status и value текущего кеша. При отсутствии данных status=Unavailable. SourceIsGroupMember вычислен при приёме и сохраняется в очереди даже после ухода источника. Для прямых источников используйте его, для зачёта урона владельцу — CreditIsGroupMember. Текущие запросы оставьте для отображения состава.

## Два GUID у On.Damage

Версия ноды остаётся 1. Дополнительные выходы не меняют исходные. У каждого есть Boolean с суффиксом Available. Прочерк означает, что флаг ложен и значение читать нельзя. Сначала проверьте CreditIsGroupMemberAvailable, затем CreditIsGroupMember. При true у обоих CreditGuid доступен.

| Источник при приёме | SourceIsGroupMember | CreditIsGroupMember | CreditGuid String | CreditName String | CreditFromPet Boolean |
|---|---|---|---|---|---|
| Игрок в составе | true | true | SourceGuid | SourceName или — | false |
| GUID подтверждённого питомца | false | true | GUID владельца | имя владельца в составе или — | true |
| Известный GUID вне состава без подтверждённой пары | false | false | — | — | — |
| Нет состава или GUID | — | — | — | — | — |

В третьей строке false означает отсутствие подтверждённого участника для зачёта. Нельзя определить, был ли это NPC или питомец, чей токен недоступен. Такие удары пропускаются без флага неполноты. В последней строке принадлежность неизвестна, демо выставляет Incomplete. При отсутствии имени граф берёт прежнюю подпись или CreditGuid.

В 3.3.5 [Blizzard CombatLog](https://github.com/tekkub/wow-ui-source/blob/3.3.5/AddOns/Blizzard_CombatLog/Blizzard_CombatLog.lua#L1497) сравнивает GUID с UnitGUID("player"). [SecureTemplates](https://github.com/tekkub/wow-ui-source/blob/3.3.5/FrameXML/SecureTemplates.lua#L1055-L1060) использует pet, partypetN и raidpetN. [PetFrame](https://github.com/tekkub/wow-ui-source/blob/3.3.5/FrameXML/PetFrame.lua#L69) реагирует на UNIT_PET. Это ориентиры исходного интерфейса. Возврат UnitGUID и полнота уведомлений Lasthavens требуют проверки на месте.

Адаптер индексирует питомцев при активации, входе в мир и обновлениях состава. UNIT_PET обновляет соответствия без изменения списка людей. У игрока в рейде один токен владельца player. Для непрямого урона сверяется текущий pet, для найденной чужой пары — GUID обоих токенов. Дублированная или устаревшая пара не используется. При пропуске уведомления новый чужой питомец может быть пропущен до обновления. Обхода рейда на каждом ударе нет. Снимок помещается в очередь один раз на подписчика. Смена слота после приёма его не изменяет.

## Диагностика

В Play вне боя вызовите /wuis graphs и выберите Behavior. Roster показывает число участников при активном наблюдении. CLEU показывает запрошенную подписку. Проверяйте Unavailable, parsed, rejected, membership? (неопределённая принадлежность), последний пример и изменение счётчиков за интервал. Эти общие счётчики действуют до перезагрузки. Регистрация, молча не передающая события, обнаруживается только сравнением со штатным журналом. INCOMPLETE и dropped показывают потери по типу и Behavior в пределах назначения в загруженной сцене. При ошибках проверьте также errors и muted. После паузы сбор продолжается с текущего момента. [Правила очереди](nodegraph-runtime.md).

При одиночном ударе сравните два снимка. Damage считает разобранные сообщения урона, petMatched — подтверждённые совпадения, включая нулевой Amount. Последняя строка показывает текущий pet, subevent, исходный GUID → зачётный GUID, величину и direct, pet, unmatched или unknown. Если Damage не растёт, проверьте подписку, rejected и журнал клиента. Если вырос только Damage, сравните SourceGuid с pet и проверьте Roster. При росте petMatched выберите Behavior объекта Events, проверьте calls, errors, dropped, след Map.Upsert и Statistics по GUID владельца. След ограничен, в снимке коллекции показываются первые 12 записей. Сверьте Rows1 и /wuis views. В старом графе проверьте [восемь соединений](combat-statistics.md). Счётчик совпадений сам по себе не подтверждает запись в карту.

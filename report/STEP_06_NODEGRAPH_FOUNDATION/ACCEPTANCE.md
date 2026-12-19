# Лист оператора · Lasthavens Web 0.6.0

Оператор принял STEP 06 по функциональной проверке 0.6.0 и разрешил слияние в main. Собраны графы Start со String и Watch.Unit.Name. Проверенные ноды работают, регрессий прежних функций не обнаружено. Индивидуальный лист не заполнен, неподтверждённые пункты и отображение L и ромба TextureProbe остаются NOT TESTED.

Дата, персонаж, класс, версия Chrome, размер окна, масштаб UI, название ZIP и исходная версия проекта __________________

[Порядок действий](../../README.md#игровая-приёмка-step-06). Для каждой строки оставьте NOT TESTED либо отметьте PASS или FAIL. К сбою приложите шаг, ID сцены, объекта, Behavior и узла, фактическое состояние, снимок и текст ошибки. Если группа проверена частично, разделите строку. Не связывайте ошибку с WebPolls.lua без подтверждения.

| Проверка | Результат |
|---|---|
| Импорт ZIP, версия и запуск | NOT TESTED |
| Миграция 4 → 5 и сохранение ID | NOT TESTED |
| Геометрия и hierarchy | NOT TESTED |
| Старые привязки и текстуры | NOT TESTED |
| Создание, имя, назначение и повторное открытие | NOT TESTED |
| ПКМ, поиск и выход на пустое место | NOT TESTED |
| Pan, zoom и перемещение узла | NOT TESTED |
| Читаемость и совпадение проводов с портами | NOT TESTED |
| Перенос окна и resize | NOT TESTED |
| Shift Peek, фокус и resetui | NOT TESTED |
| Data, Exec, замена input и fan-out | NOT TESTED |
| Удаление связи и узла | NOT TESTED |
| Отказ неверного типа и цикла | NOT TESTED |
| Сохранение и блокировка неготового графа | NOT TESTED |
| Picker компонента и выбор self | NOT TESTED |
| Shift+ЛКМ Object ID | NOT TESTED |
| Shift+ЛКМ Spell ID точного ранга | NOT TESTED |
| AssetID через каталог | NOT TESTED |
| A · Start перед начальным Watch | NOT TESTED |
| A · смена цели и отсутствие цели | NOT TESTED |
| B · сравнение, Select и RGBA | NOT TESTED |
| B · обновление в бою | NOT TESTED |
| C · один вызов на ЛКМ | NOT TESTED |
| C · один вызов на ПКМ | NOT TESTED |
| C · Branch и порядок Sequence, чтение после записи | NOT TESTED |
| D · min/max/value, смена здоровья и максимума | NOT TESTED |
| D · невалидный диапазон и восстановление | NOT TESTED |
| D · соседняя полоса с прямой привязкой | NOT TESTED |
| D · конфликт с Binding | NOT TESTED |
| Два Behavior на одно поле | NOT TESTED |
| E · два self и общее наблюдение | NOT TESTED |
| E · отключение одного экземпляра | NOT TESTED |
| Снимок Play и ограниченный trace | NOT TESTED |
| Ошибка арифметики и изоляция | NOT TESTED |
| Недоступная цель и восстановление | NOT TESTED |
| Edit ↔ Play, статический резерв | NOT TESTED |
| Combat Lockdown, закрытие инструментов | NOT TESTED |
| Визуал под защищённым предком | NOT TESTED |
| Физические действия SecureAction | NOT TESTED |
| KeyBinding | NOT TESTED |
| HunterButton | NOT TESTED |
| Отсутствие автодействий, taint и blocked action | NOT TESTED |
| /reload, программа, окно, viewport, чистая активация | NOT TESTED |
| Перезапуск страницы и сохранность проекта | NOT TESTED |
| Выгрузка и повторная загрузка, счётчики | NOT TESTED |
| Защита удаления и удаление тестовых данных | NOT TESTED |
| Демо A–E и очистка | NOT TESTED |
| Стабильность, отсутствие спама, дубликатов и лагов | NOT TESTED |

## Независимый эксперимент

- L и ромб видны непосредственно на Texture в Play — NOT TESTED.
- После /reload — NOT TESTED.
- После полного перезапуска страницы — NOT TESTED.
- EXPERIMENT: Custom texture — NOT TESTED. Выберите SUPPORTED, NOT SUPPORTED или NOT TESTED по [правилам проверки](../../docs/texture-catalog.md#проверка-собственного-файла). Эксперимент не блокирует основную приёмку.

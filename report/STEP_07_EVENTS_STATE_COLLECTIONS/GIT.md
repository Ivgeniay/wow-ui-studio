# История и поставка

При старте main указывал на b79574d, feature/step-06-nodegraph-foundation на 370540a. Новый файл tasks/STEP_07_EVENTS_STATE_COLLECTIONS.md сохранён и включён только в STEP 07.

- b6ffa46 фиксирует функциональную приёмку STEP 06 после семи Lua-тестов и проверки ZIP 0.6.0. Выполнено git merge --ff-only feature/step-06-nodegraph-foundation в main. Оба указателя остались на b6ffa46.
- От принятого main создана feature/step-07-events-state-collections.
- 26a0efd добавляет схему 6, State, типы, коллекции, события и replay.
- 3063a78 добавляет редактор и пример Click Lab.
- ed0de1f уточняет переходы боя, затраты на копирование и очистку.
- b7bce20 проверяет миграцию с назначенным графом и изоляцию сцен.
- Завершающий коммит включает документацию, приёмку и отчёты. STEP 07 не слит в main. Remote отсутствует, push не выполнялся.

## ZIP 0.7.0

Файлы находятся в игнорируемом artifacts/. SHA-256 относится к поставленным ZIP. При пересборке метки времени исходных файлов могут изменить контрольную сумму архива.

    bbb8cac4abcdd8cc81c3eaf501947cfa834a16a6c0851f1cab1ccc54b4429db6  artifacts/WoWUIStudio-0.7.0-no-probe.zip
    392daebff9555ad392040c7f600b3196c52e52dd320a7e6a18eb79f32ef43501  artifacts/WoWUIStudio-0.7.0.zip

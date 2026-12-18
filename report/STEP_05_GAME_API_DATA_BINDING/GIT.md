# Git и поставка

При старте HEAD ветки feature/step-04-3-rect-transform был 28888db, main — 585edc8. Единственный новый файл — задание STEP 05. Он сохранён и включён в ветку реализации.

1. d46d5e6 фиксирует 12/12 PASS для STEP 04.3. main обновлена fast-forward до d46d5e6.
2. От d46d5e6 создана feature/step-05-game-api-data-binding.
3. 3cf12c9 добавляет источники, привязки, схему, каталог и тесты. 3b5157e подключает визуальные формы и проверки. 4a3c328 добавляет контрольную сборку. Документация и отчёты фиксируются отдельно. Полный список даёт `git log --format="%H %s" main..HEAD`.

Remote отсутствует, push не выполнялся. STEP 05 в main не слит. Архивы находятся в игнорируемом artifacts/. SHA-256 подготовленных файлов приведены ниже.

```text
88ccb2c5cfbf19d30c7141ef2709755423ab3b872d4b7e9fddb66845ec3c056e  WoWUIStudio-0.5.0.zip
9389bfcfa8c45d646181d90b583d42edda05a24f01e37f3dcbbdb3daf5efd1f8  WoWUIStudio-0.5.0-no-probe.zip
```

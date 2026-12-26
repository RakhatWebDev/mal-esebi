# Ключи надписей

Тексты на русском и казахском лежат в `app/lib/l10n/`, здесь только список ключей (задача T05). Колонка «В прототипе» показывает, откуда взять готовый текст: словари `T.ru` и `T.kk` в `prototype/web/mal-esebi.html`. Прочерк значит, что текст нужно написать.

Правила:

- `count` с окончаниями пишется через ICU `plural`, выбор из списка через `select`. Значения для `select` это коды из `app/lib/domain/models/`. Если такого списка там нет, коды стоят в самом тексте.
- Числа и вес приходят в надпись уже готовой строкой в формате `ru-RU`, например `1 000,5`.
- В `valueKg`, `valueTonnes` и `weightRange` перед единицей стоит неразрывный пробел, чтобы «кг» не уезжало на другую строку.
- Названия дней недели и месяцев берутся из `intl`, отдельных ключей для них нет.

## Общие

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `appTitle` | | Название приложения | |
| `appTagline` | | Подпись под названием | |
| `navLabel` | | Нижняя панель, для чтения вслух | `nav` |
| `tabToday`, `tabHerd`, `tabWeigh`, `tabAdd`, `tabHay` | | Нижняя панель | `tabs` |
| `languageSwitch` | | Кнопка другого языка: ҚАЗ или РУС | `langBtn` |
| `languageSwitchLabel` | | Она же, для чтения вслух | `langAria` |
| `groupPlural` | `group` select | «Коровы», «Быки» | `g` |
| `groupSingle` | `group` select | «Корова», «Бык» | `k` |
| `breedDefault` | | Порода, если не указана другая | `breed` |
| `valueKg` | `kg` | «412,5 кг» | |
| `valueTonnes` | `tonnes` | «6,6 т» | |
| `valueHeads` | `count` plural | «5 голов» | |
| `valuePercent` | `percent` | «10 %» | |
| `save`, `cancel` | | Кнопки | `save`, `cancel` |
| `deleteConfirm` | | Повторное нажатие на удаление | `delSure` |
| `doneSaved`, `doneDeleted` | | Короткое сообщение внизу | `changed`, `deleted` |
| `back` | | Кнопка «Назад», для чтения вслух | |
| `share` | | Отправить список или таблицу | |
| `shareText` | | Там же: сообщением | |
| `shareTable` | | Там же: файлом CSV | |

## Плашка синхронизации

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `syncSaved` | | Всё отправлено | `saved` |
| `syncLocalOnly` | | Ферма ещё не на сервере | `local` |
| `syncOffline` | `count` | «Нет сети · 12 ждут» | `offline` |
| `syncSending` | `count` | Идёт отправка | `sending`, `connecting` |
| `syncFailed` | `count` | «Не сохранилось: 2» | `failed` |

## Сегодня

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `todayTotal` | | Всего голов | `total` |
| `todayWeigh`, `todayWeighHint` | `count` | Карточка «Пора взвесить» | `needW`, `needWSub` |
| `todayOpenList` | | Ссылка на список | `openList` |
| `todayHayLasts` | `days` | Карточка сена | `hayLasts` |
| `todayHayShort` | `days`, `tonnes` | Не хватает | `hayShort` |
| `todayHayEnough` | `days` | Хватает | `hayEnough` |
| `todayHayNoStock` | | Запас не вписан | `hayNoStock` |
| `todayHayDaily` | `tonnes` | Расход сейчас | `hayDaily` |
| `todayOpenHay` | | Ссылка на расчёт | `openCalc` |
| `todayApprox`, `todayApproxHint` | `count` | Карточка «Возраст примерно» | `approxN`, `approxSub` |
| `todayTags` | `count` | Карточка «Пора ставить бирки» | |
| `todayTagsSoon` | `date` | Там же, пока срок не вышел | |
| `todayTagsLate` | `count` | Там же, когда срок вышел | |
| `todayDue` | `count` | Карточка отёла | |
| `todayPending`, `todayPendingHint` | `count` | Карточка «Ждут отправки» | `pendN`, `pendSub` |
| `todayTagConflict`, `todayTagConflictHint` | `tag` | Одна бирка у двух животных | |
| `todayExamples` | `count` | Баннер примеров | `exBanner` |
| `todayExamplesDelete` | | Кнопка в баннере | `exDel` |
| `homeScreenTitle`, `homeScreenHint` | | iPhone, приложение открыто в браузере, записей ещё нет: сначала поставить его на экран «Домой» | |
| `homeScreenMoveTitle`, `homeScreenMoveHint` | | То же, но записи уже есть: как забрать их с собой через копию | |
| `emptyTitle`, `emptyHint` | | Пустое стадо | `emptyT`, `emptyS` |
| `emptyAddOne`, `emptyAddMany` | | Кнопки в пустом стаде | `addOne`, `addMany` |
| `emptyAddExamples` | | Там же: заполнить стадо примерами | |

## Стадо

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `herdSearch`, `herdSearchHint` | | Поиск по бирке | `search`, `searchPh` |
| `filterAll`, `filterWeigh`, `filterApprox` | | Фильтры | `all`, `fNeed`, `fApprox` |
| `filterDue` | | Фильтр: отмечен месяц отёла | |
| `filterNoTag` | | Фильтр: номер временный | |
| `filterLeft` | | Фильтр: нет в стаде | |
| `herdMore` | `count` | Показать ещё | `more` |
| `herdNothing` | | Ничего не найдено | `nothing` |
| `herdExample` | | Метка «пример» | `ex` |
| `herdNoTag` | | Метка у временного номера | |
| `markMany` | | Отёл или выбытие по списку номеров | |
| `markedMany` | `count` | Там же: сколько уже отмечено | |

## Карточка животного

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `animalTitle` | `tag` | «№ 0412» | |
| `animalBackToHerd` | | Назад к стаду | `back` |
| `animalMother` | `tag` | Мать | `mother` |
| `animalSire` | `name` | Отец: бирка или кличка | |
| `animalNoTag` | | Временный номер | |
| `animalTagDue` | `date` | Срок бирки | |
| `animalOldTags` | `tags` | Прежние номера | |
| `ageLabel` | | Возраст | `age` |
| `ageYears` | `count` plural | «5 лет» | `y` |
| `ageMonths` | `count` plural | «2 мес» | `mo` |
| `ageLessThanMonth` | | Меньше месяца | `lessMonth` |
| `ageApprox` | `age` | «около 5 лет» | `about` |
| `ageUnknown` | | Не указан | `noAge` |
| `bornOn` | `date` | Родилось | `born` |
| `bornApprox` | | Дата примерная | `bornApprox` |
| `bornUnknown` | | Дата не указана | `noBirth` |
| `weightLabel` | | Вес | `weight` |
| `weightNone` | | Не измерен | `noW` |
| `weightSource` | `source` select | «с весов», «по фото», «на глаз» | `fromScale`, `fromPhoto` |
| `weightRange` | `low`, `high` | Диапазон веса по фото | |
| `weightGain` | `kg`, `days`, `perDay` | Привес | `gain` |
| `weightHistory` | | История веса | `history` |
| `weightAdd` | | Вписать вес с весов | `addW` |
| `weightDelete` | | Удалить взвешивание | `delW` |
| `animalEdit`, `animalDelete` | | Кнопки | `edit`, `del` |
| `animalChangedBy` | `name` | Кто изменил карточку последним | |

## Добавить и изменить

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `addTitle`, `editTitle` | | Заголовок | `newT`, `editT` |
| `addOne`, `addMany` | | Переключатель | `one`, `many` |
| `fieldTag` | | Номер бирки | `tag` |
| `fieldSpeciesSex` | | Вид и пол | `spSex` |
| `species` | `species` select | КРС, овца | `cattle`, `sheep1` |
| `sex` | `sex` select | Самка, самец | `female`, `male` |
| `ageByDate`, `ageByHand` | | Переключатель возраста | `byDate`, `byHand` |
| `fieldYears`, `fieldMonths` | | Возраст вручную | `years`, `months` |
| `ageByHandHint` | | Пояснение | `approxNote` |
| `fieldMother`, `fieldMotherHint` | | Бирка матери | `mom`, `momPh` |
| `fieldSire` | `species` select | Отец | |
| `fieldSireHint` | | Там же | |
| `fieldSireNo` | | Отца нет в стаде | |
| `fieldIbsprNo` | | Карточка быка | |
| `fieldTagTemp` | | Переключатель | |
| `fieldTagTempHint` | | Пояснение к нему | |
| `fieldInzh` | | Номер в государственной базе | |
| `fieldInzhHint` | | Там же | |
| `fieldRegisteredDate` | | Когда ветврач внёс в базу | |
| `fieldPurchaseDate` | | Купленные животные | |
| `fieldFirstWeight` | | Вес, если взвешивали: «Добавить» и «Выбытие» | `wOpt` |
| `fieldFromTag`, `fieldCount` | | Добавление группой | `fromTag`, `count` |
| `addManyHint` | | Пояснение | `bulkNote` |
| `addManySubmit` | | Кнопка | `addN` |
| `doneAdded` | `tag` | Сообщение | `added` |
| `doneAddedMany` | `added`, `skipped` | Сообщение | `bulkDone` |

## Бирка и отёл

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `tagPlaced` | | Кнопка у временного номера | |
| `tagReplace` | | Кнопка: бирка потерялась | |
| `fieldNewTag` | | Поле | |
| `doneTag` | `tag` | Сообщение | |
| `dueLabel` | `species` select | Месяц отёла | |
| `dueChoose` | | Кнопка | |
| `dueNone` | | Кнопка: убрать отметку | |
| `dueAddYoung` | `species` select | Кнопка на карточке матери | |
| `doneDue` | `tag`, `month` | Сообщение | |
| `duePlan` | | Число голов по месяцам | |
| `duePlanHint` | | Пояснение | |
| `duePlanEmpty` | | График пуст | |
| `duePast` | | Пометка у прошедшего месяца | |

## Выбытие

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `leaveTitle` | | Кнопка на карточке и заголовок | |
| `leftReason` | `reason` select | Выбор причины | |
| `fieldSalePrice` | | Только для продажи | |
| `leaveSubmit` | | Кнопка | |
| `doneLeft` | `tag` | Сообщение | |
| `leftOn` | `reason` select, `date` | На карточке и в списке выбывших | |
| `animalSalePrice` | `price` | Цена продажи | |
| `animalReturn` | | Кнопка на карточке выбывшего | |
| `animalReturnTag` | `tag` | Там же: номер занят | |
| `doneReturned` | `tag` | Сообщение | |
| `movementTitle` | | Отчёт за месяц | |
| `movementRow` | `row` select | Строки отчёта | |
| `movementEmpty` | | Изменений не было | |
| `monthPrevious` | | Стрелка, для чтения вслух | |
| `monthNext` | | Стрелка, для чтения вслух | |

## Загрузка списком

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `importTitle` | | Кнопка в «Добавить» и в пустом стаде, заголовок | |
| `importHint` | | Пояснение | |
| `importChoose` | | Кнопка | |
| `importColumns` | | Второй шаг | |
| `importColumnsHint` | | Пояснение | |
| `importSheet` | | В книге несколько листов | |
| `importColumn` | `field` select | Что в колонке | |
| `importSpecies` | | Колонки с видом нет | |
| `importNew` | `count` | Итог до записи | |
| `importUpdate` | `count` | Итог до записи | |
| `importSame` | `count` | Итог до записи | |
| `importLeft` | `count` | Итог до записи, эти не загружаются | |
| `importErrors` | `count` | Итог до записи | |
| `importRowError` | `reason` select, `row` | Список ошибок | |
| `importErrorsHint` | | Под списком ошибок | |
| `importSubmit` | | Кнопка | |
| `importProgress` | `done`, `total` | Идёт запись | |
| `doneImported` | `added`, `updated` | Сообщение | |
| `importStopped` | | Запись прервалась | |
| `importNothing` | | Нечего загружать | |

## Вес

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `weighTitle` | | Заголовок | `weighT` |
| `fieldKg`, `fieldDate` | | Поля | `kg`, `date` |
| `weighSave` | | Кнопка | `saveW` |
| `weighByPhoto` | | Кнопка, только iPhone Pro | |
| `weighPhotoHint` | | Пояснение на других телефонах | `weighNote` |
| `weighedToday` | `count` | Взвешено сегодня | `todayW` |
| `doneWeighed` | `tag`, `kg` | Сообщение | `wSaved` |
| `calibrationTitle`, `calibrationTake`, `calibrationSkip` | | «Снять фото для точности» | |

## Камера

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `cameraHint` | `reason` select | Подсказка у рамки: «встаньте сбоку», «ближе» | |
| `cameraHold` | | Рамка зелёная, идёт съёмка | |
| `cameraDistance` | `metres` | Расстояние | |
| `cameraRefused` | `reason` select | «Переснимите: …» | |
| `cameraRetake` | | Кнопка | |
| `cameraLowAccuracy` | | Широкий диапазон | |
| `cameraNoAccess`, `cameraOpenSettings` | | Нет доступа к камере | |
| `fieldCondition`, `fieldConditionHint` | | Упитанность от 1 до 5 | |

## Сканер

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `scanTitle` | | Кнопка у поля номера, для чтения вслух, и заголовок | |
| `scanHint` | | Подсказка у рамки | |
| `scanLight` | | Кнопка | |
| `scanByHand` | | Поле под камерой | |
| `scanNotFound` | | Никого не нашлось | |
| `scanSeveral` | | Нашлось несколько | |
| `scanNotTag` | | Чужой штрих-код | |
| `scanNoCamera` | | Камеры нет | |

## Сено

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `hayTitle` | | Заголовок | `hayT` |
| `fieldDaysOnHay`, `fieldStock` | | Поля | `daysOn`, `stock` |
| `hayGroup`, `hayHeads`, `hayNorm`, `hayPerDay` | | Заголовки таблицы | `grp`, `heads`, `perHead`, `tDay` |
| `hayDaily` | | Расход в день | `daily` |
| `hayNeed` | `days` | Нужно на срок | `needFor` |
| `hayShort`, `hayEnough` | `tonnes` | Итог | `short`, `enough` |
| `hayNormsHint` | | Пояснение про нормы | `hayNote` |
| `hayStockUnit` | `unit` select | В чём вписать запас | |
| `fieldBales` | | Поле | |
| `fieldBaleKg` | | Поле | |
| `fieldFeedingFrom` | | Поле: начало зимовки | |
| `fieldFrost` | | Выбор: 0, 10, 20, 30 % | |
| `fieldFrostHint` | | Пояснение | |
| `hayFrostOn` | `percent` | Итог и карточка сена на «Сегодня» | |
| `hayLastsUntil` | `date` | Итог и карточка сена на «Сегодня» | |
| `hayLeft` | `tonnes` | Остаток, вес рулона не вписан | |
| `hayLeftBales` | `tonnes`, `bales` plural | Остаток | |
| `haySeasonShort` | `tonnes` | Итог: не хватит | |
| `haySeasonSpare` | `tonnes` | Итог: хватит | |
| `haySeasonStarts` | `date` | Зимовка ещё не началась | |
| `haySeasonOver` | `tonnes` | Зимовка закончилась | |
| `hayRunOut` | | Запас закончился | |
| `hayStockOn` | `date` | Когда вписали запас | |

## Первый запуск и ферма

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `startTitle`, `startHint`, `startBackupHint` | | Первый экран | |
| `startCreate`, `startJoin`, `startRestore`, `startLater` | | Кнопки | |
| `fieldFarmName`, `fieldMemberName`, `fieldJoinCode`, `joinSubmit` | | Поля и кнопка | |
| `joinOtherConfirm` | `count` | Вопрос перед переходом в другую ферму, если прежняя приняла не все записи | |
| `doneFarmCreated` | `code` | Код для работников | |
| `doneJoined` | `farm` | Сообщение | |

## Настройки

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `settingsTitle`, `settingsLanguage`, `settingsFarm` | | Разделы | |
| `settingsJoinCode`, `settingsJoinCodeShare` | | Код приглашения | |
| `settingsJoinCodeChange`, `settingsJoinCodeChangeConfirm` | | Смена кода, только владелец | |
| `settingsMembers` | | Участники | |
| `memberRole` | `role` select | Владелец, работник | |
| `memberSince` | `date` | С какого дня в ферме | |
| `memberRemove` | | Кнопка у работника, только владелец | |
| `memberRemoveConfirm` | `name` | Вопрос перед удалением | |
| `settingsGroups` | | Пороги групп | |
| `settingsCalfUntil`, `settingsSteerUntil`, `settingsHeiferUntil` | | Поля порогов | |
| `settingsPhotosMobile` | | Фото по мобильной сети | |
| `settingsSyncNow` | | Кнопка «Отправить» | |
| `settingsBackupTitle`, `settingsBackup`, `settingsBackupHint`, `settingsBackupKeyHint` | | Резервная копия | |
| `settingsBackupLast`, `settingsBackupNever` | `date` | Когда сохранили копию | |
| `settingsRestore`, `settingsRestoreConfirm`, `settingsRestoreAction`, `settingsRestoreConnected` | | Восстановление | |
| `settingsRestoreDetails` | `date`, `count`, `current` | Что заменится | |
| `doneBackup`, `doneBackupDownloaded`, `doneDownloaded`, `doneRestored` | `count` | Сообщения | |
| `settingsExportTitle`, `settingsExport`, `settingsExportCsv`, `settingsExportCsvHint` | | Таблица для Excel | |
| `exportColumn` | `column` select | Колонки таблицы, которых нет в `importColumn` | |
| `exportYes` | | В колонке «Дата примерная» | |
| `exportWait` | | На кнопке, пока файл собирается или копия восстанавливается | |
| `exportReady`, `exportSend` | | Второе нажатие, если файл собирался долго | |
| `settingsRecoveryKey`, `settingsRecoveryKeyHint` | | Ключ восстановления | |
| `settingsRecoveryKeyReplaces`, `settingsRecoveryKeyCreate`, `settingsRecoveryKeyOnce` | | Новый ключ | |
| `settingsModel` | `version` | Версия модели веса | |
| `settingsRemoved`, `settingsRemovedHint` | | Карточка для убранного работника, под ней кнопка `startJoin` | |
| `failedTitle`, `failedRetry` | | Список несохранённого | |
| `failedReason` | `code` select | Почему сервер отказал | |

## Ошибки

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `errorTagEmpty` | | Пустая бирка | `eTag` |
| `errorTagTaken` | `tag` | Бирка уже есть | `eDup` |
| `errorTagUnknown` | `tag` | Бирки нет в стаде | `eNoTag` |
| `errorKg` | | Неверный вес | `eKg` |
| `errorCount` | | Не от 1 до 300 | `eCount` |
| `errorAge` | | Возраст, вписанный вручную, больше 50 лет, например год рождения в поле «Лет» | |
| `errorInzh` | | Неверный ИНЖ | |
| `errorInzhTaken` | `tag` | ИНЖ занят | |
| `errorInzhOther` | `inzh` | Отсканирована бирка с другим ИНЖ | |
| `errorPrice` | | Неверная цена | |
| `errorBaleKg` | | Неверный вес рулона | |
| `errorImportFile` | | Загрузка списком | |
| `errorImportNumber` | | Там же | |
| `errorImportSex` | | Там же | |
| `errorJoinCode`, `errorRecoveryKey` | | Неверный код или ключ | |
| `errorBackupDamaged`, `errorBackupNewer` | | Файл не подошёл для восстановления | |
| `errorJoinOther` | | Под кодом или ключом другой фермы, если животные этого телефона уже есть на сервере | |
| `errorFarmName` | | Пустое название фермы | |
| `errorFarmTaken` | | Ферма с этого телефона уже есть на сервере, но под другим входом: так бывает после восстановления из копии | |
| `errorMonths` | | Возраст групп не от 1 до 120 месяцев | |
| `errorTooManyAttempts` | | После 10 неверных кодов нужно подождать | |
| `errorNetwork` | | Нужен интернет | |
| `errorUnknown` | | Прочее | |
| `openFailedTitle`, `openFailedHint`, `openFailedRetry` | | Вместо приложения: база на телефоне не открылась | |
| `openSlowTitle`, `openSlowHint` | | Вместо приложения: база не открылась за 10 секунд, но ещё может открыться | |
| `oldAppTitle`, `oldAppHint` | | Вместо приложения: записи сохранила более новая версия, эта их не открывает | |
| `noStorageTitle`, `noStorageHint` | | Вместо приложения: приватное окно или браузер, который не умеет хранить данные | |

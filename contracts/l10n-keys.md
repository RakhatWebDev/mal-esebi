# Ключи надписей

Тексты на русском и казахском лежат в `app/lib/l10n/`, здесь только список ключей (задача T05). Колонка «В прототипе» показывает, откуда взять готовый текст: словари `T.ru` и `T.kk` в `prototype/web/mal-esebi.html`. Прочерк значит, что текст нужно написать.

Правила:

- `count` с окончаниями пишется через ICU `plural`, выбор из списка через `select`. Значения для `select` это коды из `app/lib/domain/models/`.
- Числа и вес приходят в надпись уже готовой строкой в формате `ru-RU`, например `1 000,5`.
- В `valueKg`, `valueTonnes`, `valueDays` и `weightRange` перед единицей стоит неразрывный пробел, чтобы «кг» не уезжало на другую строку.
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
| `valueDays` | `days` | «136 дн.» | `dn` |
| `save`, `cancel` | | Кнопки | `save`, `cancel` |
| `deleteConfirm` | | Повторное нажатие на удаление | `delSure` |
| `doneSaved`, `doneDeleted` | | Короткое сообщение внизу | `changed`, `deleted` |
| `back` | | Кнопка «Назад», для чтения вслух | |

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
| `todayPending`, `todayPendingHint` | `count` | Карточка «Ждут отправки» | `pendN`, `pendSub` |
| `todayTagConflict`, `todayTagConflictHint` | `tag` | Одна бирка у двух животных | |
| `todayExamples` | `count` | Баннер примеров | `exBanner` |
| `todayExamplesDelete` | | Кнопка в баннере | `exDel` |
| `emptyTitle`, `emptyHint` | | Пустое стадо | `emptyT`, `emptyS` |
| `emptyAddOne`, `emptyAddMany` | | Кнопки в пустом стаде | `addOne`, `addMany` |
| `emptyAddExamples` | | Там же: заполнить стадо примерами | |

## Стадо

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `herdSearch`, `herdSearchHint` | | Поиск по бирке | `search`, `searchPh` |
| `filterAll`, `filterWeigh`, `filterApprox` | | Фильтры | `all`, `fNeed`, `fApprox` |
| `herdMore` | `count` | Показать ещё | `more` |
| `herdNothing` | | Ничего не найдено | `nothing` |
| `herdExample` | | Метка «пример» | `ex` |

## Карточка животного

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `animalTitle` | `tag` | «№ 0412» | |
| `animalBackToHerd` | | Назад к стаду | `back` |
| `animalMother` | `tag` | Мать | `mother` |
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
| `leftReason` | `reason` select | Почему выбыло | |
| `weightRange` | `low`, `high` | Диапазон веса по фото | |
| `weightGain` | `kg`, `days`, `perDay` | Привес | `gain` |
| `weightHistory` | | История веса | `history` |
| `weightAdd` | | Вписать вес с весов | `addW` |
| `weightDelete` | | Удалить взвешивание | `delW` |
| `animalEdit`, `animalDelete` | | Кнопки | `edit`, `del` |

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
| `fieldFirstWeight` | | Вес, если взвешивали | `wOpt` |
| `fieldFromTag`, `fieldCount` | | Добавление группой | `fromTag`, `count` |
| `addManyHint` | | Пояснение | `bulkNote` |
| `addManySubmit` | | Кнопка | `addN` |
| `doneAdded` | `tag` | Сообщение | `added` |
| `doneAddedMany` | `added`, `skipped` | Сообщение | `bulkDone` |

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

## Сено

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `hayTitle` | | Заголовок | `hayT` |
| `fieldDaysOnHay`, `fieldStock` | | Поля | `daysOn`, `stock` |
| `hayGroup`, `hayHeads`, `hayNorm`, `hayPerDay` | | Заголовки таблицы | `grp`, `heads`, `perHead`, `tDay` |
| `hayDaily` | | Расход в день | `daily` |
| `hayNeed` | `days` | Нужно на срок | `needFor` |
| `hayLasts` | | Запаса хватит на | `lasts` |
| `hayShort`, `hayEnough` | `tonnes` | Итог | `short`, `enough` |
| `hayNormsHint` | | Пояснение про нормы | `hayNote` |

## Первый запуск и ферма

| Ключ | Параметры | Где | В прототипе |
|---|---|---|---|
| `startTitle`, `startHint` | | Первый экран | |
| `startCreate`, `startJoin`, `startRestore`, `startLater` | | Кнопки | |
| `fieldFarmName`, `fieldMemberName`, `fieldJoinCode`, `joinSubmit` | | Поля и кнопка | |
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
| `doneBackup`, `doneRestored` | `count` | Сообщения | |
| `settingsExportTitle`, `settingsExport`, `settingsExportCsv` | | Таблица для Excel | |
| `exportColumn` | `column` select | Названия колонок таблицы | |
| `exportYes` | | В колонке «Дата примерная» | |
| `exportWait` | | На кнопке, пока файл собирается или копия восстанавливается | |
| `exportReady`, `exportSend` | | Второе нажатие, если файл собирался долго | |
| `settingsRecoveryKey`, `settingsRecoveryKeyHint` | | Ключ восстановления | |
| `settingsRecoveryKeyReplaces`, `settingsRecoveryKeyCreate`, `settingsRecoveryKeyOnce` | | Новый ключ | |
| `settingsModel` | `version` | Версия модели веса | |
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
| `errorJoinCode`, `errorRecoveryKey` | | Неверный код или ключ | |
| `errorBackupDamaged`, `errorBackupNewer` | | Файл не подошёл для восстановления | |
| `errorFarmName` | | Пустое название фермы | |
| `errorFarmTaken` | | Ферма с этого телефона уже есть на сервере, но под другим входом: так бывает после восстановления из копии | |
| `errorMonths` | | Возраст групп не от 1 до 120 месяцев | |
| `errorTooManyAttempts` | | После 10 неверных кодов нужно подождать | |
| `errorNetwork` | | Нужен интернет | |
| `errorUnknown` | | Прочее | |
| `openFailedTitle`, `openFailedHint`, `openFailedRetry` | | Вместо приложения: база на телефоне не открылась | |
| `noStorageTitle`, `noStorageHint` | | Вместо приложения: браузер не умеет хранить данные | |

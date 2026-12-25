# Архитектура 1.0.0 (final test build)
Один скрипт: encode/decode и commit управляют VE5 и двумя слотами; trade/income — экономика; register/edit — объекты; registerModel/storeCar/summon/updateOrder/changeCar/release — транспорт; tick и HUD — управление. Постоянный ID записи отделён от handle текущего VM. Stored → pending → active либо stored при подтверждённой ошибке, uncertain при неизвестном исходе. После перезапуска pending/returning/active без живой привязки становятся uncertain. Физический возврат не реализован. Тесты загружают сам скрипт с mock VISE и вызывают зарегистрированные callbacks.

1.0.0 (final test build) хранит последний подтверждённый слот в памяти и пишет в противоположный; исключение внутри операции до записи не меняет состояние. Формат VE5 сохранён.

## English
VE5 serialization, two alternating save slots with readback, transactional state changes, seven HUD sections and tracked vehicle requests. Unresolved vehicle operations are retained and cannot automatically spawn again.

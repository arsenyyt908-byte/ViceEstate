# API 1.0.0 (final test build)
Источники предыдущего исследования: https://github.com/letilav0/VISE/blob/main/docs/luau-cookbook.md#tracked-spawns-getting-the-created-entity-handle и https://github.com/arsenyyt908-byte/RoadTitle/blob/main/RoadTitle.luau . Повторная онлайн-проверка в этой сборке не проводилась. Tracked API: VISE::_CREATE_VEHICLE_TRACKED u64,v3,f32->u32; VISE::_CREATE_RESULT u32->i32,h (0 неизвестно, 1 ожидание, 2 успех, 3 ошибка); VISE::_CREATE_RELEASE u32->. Проверяется наличие через resolve. ENTITY::GET_ENTITY_COORDS h,b->v3; ENTITY::GET_ENTITY_MODEL h->u64; STREAMING::REQUEST_MODEL u64->; HAS_MODEL_LOADED u64->b; SET_MODEL_AS_NO_LONGER_NEEDED u64->. Остальные вызовы унаследованы; совместимость в игре не подтверждена. Mock не подтверждает сигнатуры реального SDK.

## English
No new native methods were added. References above are inherited from RC.8; no fresh online verification was performed. Real SDK compatibility is not established by mocks.

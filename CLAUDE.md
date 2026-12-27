# KAGE — правила для Claude

- Отвечать по-русски, объяснять просто: разработчик начинает работать с Godot.
- План, решения и открытые вопросы: `docs/ROADMAP.md`. Обновлять после каждого блока.
- После блока давать отчёт: COMPLETED, FILES CHANGED, TESTS, KNOWN ISSUES, GIT, NEXT STEP.
- Godot 4.7.2, типизированный GDScript. Комментарии в коде на русском.
- Сцены комнат разработчик правит в редакторе: не пересоздавать их скриптами.

## Архитектура

- `InputSource.next_frame()` → `InputFrame` → `MovementController.tick()`. Игровая логика не читает `Input` напрямую и считает время тиками: на этом держится Эхо.
- Бой: `PlayerCombat` (состояния) → `ComboController` (какой удар), `AttackRunner` (фазы и попадания, общий с врагами), `GuardController` (блок). Числа ударов — в `resources/attacks/`.
- Серия обязана утяжеляться от удара к удару — это решение разработчика, его проверяет тест.
- `CombatEvents` — единственный AutoLoad, только для эффектов и звука.
- `Player` только связывает компоненты. Новая логика — отдельным узлом.
- `RoomManager` держит одну комнату; куда ведут выходы, решает `WorldGraph`.
- Ресурсы (`RoomData` и др.) неизменны. Прогресс игрока — только в сохранении.

## Проверка

Наборы тестов: `tests/test_*.gd`, список — в `tests/test_runner.gd`. После новых `class_name` или ассетов сначала импорт, затем тесты:

```bash
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn
```

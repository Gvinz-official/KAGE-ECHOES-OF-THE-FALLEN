# KAGE: ECHOES OF THE FALLEN

Мрачная японская Metroidvania для Android. Godot **4.7.2**, GDScript.

План работы и принятые решения: [docs/ROADMAP.md](docs/ROADMAP.md)

## Запуск

1. Установить Godot 4.7.2 (обычная версия, не .NET) с <https://godotengine.org/download/archive/>.
2. В Godot: **Import** → выбрать `project.godot` из этой папки.
3. **F5** — играть.

| Действие | Клавиатура | Геймпад | Тач |
|---|---|---|---|
| Движение | A/D или стрелки | стик, крестовина | джойстик слева |
| Прыжок (удержание — выше) | Пробел или K | A | «Прыжок» |
| Рывок-уклонение (на земле) | Shift или L | B | «Рывок» |
| Спрыгнуть с тонкой платформы | вниз + прыжок | вниз + A | джойстик вниз + «Прыжок» |

На ПК сенсорные кнопки скрыты. Чтобы их показать, добавьте `-- --touch` в
Project Settings → Editor → Run → Main Run Args.

## Где что менять

- **Скорость, высота прыжка, уклонение** — `resources/player/rei_movement.tres` (все числа в инспекторе).
- **Комнаты** — `scenes/rooms/`, рисуются узлом `Tiles` (TileMapLayer).
- **Куда ведут выходы** — `resources/world/world_graph.tres`.

### Добавить комнату

1. Скопировать любую сцену из `scenes/rooms/`, изменить тайлы и поле `size` у корня (в пикселях, 1 тайл = 16).
2. У каждого узла в `Exits` задать `exit_id` и подвинуть `Arrival` — точку, где появятся ступни игрока.
3. В `world_graph.tres` добавить `RoomData` в `rooms` и `ConnectionData` в `connections`.
4. Запустить тесты: они найдут выход без связи, недостижимую комнату и плохую точку появления.

## Тесты

```bash
godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn
```

Или в редакторе открыть `tests/test_runner.tscn` и нажать **F6**.

# KAGE — правила для Claude

- Отвечать по-русски, объяснять просто: разработчик начинает работать с Godot.
- План, решения и открытые вопросы: `docs/ROADMAP.md`. Обновлять после каждого блока.
- Сюжет: `docs/STORY.md`. «Открытые вопросы» решает разработчик. Тексты деревни и леса только намекают, что Рэй был палачом.
- После блока давать отчёт: COMPLETED, FILES CHANGED, TESTS, KNOWN ISSUES, GIT, NEXT STEP.
- Godot 4.7.2, типизированный GDScript. Комментарии в коде на русском.
- Сцены комнат разработчик правит в редакторе: не пересоздавать их скриптами.

## Архитектура

- `InputSource.next_frame()` → `InputFrame` → `MovementController.tick()`. Игровая логика не читает `Input` напрямую и считает время тиками: на этом держится Эхо.
- Бой: `PlayerCombat` (состояния) → `ComboController` (какой удар), `AttackRunner` (фазы и попадания, общий с врагами), `GuardController` (блок). Числа ударов — в `resources/attacks/`.
- Оружие: `WeaponData` в `resources/weapons/`, порядок — `WeaponArsenal.ORDER`. Выдаёт и считает владение `WeaponArsenal`, находка — `WeaponStand`, смена — `WeaponRack` → `Room.weapons_requested` → `WeaponScreen`. Прогресс: `WorldState.weapons`, `weapon`, `mastery`.
- `EchoRecording` помнит оружие и владение: Эхо бьёт ими. Удар в воздухе у нового оружия не длиннее, чем у катаны, иначе он удлинит прыжок. Приём из нескольких ударов — `AttackData.follow_up`.
- Подсказки — `LessonGuide` (флаги `lesson/…`), список приёмов — `MovesScreen`. Кнопку в тексте писать `{jump}`: имя подставит `InputNames` по устройству. Новый приём добавить в `MovesScreen.MOVES`.
- Реликвии: `RelicData` в `resources/relics/`, порядок — `RelicKeeper.ORDER`, надетые — `PlayerCombat.relics`. Действие спрашивают по id через `get_relic()`: бой в `PlayerCombat`, вызов и обмен в `EchoController`, чётки в `RelicKeeper`. Запись Эхо помнит реликвии. Находка — `RelicStand`, выбор — `RelicShelf` → `Room.relics_requested` → `RelicScreen`.
- Комнату загружать только после того, как Рэй убран в `RoomManager.LIMBO`: иначе он возьмёт находку на старом месте.
- Серия обязана утяжеляться от удара к удару — это решение разработчика, его проверяет тест.
- Эхо: `EchoController` (у Рэя: запись, вызов, обмен) → `EchoRecording` (команды по тикам) → `EchoInputSource` → `Echo`. `Player` и `Echo` наследуют `Fighter`, сцены — `scenes/player/fighter.tscn`.
- Эхо появляется на месте Рэя и начинает туда, куда он смотрит, — решение разработчика.
- Новая кнопка действия: если Эхо должно её повторять, добавить в `EchoRecording.RECORDED_BUTTONS`.
- Любая логика бойца, зависящая от случайности или реального времени, сломает повтор Эхо.
- Враги наследуют `Enemy` и меняют только решения (`_select_target`, `_choose_attack`, `_get_follow_up`, `_face`, `_attack_finished`). Боссы наследуют `Boss` (`FallenGuardian`, `BlindMaster`, `RedWidow`, `IronMonk`, `MirrorRonin`, `ShadowEmperor`, `Executioner`, `FestivalHost`, `CrystalVein`, `InkHound`, `HarvestMother`, `MaskDuelist`, `RainMask`, `DrownedCaptain`, `Umibozu`, `Hayao`, `OSei`, `HillMask`, `BlankPage`, `LastExecutioner`, `ScribeBoss`, `Thousand`), арену держит `BossArena`.
- Общие правила против спама — в `Boss`: `_reads()` (третий одинаковый удар) и `is_steady()` (твёрд после оглушения). Наследник, который принимает удар в обход `super`, должен брать урон стойке из `_get_poise_damage()`. Проверяет `tests/test_spam.gd`.
- Учебный двор: `training_yard` (`WorldGraph.intro_room`), таблички — `LessonBoard`, решётки — `LessonGate`. Подсказки о боссах — `LessonGuide.BOSS_LESSONS`.
- Свет комнаты — `RoomLight` (лампы в `RoomDresser.LAMPS`), опоры фонарей и помостов — `Supports`, башни ворот и сваи под висящим камнем — `Masonry`: всё строится само при загрузке. Столб над воротами начинать со второй клетки сверху: в первой стоит крыша. Помещению нужен узел `Interior` (`InteriorWall`), иначе внутри видно небо. Это проверяет `test_stone_does_not_hang_from_the_sky`. Надписи в комнате ставить на `z_index` выше 1, иначе свет их затемнит.
- У атаки врага замах не короче 20 тиков (кроме продолжения серии), это проверяет тест. Босс должен проходиться без Эхо и улучшений.
- `BlindMaster` слышит, а не видит: решает по `_listen()`. Новое шумное действие бойца добавить в `_get_noise()`.
- «Разлом души» — `EchoController._try_soul_break()` → `SoulBurst`; `CrackedWall` ломается только ударами Рэя и Эхо подряд.
- «Призрачная стража» — `Echo.is_shielding()` + `EchoController.try_shield()`; `LightWall` гаснет от купола и ставит флаг.
- «Шаг тени» — `MovementController.can_air_jump`. Снос ветром — `drift`, его каждый тик ставит `WindZone`; `MoonGlare` жжёт под открытым небом.
- `MirrorRonin` учит вид удара по ранам, а не по кнопкам. Невидимые враги (`vanish`) обязаны показать замах после появления.
- Путь между святилищами: `Checkpoint` → `Room.travel_requested` → `MapScreen.open_travel()` → `RoomManager.travel()`. Зажжённые святилища — `WorldState.shrines`.
- Волна от удара босса рождается после удара и не ближе 62 px; парированный удар волны не даёт.
- Преграда должна перекрывать проход целиком (`test_barriers_leave_no_way_around`). Обходы прыжками и ловушки ищет `tools/qa/reach.gd`.
- Концовки: `EndingAltar` → `Room.ending_requested` → `EndingScreen`, тексты в `resources/endings/`.
- Настоящий финал: `NamelessBlade` (все воспоминания) → комната `last_heart` → `Executioner` + `ExecutionerEcho` → `LastWord` → `ending_free`. После него в додзё стоит `StillBlade`.
- Бой на двоих: `scenes/versus/versus.tscn` — `VersusGame` (экраны) → `VersusMatch` (раунды) → два `Player`; стороны и цвета раздаёт `VersusSide`. Прогресс не трогает. Честные правила — `DuelRules` в `PlayerCombat.duel`, в обычной игре там null. Ввод — `VersusInputSource`, у каждого своё устройство. Арена симметрична, видимая часть — `ArenaData.VIEW`.
- Игра по сети: `LanLobby` → `LanLink` (связь ENet) и `LanFinder` (поиск) → сцена → `NetScreen` → `NetSession`. Оба устройства считают игру сами, ходят только `InputFrame`; пока нет чужих команд, дерево на паузе. Хозяин шлёт сводку, при расхождении гость берёт слепок `NetSimulation`. Поэтому в логике боя, врагов и комнат нельзя `randf`, `Time`, `_process`, таймеры и порядок, зависящий от устройства.
- Основная история одиночная. У мультиплеера свой сюжет (Акира и Сэн, `docs/STORY.md`): Рэя и тайн основной истории в нём не упоминать.
- Главы на двоих: `CoopChapter` (`resources/coop/`) → `CoopRun` (ход главы, павшие) → `CoopGame`. Враг выбирает игрока в `Enemy._choose_prey()`; не искать игрока через `get_first_node_in_group`. Боссы — `scripts/coop/`. Загадка не должна запирать одного игрока без возврата.
- Без цвета зал делает материал `gray.gdshader` на узлах `Tiles` и `Decor`.
- Сначала все локации, потом исправления: замечания копить в `docs/ROADMAP.md`, раздел «Что исправлять после локаций».
- `Lift` и `FallingCrystal` считают время тиками. Подъёмник — тонкая платформа (слой 2).
- Разговор: `Npc` (список `DialogueData`, берётся первый, где `fits()`) → `Room.dialogue_requested` → `DialogueScreen` (пауза, портрет). Реплика — до 100 знаков, помещается в окно на обоих языках. Портреты — `tools/art/portraits.py`.
- Задание: `QuestData` в `resources/quests/`, порядок — `QuestData.ORDER`; ход — флаги `WorldState` по порядку, отдельного сохранения нет. Новость показывает `QuestKeeper` → `RoomTitle`, список — `JournalScreen`: действие `journal` → `MapScreen.open_journal()` или карта → «Журнал». Пройденные шаги — `get_past_tasks()`. Сенсорная кнопка видна, только если `TouchControls.has_journal` (в играх на двоих заданий нет). Предмет задания — `FlagItem`, украшение по флагу — `FlagDecor`. Награда кузнеца — `PlayerProgression._apply_blade()`.
- Квартал красных фонарей мирный: враги только в `umbrella_yard` и `festival_square`. `FestivalHost`: маска показывает следующий приём, во второй фазе она пустая.
- Погоня: `RideCart` (сама везёт тех, кто стоит) → `VeinChaser` (не убить, удар отталкивает; после конца пути — флаг `vein_run/reached`) → `RailBarrier`; потом бой `CrystalVein`, `SmithAlly` оглушает её молотом. Под полом она неуязвима.
- Меч-зонт: `WeaponData.blocks_shots_around` и `glide_speed` → `MovementController.fall_cap`.
- Рисовые поля (`scenes/rooms/fields/`): `WaterZone` (мелкая вода замедляет бег через `MovementController.wade`, глубокая возвращает на землю), `WaterWheel` (лопасти — тонкие платформы, угол по тикам), `TalkZone` (разговор начинается сам, у него обязан быть флаг `sets`). `Reaper.leaves_with` — флаг, после которого врага нет.
- `Scarecrow` стоит, пока Рэй на него смотрит. `MaskDuelist` наследует `Executioner`: убить её нельзя, на половине здоровья она говорит и уходит, это засчитывается как победа.
- Гавань (`scenes/rooms/harbor/`): `SeaWater` (море: стоит, ходит приливом по тикам или его зовёт босс — `Mode`) каждый тик ставит `MovementController.water_depth`. Держаться на воде умеют все бойцы, нырять — `can_dive` («Дыхание глубины»). `Raft` плавает на поверхности. `DrownedCaptain`: колокол (`is_ringing()`) зовёт прилив, тяжёлый удар его обрывает.
- `RainMask` + `RoofFall`: в конце дуэли крыша рушится, Рэй висит (`MovementController.is_hanging`), пока идёт разговор. У босса, который уходит живым, — `EnemyData.leaves_alive`.
- Выбор в разговоре: `DialogueData.answers` с `answer_flags` и `answer_next`; строки ответов — `DialogueScreen.is_choosing()`. Второй путь задания — `QuestData.other_flags`.
- Тюрьма (`mines/prison`): `PrisonGuard` не бьёт, а просит `Room.restart_requested` — комната начинается заново. Прячет `HideSpot` (только стоящего), отвлекает Эхо. У клетки свет стражей доставать не должен.
- Дзин: `quest_smith/cage` — спасён, `left` — оставлен, `dead` — казнён. Всё, где он появляется, проверяет `cage`.
- Лук: тяжёлый удар (`AttackData.shot`, `arrow_cost`) пускает `BowArrow`, запас — `PlayerCombat.arrows`, у Эхо — из записи. Веера: `AttackData.returns_shots`.
- Конец первой части: `StoryTrigger` (додзё опустело) → `InkJournal` → комната `dojo_ink` → `InkHound` + `MaskAlly` → `PartEnd` → `EndingScreen` (`EndingData.leaves_by` возвращает в игру). Последние слова боссов — флаги `words/…`, в тестах они уже стоят.
- Когти: `AttackData.bleed` (кровь считает `Enemy`), `WeaponData.wall_light` и `wall_heavy` — удары со стены.
- Нагината: `WeaponData.close_range` и `close_damage` — вплотную бьёт слабее.
- Море (`scenes/rooms/sea/`): `SwingDeck` (доски качаются по тикам), `HandsCaller` → `SeaHands`, `DeckBreak` (палуба ломается, реи падают ступенями). После флага `drowning_deck/Umibozu` шторм кончается: `SkyByFlag`, `Rain.calm_flag`, `RegionData.calm_music`.
- `Umibozu`: узел — это рука, лицо открывается, когда сбит кусок покрова (`get_shell_floor()`), имя называет «вверх». Рисует его `UmibozuVisual`: волну кладёт в комнату перед `Tiles`, чтобы доски её закрывали, картинки — `tools/art/umibozu.py`. `Hayao`: полоса — хватка, ниже `get_grip_floor()` её опускает только парирование. Надпись победы — `EnemyData.victory`.
- Порт (`scenes/rooms/asagiri/`): ночь — между флагами `asagiri/night` и `night_pier/Hayao`, людей прячут `Npc.away_from` и `away_until`. `RoofHunter` идёт по следу Рэя. `StillTrial` — стоять и не шевелиться. Кику — ребёнок, хозяйка чайной — Михару.
- Чайные холмы (`scenes/rooms/hills/`): «Бумажное крыло» — `MovementController.can_glide` (прыжок в воздухе и держать), потоки — `WindLift`. `OSei` бережёт `EmptyChair`: удар по стулу её открывает, убить её нельзя. `HillMask` на половине здоровья неодолима, бой кончает сцена `EchoRefusal` (Эхо отказывается бить); помостов на её арене быть не должно. Под открытым небом камень не висит: либо скала до края, либо помост на опорах.
- Бумажный город (`scenes/rooms/paper/`): `PaperPiece` — лист-помост: без имени стирается каплей по `period`, с именем (`word`) есть, только пока прочитана его `NamePlate`. Тушь — `WaterZone.is_ink`. `InkBond` (рвётся клинком) → `Ambush` → `FriendAlly`: друзья ранят через `Enemy.take_help()`, последний удар всегда за Рэем. Погоня — `CrumpleWall`. `BlankPage` носит лица друзей, «Три лица» — `FaceTrick`: фальшивое молчит. Дзин в главе есть, только если `quest_smith/met`, иначе его место занимает Юкари.
- Колодец имён (`scenes/rooms/well/`): `NameNiche` произносит имя (флаг `well_known/…`), `NameShade` с этим `id` останавливает «вверх», если есть `name_aloud`; отпущенная (`well_freed/…`) не возвращается. У каждой тени обязана быть ниша. `TowerFall` — обвал сверху. На арене `Executioner` и наследников помостов быть не должно: он запрыгнет наверх и замрёт. `LostSpirit` — духи в старых местах.
- «Та ночь» (`scenes/rooms/night/`): `QuietNight` каждый тик зовёт `Player.wear()` — облик палача и молчащие кнопки. `MercyTrial`: `Player.is_pressing` видит любой ввод, даже заглушённый. `StoryChain` — длинная сцена из коротких разговоров, каждый ставит свой флаг.
- `ScribeBoss` вычёркивает экран через `Player.forget()` (`Player.Erased`), парирование возвращает последнее. Новую полосу или подсказку проверять через `Player.is_erased()`. `Thousand`: узел — место под головой, ведёт бой по `Step`; друзей зовёт `calls()`, тело рисует `ThousandVisual`.
- Кого увели из додзё, возвращает флаг `paper/gone` (`Npc.away_from`, `away_until`).
- Лица портретов рисует `human()` в `tools/art/portraits.py`: форма задана высотой, свет считается по ней.
- Рассвет (третья часть): регион старый, залит или светлеет по `RegionMood` (флаги `part_two/done` и `tide/…`), вид рисует `MoodView`. Бой на арене — `InkTide` (три волны, начинается заново после смерти), рядом `OldBoss`; темнота в лесу — `TideDark`, огонёк замаха в ней обязан быть виден. На рассвете обычных врагов нет (`RoomManager`). Большой бой без босса объявляют `CombatEvents.battle_started` и `battle_ended`.
- Сердце клинков ждёт `dawn/done` (`EndingAltar.needs`); у старых сохранений его открывает `heart/open`. Сцена после концовки — `EndingData.epilogue`: у `MemoryData` есть `backdrop`, поэтому люди в цвете. Прощания — разговоры `bye_…`, первые в списке у `Npc`.
- «Чай в дорогу» — `Player.has_tea`, пьётся сам, святилище возвращает через `Player.refill()`. Канабо: `AttackData.breaks_guard`.
- Новым связям и комнатам в `world_graph.tres` давать свои id: при совпадении Godot молча берёт последнюю.
- Летящие снаряды врагов — `VoiceOrb` и наследники (`WidowNeedle`), огонь — `FireLantern`, нити — `ThreadStrike`.
- Хватка стены — в `MovementController._update_wall()`, работает и у Эхо. Потолок комнаты ставит `Room._add_lid()`.
- Воспоминания: `MemoryData` в `resources/memories/` и список в `WorldGraph`. Осколок (`MemoryShard`) и свиток (`MemoryScroll`) просят показ через `Room.memory_requested`, показывает `MemoryScene` (игра на паузе). Осколок — находка: увеличить `secret_count` комнаты.
- Улучшения: `UpgradeData` + уровень в `WorldState`, применяет `PlayerProgression`. Общие ресурсы (`EchoStats`) при этом не менять.
- Настройки устройства — `GameSettings.get_current()`, в сохранение прогресса не класть. Кнопки на экране рисует и нажимает `TouchControls`, он же в режиме `editing` — расстановка.
- Сложность — `Difficulty` (выбор в `GameSettings.difficulty`, накладывает `PlayerProgression`): меняет только `PlayerCombat.hurt_scale` и `GuardController.parry_bonus`. Здоровье врагов и игры на двоих не трогает.
- Клавиши и кнопки геймпада — `KeyBindings`: главная меняется, запасные остаются, занятая меняется местами. Новое действие игры добавить в `KeyBindings.ACTIONS`. Имя кнопки в тексте брать из него же, а не писать «J». Полный экран — `WindowKeys`.
- `CombatEvents` — единственный AutoLoad, только для эффектов и звука.
- Звук: `CombatEvents.sound_requested(имя, место)` → `GameSounds`, имена и громкость — в `SoundBank`. Музыка — `MusicPlayer`: поле `music` у региона или комнаты.
- Внешний вид никогда не влияет на логику: `FighterFeedback`, `RoomDresser`, `CombatEffects` только читают. Кадр удара берётся из `AttackRunner.get_frame()`.
- Графика и звук создаются в `tools/art/*.py` (`characters`, `world` — предметы, `scenery` — плитки и фоны, `interface`, `audio`). Перед запуском проверить, что разработчик не заменил файлы своими.
- Бойцов рисует `tools/art/rig.py`: `CLOTH` помнит ткань прошлого кадра по порядку рисования, поэтому число лент внутри анимации не менять. На мелких фигурах (`small`) — без тонких линий. Удар — 12 кадров по 4 на фазу, раскладывает `AttackRunner.get_frame()`.
- «Подробная графика»: `FineArt` подменяет картинки внутри общих `SpriteFrames` листами `FineSheet` из `assets/characters_fine/` и включает родное разрешение экрана. Обычный и подробный лист рисует один запуск `characters.py` (около 5 минут на всех, `--fine` — только подробные): число кадров у них обязано совпадать. Кто берёт кадр без `AnimatedSprite2D`, зовёт `FineArt.refine()`.
- Предметы: `tools/art/world.py` (мелкие) и `buildings.py` (крупные) на холсте `thing.py`, запуск один — `world.py`, 6 секунд. Он пишет и обычные картинки, и общий подробный лист `assets/props_fine/props.png`: `FineArt` подменяет им картинки в видеопамяти, поэтому новый предмет рисовать только через `make()`. Если разработчик заменил картинку своей, убрать её из `props.tres`.
- Анимации собирает `tools/art/frames.py` из `frames.json`. Ряд в тайлсете = тема: пепел, додзё, пещера, лес, город, шахты, снег, дворец, поля, гавань, корабль, порт, бумага, колодец. На тему 8 рядов, раскладка — в начале `RoomDresser`; `tiles_detail.tres` пишет `scenery.py`.
- Фоны — `scenes/world/backgrounds/`, ветер и мерцание огней — `backdrop.gdshader`. Фон держать темнее и бледнее переднего плана, чтобы враги и платформы читались.
- Импорт в одном потоке (`editor/import/use_multiple_threads`): в фоновом первый импорт изредка падал на шрифте проекта.
- Язык: русский текст — он же ключ перевода, английский — `translations/en.po`. Новый или изменённый текст сразу перевести: `tests/test_language.gd` ищет пропуски и лишнее. Готовую надпись Godot переводит сам, собранную из частей — через `tr()` каждой части, рисованную (`draw_string`) — тоже. Выбор языка — `GameSettings.language`.
- Размер текста кратен 8, иначе пиксельный шрифт мылится.
- `Fighter` и `Player` только связывают компоненты. Новая логика — отдельным узлом.
- `RoomManager` держит одну комнату; куда ведут выходы, решает `WorldGraph`.
- Прогресс: `SaveManager` держит `WorldState` и пишет его через `SaveStorage`. Новое поле прогресса — в `to_dict()` и `from_dict()` со значением по умолчанию; смена смысла старого поля — `VERSION` и `_migrate()`.
- Объекты комнаты берут прогресс из `(owner as Room).state`, ключ находки — `Room.get_key(node)`: имена таких узлов не менять.
- Карта (`MapView`) рисуется из `WorldGraph` и `WorldState`, картинок карты нет.
- При смерти теряется часть осколков, их можно вернуть на месте гибели, — решение разработчика.
- Ресурсы (`RoomData` и др.) неизменны. Прогресс игрока — только в сохранении.

## Сборка Android

`godot --headless --path . --export-debug Android build/kage.apk`. Сборки запускать только по очереди: одновременные портят друг другу `project.binary`, и игра не открывается. После сборки запустить её хотя бы раз. Ключи, пароли и APK не коммитить. Windows: `--export-release Windows build/windows/KAGE.exe`. Linux: `--export-release Linux build/linux/KAGE.x86_64`. Для itch.io — `docs/ITCH.md`, текст страницы — `store/itch.md`. Для магазина — настройка `Google Play` (AAB), она должна совпадать с `Android` во всём, кроме формата; номер версии (`version/code`) менять в обеих. Выпуск — `docs/RELEASE.md`, материалы — `store/`.

## Проверка

Наборы тестов: `tests/test_*.gd`, список — в `tests/test_runner.gd`. После новых `class_name` или ассетов сначала импорт, затем тесты:

```bash
godot --headless --path . --import
godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn
```

Быстрее — запустить наборы одновременно, по одному на процесс: `... res://tests/test_runner.tscn -- world` (`foundation`, `combat`, `echo`, `world`, `slice`, `mobile`, `look`, `forest`, `city`, `mines`, `mountain`, `empire`, `finale`, `story`, `weapons`, `relics`, `guide`, `spam`, `versus`, `net`, `coop`, `quests`, `fields`, `harbor`, `ink`, `asagiri`, `hills`, `paper`, `well`, `dawn`, `language`). Общие помощники новых регионов — `tests/region_suite.gd`. Один тест: `-- coop:test_имя`. Тест падает и от ошибки движка (`ErrorCatcher`): лямбда в `any` и `filter` с типом `Enemy` ломается на исчезнувшем враге. Случайные нажатия во всех комнатах — `tools/qa/monkey.gd`. Сеть проверяют два настоящих процесса (`tests/net_partner.gd`).

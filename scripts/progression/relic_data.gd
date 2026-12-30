class_name RelicData
extends Resource
## Реликвия: меняет стиль боя, пока надета. Что именно она делает, решают
## PlayerCombat, EchoController и RelicKeeper по id, а число берут из value.

const FOLDER := "res://resources/relics/"

const TSUBA := &"cracked_tsuba"
const ASH := &"home_ash"
const BELL := &"mute_bell"
const THREAD := &"red_thread"
const CUP := &"empty_cup"
const FEATHER := &"raven_feather"
const BEADS := &"pilgrim_beads"
const MASK := &"mask_shard"
const GRAIN := &"last_grain"
const LETTER := &"unsent_letter"
const REEL := &"kite_reel"
const SEAT := &"empty_seat"

@export var id: StringName
@export var display_name: String
@export var description: String
## Регион, где искать, пока реликвия не найдена.
@export var hint: String
@export var icon: Texture2D
## Сила действия: доля, множитель или здоровье — сказано в описании.
@export var value: float = 0.0
## Удар, который наносит сама реликвия.
@export var attack: AttackData


static func find(relic_id: StringName) -> RelicData:
	return load("%s%s.tres" % [FOLDER, relic_id]) as RelicData

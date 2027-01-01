class_name SoundBank
extends RefCounted
## Список звуков и их громкость в децибелах. Имя — файл из assets/audio/sfx.
## Чтобы заменить звук, положите новый файл .wav под тем же именем.

const FOLDER := "res://assets/audio/sfx/"
const VOLUMES: Dictionary[StringName, float] = {
	&"swing_light": -13.0, &"swing_heavy": -10.0, &"swing_enemy": -13.0,
	&"swing_twin": -13.0, &"swing_nodachi": -9.0, &"swing_chain": -11.0,
	&"hit_light": -7.0, &"hit_heavy": -4.0, &"block": -8.0, &"parry": -5.0,
	&"hurt": -6.0, &"death": -4.0, &"enemy_death": -8.0,
	&"step_stone_0": -20.0, &"step_stone_1": -20.0, &"step_stone_2": -20.0,
	&"step_wood_0": -18.0, &"step_wood_1": -18.0, &"step_wood_2": -18.0,
	&"jump": -15.0, &"land": -14.0, &"dodge": -11.0,
	&"echo_record": -11.0, &"echo_appear": -8.0, &"echo_vanish": -12.0, &"echo_swap": -7.0,
	&"pickup": -9.0, &"ability": -5.0, &"checkpoint": -7.0, &"upgrade": -7.0,
	&"lever": -7.0, &"gate": -9.0, &"plate": -10.0, &"warning": -12.0,
	&"boss_roar": -3.0, &"boss_slam": -4.0, &"wave": -14.0,
	&"voice": -12.0, &"voice_burst": -11.0, &"master_tap": -5.0,
	&"memory": -6.0,
	&"fire": -12.0, &"thread": -10.0, &"thread_snap": -7.0,
	&"wall_crack": -8.0, &"soul_break": -4.0,
	&"shield": -9.0, &"beam": -10.0, &"light_off": -6.0, &"crystal_fall": -9.0,
	&"iron_crack": -4.0, &"toll": -6.0,
	&"air_jump": -11.0, &"gust": -14.0, &"ice_break": -9.0, &"raven": -11.0, &"mirror_learn": -7.0,
	&"vanish": -9.0, &"arrow": -10.0, &"moon_burn": -9.0, &"choice": -5.0,
	&"drum": -4.0, &"rumble": -7.0, &"cart": -9.0, &"cart_stop": -9.0, &"wood_break": -8.0,
	&"straw": -11.0, &"splash": -12.0, &"lullaby": -8.0, &"blade_break": -5.0, &"water_wheel": -16.0,
	&"tide": -9.0, &"ship_bell": -7.0, &"spout": -8.0, &"roof_crack": -8.0, &"roof_break": -3.0, &"grab": -6.0, &"swing_claws": -11.0,
	&"swing_fan": -11.0, &"swing_fan_heavy": -9.0, &"bow_shot": -9.0, &"arrow_stuck": -10.0, &"ink": -7.0, &"hound": -6.0, &"howl": -4.0,
	&"sea_roar": -4.0, &"sea_sigh": -7.0, &"name_bell": -5.0, &"disarm": -5.0, &"swing_kanabo": -8.0, &"tea": -9.0, &"mast_crack": -4.0,
	&"paper_rise": -9.0, &"paper_hit": -8.0, &"wing_open": -13.0, &"osei_cry": -9.0, &"osei_open": -5.0, &"refusal": -3.0,
	&"ink_drop": -14.0, &"write_name": -8.0, &"crumple_roar": -4.0, &"bond_cut": -6.0, &"biwa": -7.0, &"face_change": -8.0,
	&"call_name": -7.0, &"tower_fall": -3.0, &"strike_out": -6.0, &"dragon_roar": -2.0, &"knock": -6.0, &"tide_out": -5.0,
	&"ui_move": -14.0, &"ui_confirm": -10.0,
}


static func get_stream(sound: StringName) -> AudioStream:
	assert(VOLUMES.has(sound), "Звука нет в списке: %s" % sound)
	return load(FOLDER + sound + ".wav")

extends Node

const SAVE_PATH: String = "user://save_data.cfg"

var day_progress: float = 0.12
var catch_count: int = 0
var fish_caught: int = 0
var fish_streak: int = 0
var sorties_cleared: int = 0
var campaign_stage: int = 0
var ending_seen: bool = false
var arrival_mode: String = "default"
var post_sortie_pending: bool = false
var moho_debrief_pending: bool = false
var study_sessions: int = 0
var sakura_mode: bool = false
var overgrown_mode: bool = false
var title_dismissed: bool = false
var session_active: bool = false
var last_sortie_outcome: String = ""
var roast_buff_active: bool = false


func _ready() -> void:
	load_progress()


func has_save_file() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func consume_roast_buff() -> bool:
	if not roast_buff_active:
		return false
	roast_buff_active = false
	save_progress()
	return true


func save_progress() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("campaign", "campaign_stage", maxi(campaign_stage, 0))
	cfg.set_value("campaign", "sorties_cleared", maxi(sorties_cleared, 0))
	cfg.set_value("campaign", "ending_seen", ending_seen)
	cfg.set_value("campaign", "fish_caught", maxi(fish_caught, 0))
	cfg.set_value("campaign", "roast_buff_active", roast_buff_active)
	cfg.save(SAVE_PATH)


func load_progress() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(SAVE_PATH)
	if err != OK:
		return
	campaign_stage = maxi(int(cfg.get_value("campaign", "campaign_stage", 0)), 0)
	sorties_cleared = maxi(int(cfg.get_value("campaign", "sorties_cleared", 0)), 0)
	ending_seen = bool(cfg.get_value("campaign", "ending_seen", false))
	fish_caught = maxi(int(cfg.get_value("campaign", "fish_caught", 0)), 0)
	catch_count = fish_caught
	roast_buff_active = bool(cfg.get_value("campaign", "roast_buff_active", false))


func reset_progress() -> void:
	campaign_stage = 0
	sorties_cleared = 0
	ending_seen = false
	fish_caught = 0
	catch_count = 0
	fish_streak = 0
	roast_buff_active = false
	day_progress = 0.12
	sakura_mode = false
	overgrown_mode = false
	post_sortie_pending = false
	moho_debrief_pending = false
	arrival_mode = "default"
	last_sortie_outcome = ""
	save_progress()


func reset_for_sortie_victory() -> void:
	day_progress = 0.48
	sorties_cleared += 1
	campaign_stage += 1
	arrival_mode = "from_sortie"
	post_sortie_pending = true
	last_sortie_outcome = "victory"
	if sorties_cleared >= 2:
		overgrown_mode = true
		sakura_mode = false
	save_progress()


func mark_emergency_recall() -> void:
	last_sortie_outcome = "recall"


func get_next_sortie_scene() -> String:
	var stage_idx: int = posmod(maxi(campaign_stage, 0), 5)
	match stage_idx:
		1:
			return "res://scenes/ep3_cavern_test.tscn"
		2:
			return "res://scenes/ep4_worm_sortie.tscn"
		4:
			return "res://scenes/ep8_acid_sortie.tscn"
		_:
			return "res://scenes/magma_wastes.tscn"

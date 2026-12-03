extends CanvasLayer
## Heads-up display. It only LISTENS to GameEvents - nothing calls into it,
## so it can be removed or replaced without touching gameplay code.

var _wave := 0
var _kills := 0
var _enemies := 0
var _last_hp := -1.0
var _banner_timer := 0.0
var _hurt_flash := 0.0

@onready var hp_bar: ProgressBar = $HPBar
@onready var info_label: Label = $InfoLabel
@onready var banner: Label = $Banner
@onready var lock_hint: Label = $LockHint
@onready var damage_overlay: ColorRect = $DamageOverlay


func _ready() -> void:
	GameEvents.player_health_changed.connect(_on_player_health_changed)
	GameEvents.player_died.connect(_on_player_died)
	GameEvents.wave_started.connect(_on_wave_started)
	GameEvents.enemy_count_changed.connect(_on_enemy_count_changed)
	GameEvents.enemy_killed.connect(_on_enemy_killed)
	GameEvents.mouse_state_changed.connect(_on_mouse_state_changed)
	GameEvents.show_message.connect(_show_banner)
	banner.visible = false
	_refresh_info()


func _process(delta: float) -> void:
	_hurt_flash = maxf(0.0, _hurt_flash - delta)
	damage_overlay.color.a = _hurt_flash * 0.5
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			banner.visible = false


func _show_banner(text: String, duration: float) -> void:
	banner.text = text
	banner.visible = true
	_banner_timer = duration


func _refresh_info() -> void:
	info_label.text = "Wave %d     Kills %d     Enemies %d" % [_wave, _kills, _enemies]


func _on_player_health_changed(current: float, maximum: float) -> void:
	hp_bar.max_value = maximum
	hp_bar.value = current
	if _last_hp >= 0.0 and current < _last_hp:
		_hurt_flash = 0.45
	_last_hp = current


func _on_player_died() -> void:
	lock_hint.visible = false
	_show_banner(
		"YOU DIED\nWave %d   -   %d kills\nPress R to try again" % [_wave, _kills], 99999.0
	)


func _on_wave_started(wave: int) -> void:
	_wave = wave
	_show_banner("WAVE %d" % wave, 1.8)
	_refresh_info()


func _on_enemy_count_changed(count: int) -> void:
	_enemies = count
	_refresh_info()


func _on_enemy_killed() -> void:
	_kills += 1
	_refresh_info()


func _on_mouse_state_changed(active: bool, _steer_mode: bool) -> void:
	lock_hint.visible = not active

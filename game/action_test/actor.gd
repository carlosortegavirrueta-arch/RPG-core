class_name ActionTestActor
extends Area2D
## A hero, enemy or crate in the test scene. It owns its reactions, not the rules.

signal defeated

const _DEFEATED_ALPHA := 0.25

@export var data: CharacterData
@export var color := Color.WHITE

var stats: StatSheet

@onready var _body: ColorRect = $Body
@onready var _health_bar: ProgressBar = $HealthBar
@onready var _health_label: Label = $HealthBar/Label
@onready var _marker: Label = $TargetMarker


func _ready() -> void:
	stats = data.create_stat_sheet()
	_body.color = color
	$NameLabel.text = data.display_name
	set_targeted(false)

	stats.stat_changed.connect(_update_health_bar.unbind(2))
	stats.get_stat(Stats.HEALTH).reduced.connect(_on_health_reduced)
	stats.get_stat(Stats.HEALTH).depleted.connect(_on_health_depleted.unbind(1))
	_update_health_bar()


func set_targeted(is_targeted: bool) -> void:
	_marker.visible = is_targeted


func is_defeated() -> bool:
	return stats.get_value(Stats.HEALTH) <= 0.0


# The stats are already restored. Being defeated follows from them, so nothing is read here.
func load_state(_state: Dictionary) -> void:
	if is_defeated():
		monitorable = false
		modulate.a = _DEFEATED_ALPHA


func _update_health_bar() -> void:
	var health := stats.get_value(Stats.HEALTH)
	var max_health := stats.get_value(Stats.MAX_HEALTH)
	_health_bar.max_value = max_health
	_health_bar.value = health
	_health_label.text = "%d / %d" % [health, max_health]


func _on_health_reduced(_amount: float, cause: StatChangeCause) -> void:
	if not cause.is_hit:
		return
	var tween := create_tween()
	_body.color = Color.WHITE
	tween.tween_property(_body, ^"color", color, 0.25)


func _on_health_depleted() -> void:
	set_deferred(&"monitorable", false)
	set_targeted(false)
	create_tween().tween_property(self, ^"modulate:a", _DEFEATED_ALPHA, 0.4)
	defeated.emit()

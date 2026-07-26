extends Control

## The wall. Picks a learner - a (student_id, class_id) pair, because edbase's
## identity is class-scoped - then draws every badge in the catalogue grouped by
## tier, with the earned ones lit up.
##
## This app never awards a badge. edbase evaluates and records awards; the wall
## reads and displays. Two systems both deciding would race on edbase's
## "once per student per class" unique index.

const BADGES_PATH := "res://data/badges.csv"
const AWARDS_PATH := "res://data/awards.csv"

@export var tile_scene: PackedScene
@export var columns := 5

var store := BadgeStore.new()
var learners: Array[Dictionary] = []
var current := {}

@onready var learner_picker: OptionButton = %LearnerPicker
@onready var summary: Label = %Summary
@onready var tiers_box: VBoxContainer = %Tiers
@onready var problems: Label = %Problems


func _ready() -> void:
	learner_picker.item_selected.connect(_on_learner_selected)
	%ReloadButton.pressed.connect(reload)
	reload()


func reload() -> void:
	store.load_from(BADGES_PATH, AWARDS_PATH)

	if store.load_errors.is_empty():
		problems.hide()
	else:
		problems.show()
		problems.text = "\n".join(store.load_errors)
		for e in store.load_errors:
			push_warning(e)

	var previous: String = "%s|%s" % [current.get("class_id", ""), current.get("student_id", "")]
	learners = store.learners()

	learner_picker.clear()
	var restore := -1
	for i in learners.size():
		var l := learners[i]
		learner_picker.add_item("%s  ·  %s" % [l["class_code"], l["student_name"]])
		if "%s|%s" % [l["class_id"], l["student_id"]] == previous:
			restore = i

	if learners.is_empty():
		current = {}
	else:
		var index := restore if restore != -1 else 0
		current = learners[index]
		learner_picker.select(index)

	_render()


func _on_learner_selected(index: int) -> void:
	if index >= 0 and index < learners.size():
		current = learners[index]
		# keep the button in step when selection is changed in code, not by click
		learner_picker.select(index)
		_render()


func _render() -> void:
	for child in tiers_box.get_children():
		child.queue_free()
		tiers_box.remove_child(child)

	if current.is_empty():
		summary.text = "No awards found in data/awards.csv"
		return

	var parts: Array[String] = []
	for tier in BadgeStore.TIER_ORDER:
		var all_in_tier := store.badges_in_tier(tier)
		if all_in_tier.is_empty():
			continue
		parts.append("%s %d/%d" % [
			BadgeStore.TIER_LABELS[tier], store.earned_count(current, tier), all_in_tier.size()])
		_add_tier(tier, all_in_tier)

	summary.text = "student_id %s in class %s        %s" % [
		current["student_id"], current["class_code"], "     ".join(parts)]


func _add_tier(tier: String, tier_badges: Array[Dictionary]) -> void:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 12)

	var heading := Label.new()
	heading.text = "%s  —  %d of %d" % [
		BadgeStore.TIER_LABELS[tier], store.earned_count(current, tier), tier_badges.size()]
	heading.add_theme_font_size_override("font_size", 24)
	section.add_child(heading)

	var grid := GridContainer.new()
	grid.columns = maxi(1, columns)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	section.add_child(grid)

	# Add the section to the tree BEFORE instancing tiles into it. A tile only
	# runs _ready() - and so only resolves its @onready node references - once it
	# is actually in the scene tree, and it is only in the tree if its parent is.
	tiers_box.add_child(section)

	for badge in tier_badges:
		var tile: BadgeTile = tile_scene.instantiate()
		grid.add_child(tile)
		tile.setup(badge, store.award_for(current, badge["badge_key"]))

class_name BadgeTile
extends PanelContainer

## One badge on the wall.
##
## Unearned badges are shown as faded silhouettes carrying their hint, rather
## than hidden. That is deliberate: the locked tiles are the goal-setting
## mechanism, so a student can see what is available and how to get it.

const EARNED_ALPHA := 1.0
const LOCKED_ALPHA := 0.34

@onready var initial: Label = %Initial
@onready var disc: Panel = %Disc
@onready var title: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var stamp: Label = %Stamp


func setup(badge: Dictionary, award: Dictionary) -> void:
	var earned := not award.is_empty()

	title.text = badge["name"]
	initial.text = badge["name"].substr(0, 1).to_upper()

	var colour := Color(badge["colour"]) if badge["colour"] != "" else Color("#4F78DB")
	var disc_style := StyleBoxFlat.new()
	disc_style.bg_color = colour if earned else Color(0.42, 0.45, 0.53)
	disc_style.set_corner_radius_all(34)
	disc.add_theme_stylebox_override("panel", disc_style)

	if earned:
		subtitle.text = BadgeStore.describe_evidence(award)
		stamp.text = "teacher" if award["awarded_by"] == "teacher" else "auto"
		stamp.show()
		tooltip_text = "%s\n\n%s\n\nAwarded %s by %s" % [
			badge["name"], badge["blurb"], award["ts"].substr(0, 10), award["awarded_by"]]
	else:
		subtitle.text = badge["hint"]
		stamp.hide()
		tooltip_text = "%s\n\n%s\n\nNot yet earned.\nHow: %s" % [
			badge["name"], badge["blurb"], badge["hint"]]

	modulate.a = EARNED_ALPHA if earned else LOCKED_ALPHA

class_name BadgeStore
extends RefCounted

## Loads the badge catalogue and the award records, and joins them on badge_key.
##
##   data/badges.csv   what badges EXIST      (definitions - mirror of edbase's in-code dict)
##   data/awards.csv   who EARNED what, when  (mirror of edbase's badge_awards table)
##
## edbase owns the real records; this wall is a display client and never writes
## an award. These files are the offline cache and the dev fixture - the shape
## deliberately matches badge_awards so the sync endpoint can drop straight in.
##
## Identity is CLASS-SCOPED, matching edbase: a student is (student_id, class_id),
## not student_id alone. The same person in two classes is two students here, and
## that is edbase's model, not an accident of ours.

const TIER_BADGE := "badge"
const TIER_CREDENTIAL := "credential"
const TIER_HIGHLIGHT := "highlight"

const TIER_ORDER: Array[String] = [TIER_BADGE, TIER_CREDENTIAL, TIER_HIGHLIGHT]
const TIER_LABELS := {
	TIER_BADGE: "Badges",
	TIER_CREDENTIAL: "Credentials",
	TIER_HIGHLIGHT: "Highlights",
}

const BADGE_COLUMNS := ["badge_key", "tier", "name", "emoji", "blurb", "hint",
	"group", "award_mode", "colour", "ord"]
const AWARD_COLUMNS := ["badge_key", "student_id", "class_id", "student_name",
	"class_code", "evidence", "awarded_by", "ts"]

var badges: Array[Dictionary] = []
var awards: Array[Dictionary] = []
var load_errors: Array[String] = []


func load_from(badges_path: String, awards_path: String) -> void:
	badges.clear()
	awards.clear()
	load_errors.clear()

	for row in _read_csv(badges_path, BADGE_COLUMNS):
		if row["badge_key"] == "":
			continue
		if not TIER_ORDER.has(row["tier"]):
			load_errors.append("Badge '%s' has unknown tier '%s'" % [row["badge_key"], row["tier"]])
			continue
		badges.append(row)

	badges.sort_custom(func(a, b): return int(a["ord"]) < int(b["ord"]))

	var known := {}
	for b in badges:
		known[b["badge_key"]] = true

	var seen_grants := {}
	for row in _read_csv(awards_path, AWARD_COLUMNS):
		if row["badge_key"] == "" or row["student_id"] == "":
			continue
		if not known.has(row["badge_key"]):
			load_errors.append("Award refers to unknown badge '%s'" % row["badge_key"])
			continue
		# edbase enforces once per (badge_key, student_id, class_id) with a unique
		# index. Mirror that check here so a bad cache is visible, not silent.
		var grant_key := "%s|%s|%s" % [row["badge_key"], row["student_id"], row["class_id"]]
		if seen_grants.has(grant_key):
			load_errors.append("Duplicate award %s - edbase allows one per student per class" % grant_key)
			continue
		seen_grants[grant_key] = true
		awards.append(row)


## Distinct (class_id, student_id) pairs, since identity is class-scoped.
func learners() -> Array[Dictionary]:
	var seen := {}
	for a in awards:
		var key := "%s|%s" % [a["class_id"], a["student_id"]]
		if not seen.has(key):
			seen[key] = {
				"student_id": a["student_id"],
				"class_id": a["class_id"],
				"student_name": a["student_name"],
				"class_code": a["class_code"],
			}
	var out: Array[Dictionary] = []
	for v in seen.values():
		out.append(v)
	out.sort_custom(func(a, b):
		if a["class_code"] == b["class_code"]:
			return a["student_name"] < b["student_name"]
		return a["class_code"] < b["class_code"])
	return out


func badges_in_tier(tier: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in badges:
		if b["tier"] == tier:
			out.append(b)
	return out


func award_for(learner: Dictionary, badge_key: String) -> Dictionary:
	for a in awards:
		if (a["badge_key"] == badge_key
				and a["student_id"] == learner["student_id"]
				and a["class_id"] == learner["class_id"]):
			return a
	return {}


func earned_count(learner: Dictionary, tier: String) -> int:
	var n := 0
	for b in badges_in_tier(tier):
		if not award_for(learner, b["badge_key"]).is_empty():
			n += 1
	return n


## Human-readable line from the evidence JSON, without exploding on bad data.
static func describe_evidence(award: Dictionary) -> String:
	var raw: String = award.get("evidence", "")
	if raw != "":
		var parsed = JSON.parse_string(raw)
		if parsed is Dictionary:
			if parsed.has("note"):
				return str(parsed["note"])
			if parsed.has("path"):
				return "Completed %s" % parsed["path"]
			if parsed.has("commits"):
				# JSON numbers parse as float; show 4, not 4.0
				return "%d commits pushed" % int(parsed["commits"])
	var when: String = award.get("ts", "")
	return "Awarded %s" % when.substr(0, 10) if when != "" else "Awarded"


# ---------------------------------------------------------------------------

func _read_csv(path: String, expected: Array) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []

	if not FileAccess.file_exists(path):
		load_errors.append("File not found: %s" % path)
		return rows

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		load_errors.append("Could not open %s (error %d)" % [path, FileAccess.get_open_error()])
		return rows

	# get_csv_line() handles the quoted JSON in the evidence column; split(",") would not.
	var header := file.get_csv_line()
	var columns: Array[String] = []
	for h in header:
		columns.append(h.strip_edges().to_lower())

	for want in expected:
		if not columns.has(want):
			load_errors.append("%s is missing the '%s' column" % [path, want])

	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() == 0 or (line.size() == 1 and line[0].strip_edges() == ""):
			continue
		if line[0].strip_edges().begins_with("#"):
			continue
		var row := {}
		for want in expected:
			var i := columns.find(want)
			row[want] = line[i].strip_edges() if i != -1 and i < line.size() else ""
		rows.append(row)

	return rows

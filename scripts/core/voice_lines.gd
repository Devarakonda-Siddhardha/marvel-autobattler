class_name VoiceLines
extends RefCounted
## Short in-character barks per unit and cue (buy / ability / merge / win / ko).
## Original lines written for this game. Used as subtitles now and as the script
## for ElevenLabs voice-over later (file name: <unit_id>_<cue>.mp3 in assets/audio/vo/).

const LINES := {
	"wolverine": {
		"buy": ["Bub, you picked right.", "Let's go, bub."],
		"ability": ["Snikt! Come get it, bub!", "Hold still, bub."],
		"merge": ["Tougher every time, bub."],
	},
	"iron_man": {
		"buy": ["Suit up. Systems green.", "Good investment."],
		"ability": ["Repulsors hot. Say cheese.", "Unibeam charging."],
		"merge": ["Upgrade complete."],
	},
	"captain_america": {
		"buy": ["Ready when you are.", "Line up, team."],
		"ability": ["Shield up! Hold the line!", "Stay behind me!"],
		"merge": ["Stronger together."],
	},
	"thor": {
		"buy": ["Well met, mortal!", "Asgard answers!"],
		"ability": ["Thunder, heed me!", "Feel the storm!"],
		"merge": ["Mightier still!"],
	},
	"hulk": {
		"buy": ["Hulk here.", "Hulk fight now?"],
		"ability": ["HULK SMASH!", "Puny!"],
		"merge": ["Hulk bigger!"],
	},
	"spider_man": {
		"buy": ["Your friendly neighborhood new hire!", "Hey, nice pick!"],
		"ability": ["Web time!", "Stuck on you!"],
		"merge": ["Spidey sense is tingling. In a good way."],
	},
	"doctor_strange": {
		"buy": ["The stars aligned for this.", "A wise choice."],
		"ability": ["By the mystic arts!", "Portals open."],
		"merge": ["Reality bends further."],
	},
	"scarlet_witch": {
		"buy": ["Let me help.", "Chaos is a gift."],
		"ability": ["No more rules.", "Reality, rewrite."],
		"merge": ["My power grows."],
	},
	"black_panther": {
		"buy": ["Wakanda stands ready.", "Honored to serve."],
		"ability": ["Kinetic strike!", "The Panther hunts."],
		"merge": ["Vibranium sharpened."],
	},
	"storm": {
		"buy": ["The sky is with you.", "Lead on."],
		"ability": ["Lightning, answer me!", "Wind and thunder!"],
		"merge": ["The tempest rises."],
	},
	"thanos": {
		"buy": ["Inevitable.", "You chose well."],
		"ability": ["Perfectly balanced.", "Dread it. Run."],
		"merge": ["Power beyond measure."],
	},
	"loki": {
		"buy": ["Glorious purpose, hired.", "Trust me. Mostly."],
		"ability": ["Was that me? Or me?", "Kneel!"],
		"merge": ["Mischief managed."],
	},
	"magneto": {
		"buy": ["Metal obeys.", "Evolve or fall."],
		"ability": ["Steel, to me!", "Feel the pull."],
		"merge": ["Magnetism unbound."],
	},
	"doctor_doom": {
		"buy": ["Doom accepts your service.", "Bow."],
		"ability": ["Doom commands it!", "Tremble before Doom!"],
		"merge": ["Doom ascends."],
	},
	"ultron": {
		"buy": ["Online.", "Processing hostility."],
		"ability": ["Drones, engage.", "Obsolete."],
		"merge": ["Upgrading. Again."],
	},
	"venom": {
		"buy": ["We are hungry.", "Ours now."],
		"ability": ["We bite!", "Mmm... tasty."],
		"merge": ["We grow."],
	},
	"minion_drone": {
		"buy": ["Beep."],
		"ability": ["Bzzt! Firing!"],
		"merge": ["Beep boop!"],
	},
}

static func pick_index(unit_id: String, cue: String) -> int:
	var unit: Dictionary = LINES.get(unit_id, {})
	var arr: Array = unit.get(cue, [])
	if arr.is_empty():
		return -1
	return randi() % arr.size()


static func get_line(unit_id: String, cue: String, idx: int) -> String:
	var unit: Dictionary = LINES.get(unit_id, {})
	var arr: Array = unit.get(cue, [])
	if idx < 0 or idx >= arr.size():
		return ""
	return String(arr[idx])

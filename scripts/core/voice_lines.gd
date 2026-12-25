class_name VoiceLines
extends RefCounted
## Short in-character barks per unit and cue (buy / ability / merge / win / ko).
## Original lines written for this game. Used as subtitles now and as the script
## for ElevenLabs voice-over later (file name: <unit_id>_<cue>.mp3 in assets/audio/vo/).

const LINES := {
	"wolverine": {
		"buy": ["Sharp pick, friend.", "Let's carve a path."],
		"ability": ["Blades out! Hold still!", "Three cuts, no waiting!"],
		"merge": ["Tougher every round."],
	},
	"iron_man": {
		"buy": ["Armor online. Systems green.", "Good investment."],
		"ability": ["Lens charged. Smile!", "Beam firing!"],
		"merge": ["Upgrade complete."],
	},
	"captain_america": {
		"buy": ["Ready when you are.", "Line up, team."],
		"ability": ["Buckler up! Hold the line!", "Stay behind me!"],
		"merge": ["Stronger together."],
	},
	"thor": {
		"buy": ["Well met, friend!", "The storm answers!"],
		"ability": ["Thunder, heed me!", "Feel the tempest!"],
		"merge": ["Mightier still!"],
	},
	"hulk": {
		"buy": ["Mossback here.", "Smash now?"],
		"ability": ["RAAAH! Ground breaks!", "Too small!"],
		"merge": ["Bigger now!"],
	},
	"spider_man": {
		"buy": ["New recruit, reporting in!", "Hey, nice pick!"],
		"ability": ["Threads away!", "Tangled up!"],
		"merge": ["Quick feet, sharper aim."],
	},
	"doctor_strange": {
		"buy": ["The signs agreed with you.", "A wise choice."],
		"ability": ["Sigils, awaken!", "Gateway open."],
		"merge": ["The pattern deepens."],
	},
	"scarlet_witch": {
		"buy": ["Let me help.", "Chaos suits me."],
		"ability": ["Rules? Not here.", "Reality, bend."],
		"merge": ["My power grows."],
	},
	"black_panther": {
		"buy": ["Honored to serve.", "The hunt begins."],
		"ability": ["Paw strike!", "Silent, then sudden."],
		"merge": ["Sharper claws."],
	},
	"storm": {
		"buy": ["The wind is with you.", "Lead on."],
		"ability": ["Lightning, answer me!", "Wind and thunder!"],
		"merge": ["The sky rises."],
	},
	"thanos": {
		"buy": ["You chose well.", "Kneel, and serve."],
		"ability": ["The void takes all.", "Run. It won't help."],
		"merge": ["Power beyond measure."],
	},
	"loki": {
		"buy": ["Hired. Mostly loyal.", "Trust me. A little."],
		"ability": ["Which one was real?", "Kneel!"],
		"merge": ["Mischief managed."],
	},
	"magneto": {
		"buy": ["Metal obeys.", "Evolve or fall."],
		"ability": ["Steel, to me!", "Feel the pull."],
		"merge": ["Magnetism unbound."],
	},
	"doctor_doom": {
		"buy": ["The Regent accepts your service.", "Bow."],
		"ability": ["I command it!", "Tremble!"],
		"merge": ["The Regent ascends."],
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
	"blink_runner": {
		"buy": ["Blink and you'll miss me.", "Track cleared. Let's fly."],
		"ability": ["Three strikes before you breathe!", "Mach barrage online!"],
		"merge": ["Faster than yesterday."],
	},
	"solar_archer": {
		"buy": ["Quiver full of starfire.", "Spot me a clear lane."],
		"ability": ["Draw, flare, release!", "Light up the volley!"],
		"merge": ["Brighter shafts, truer aim."],
	},
	"frost_sentinel": {
		"buy": ["Cold steel holds the line.", "Ready to freeze the field."],
		"ability": ["Lock them in rime!", "Winter closes in!"],
		"merge": ["Thicker ice, firmer guard."],
	},
	"pyro_nova": {
		"buy": ["Give me room to burn.", "Keep the sun in sight."],
		"ability": ["Going supernova!", "Brace for the flare!"],
		"merge": ["The core burns hotter."],
	},
	"psion_blade": {
		"buy": ["I see their weak flank.", "Edge honed, mind quiet."],
		"ability": ["Cut through the veil!", "Already behind you!"],
		"merge": ["Sharper focus, cleaner strike."],
	},
	"star_knight": {
		"buy": ["Stand beneath the banner.", "The watch endures."],
		"ability": ["Starlight, shield my allies!", "Hold beneath the fall!"],
		"merge": ["The warden stands taller."],
	},
	"shadow_reaper": {
		"buy": ["Dusk pays well.", "Point me at the weary."],
		"ability": ["Harvest their vigor!", "Night takes its tithe!"],
		"merge": ["The shadow deepens."],
	},
	"titan_colossus": {
		"buy": ["Artillery standing by.", "Walls fall when I step."],
		"ability": ["Locking orbital grid!", "Skyfall incoming!"],
		"merge": ["Heavy caliber engaged."],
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

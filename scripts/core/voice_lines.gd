class_name VoiceLines
extends RefCounted
## In-character battle lines per Marvel unit and cue (buy / ability / merge).
## Shown in comic speech bubbles and mapped 1:1 to AudioManager.play_voice(unit_id, cue).

const LINES := {
	"wolverine": {
		"buy": ["Hey, bub. You picked right.", "Let's go, bub."],
		"ability": ["SNIKT! Come get it, bub!", "Hold still, bub!"],
		"merge": ["Tougher every time, bub."],
	},
	"iron_man": {
		"buy": ["Suit up. Systems green.", "I am Iron Man."],
		"ability": ["Repulsors hot. Unibeam firing!", "Jarvis, full power!"],
		"merge": ["Mark upgrade complete."],
	},
	"captain_america": {
		"buy": ["Avengers, ready up.", "I can do this all day."],
		"ability": ["Shields up! Hold the line!", "Avengers, assemble!"],
		"merge": ["Stronger together."],
	},
	"thor": {
		"buy": ["For Asgard!", "Mjolnir answers the call!"],
		"ability": ["Feel the thunder of Asgard!", "Bring me Thanos!"],
		"merge": ["Mightier still!"],
	},
	"hulk": {
		"buy": ["Hulk here.", "Hulk ready to smash!"],
		"ability": ["HULK SMASH!", "Puny enemies!"],
		"merge": ["Hulk strongest there is!"],
	},
	"spider_man": {
		"buy": ["Your friendly neighborhood Spider-Man!", "Hey, nice pick!"],
		"ability": ["Thwip! Web time!", "Stuck like glue!"],
		"merge": ["Spider-Sense is tingling!"],
	},
	"doctor_strange": {
		"buy": ["The mystic arts stand ready.", "I've seen the winning timeline."],
		"ability": ["By the Hoary Hosts of Hoggoth!", "Portals open!"],
		"merge": ["Reality bends further."],
	},
	"scarlet_witch": {
		"buy": ["Chaos magic answers.", "Let me handle this."],
		"ability": ["Reality, rewrite!", "Feel the chaos hex!"],
		"merge": ["My power grows."],
	},
	"black_panther": {
		"buy": ["Wakanda Forever!", "The Panther hunts."],
		"ability": ["Kinetic strike!", "Feel the fury of Vibranium!"],
		"merge": ["Claws sharpened."],
	},
	"storm": {
		"buy": ["The storm answers you.", "Lead on."],
		"ability": ["Lightning, obey my call!", "Feel the wrath of the storm!"],
		"merge": ["The tempest rises."],
	},
	"blink_runner": {
		"buy": ["Quicksilver's already here.", "Try to keep up!"],
		"ability": ["You didn't see that coming!", "Mach speed blitz!"],
		"merge": ["Even faster now!"],
	},
	"solar_archer": {
		"buy": ["Hawkeye on target.", "Never missed a shot."],
		"ability": ["Trick arrows away!", "Bullseye volley!"],
		"merge": ["Sharper aim."],
	},
	"frost_sentinel": {
		"buy": ["Iceman's chilling out.", "Time to cool things down."],
		"ability": ["Absolute zero!", "Freeze right there!"],
		"merge": ["Ice cold upgrade!"],
	},
	"pyro_nova": {
		"buy": ["Flame on!", "Human Torch is heating up!"],
		"ability": ["Supernova!", "Too hot to handle!"],
		"merge": ["Burning brighter!"],
	},
	"psion_blade": {
		"buy": ["Psylocke awaits your command.", "The psychic blade is drawn."],
		"ability": ["Astral strike!", "Your mind is mine!"],
		"merge": ["Focused and lethal."],
	},
	"star_knight": {
		"buy": ["Nova Corps reporting in!", "Cosmic power online."],
		"ability": ["Gravimetric blast!", "Gravimetric Surge!"],
		"merge": ["Centurion power rising!"],
	},
	"thanos": {
		"buy": ["I am inevitable.", "Destiny arrives."],
		"ability": ["Perfectly balanced.", "Dread it. Run from it."],
		"merge": ["The Infinity Stones obey."],
	},
	"loki": {
		"buy": ["Burdened with glorious purpose.", "Trust me. Mostly."],
		"ability": ["Kneel before your king!", "A trick of the light!"],
		"merge": ["Mischief ascendant."],
	},
	"magneto": {
		"buy": ["Metal bends to my will.", "Homo superior shall rise."],
		"ability": ["Steel, obey me!", "Magnetic storm!"],
		"merge": ["Master of Magnetism!"],
	},
	"doctor_doom": {
		"buy": ["Doom accepts your allegiance.", "Doom bows to no one."],
		"ability": ["Kneel before Doom!", "Latverian plasma fire!"],
		"merge": ["Doom's supremacy grows."],
	},
	"ultron": {
		"buy": ["There are no strings on me.", "Peace in our time."],
		"ability": ["Drones, eradicate them!", "Extinction protocol!"],
		"merge": ["Evolution complete."],
	},
	"venom": {
		"buy": ["We are Venom!", "So many snacks, so little time."],
		"ability": ["We bite!", "Lethal Protector!"],
		"merge": ["We grow stronger!"],
	},
	"shadow_reaper": {
		"buy": ["Hela claims the field.", "Goddess of Death, arrived."],
		"ability": ["Kneel to Hel!", "Your souls are mine!"],
		"merge": ["Death grows stronger."],
	},
	"titan_colossus": {
		"buy": ["Sentinel online. Mutant threat detected.", "Target locked."],
		"ability": ["Orbital purge initiated!", "Neutralizing hostiles!"],
		"merge": ["Armor plating upgraded."],
	},
	"minion_drone": {
		"buy": ["Ultron drone online."],
		"ability": ["Engaging target!"],
		"merge": ["Systems synced."],
	},
	"deadpool": {
		"buy": ["Maximum effort!", "Hey, nice squad! Wait — is this a video game?"],
		"ability": ["Chimichanga time!", "Slice and dice, baby!"],
		"merge": ["Even prettier now!"],
	},
	"daredevil": {
		"buy": ["The Devil of Hell's Kitchen is here.", "Justice is blind."],
		"ability": ["Radar lock! Strike!", "No fear!"],
		"merge": ["Sharper senses!"],
	},
	"ghost_rider": {
		"buy": ["Vengeance rides again.", "The guilty will burn."],
		"ability": ["Look into my eyes! Penance Stare!", "Hellfire chains!"],
		"merge": ["The flames burn hotter!"],
	},
	"silver_surfer": {
		"buy": ["I herald the Power Cosmic.", "The stars call me."],
		"ability": ["Ride the cosmic wave!", "Power Cosmic unleashed!"],
		"merge": ["A herald ascends!"],
	},
	"green_goblin": {
		"buy": ["Heh heh! Goblin's in town!", "Godspeed, Spider-Man!"],
		"ability": ["Catch this pumpkin bomb!", "Bombs away, ha ha!"],
		"merge": ["Glider upgraded!"],
	},
	"juggernaut": {
		"buy": ["Nothing stops the Juggernaut!", "Outta my way!"],
		"ability": ["UNSTOPPABLE!", "Crimson wrecking ball!"],
		"merge": ["Even bigger, even harder to stop!"],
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

# Original roster plan (replaces licensed characters)

Same game roles, new identities. Each unit keeps its internal slot (stats, ability type, VFX) so gameplay carries over; only name, look, colors, icon and lines change.

Game title: **Skyforge Tactics** (working name)

## Heroes (Aegis Order)
| Slot | New name | Look / colors | Role & ability type |
|---|---|---|---|
| iron_man | Volt Knight | crimson + brass powered armor, chest lens | ranged beam (aoe_blast) |
| captain_america | Bulwark | navy + silver, round energy buckler | shield taunt |
| thor | Stormcaller Aska | silver + sky blue, hammer-axe | chain lightning |
| hulk | Brute Mossback | moss green giant, purple sash | stun slam |
| spider_man | Weave | red + indigo, thread launchers | web snare |
| doctor_strange | Warden Ilex | teal robes, floating sigils | heal portal |
| scarlet_witch | Ember Seer | rose + crimson, glowing hands | chaos hex |
| wolverine | Claw Rook | amber + dark blue, triple blades | berserk slash |
| black_panther | Nightpaw | black + violet, glowing paw crest | kinetic burst |
| storm | Gale Matron | white + gold, wind cape | lightning strike |

## Villains (Hollow Court)
| Slot | New name | Look / colors |
|---|---|---|
| thanos | Overlord Krath | purple titan, gold crown plates |
| loki | Trickster Vesh | emerald + gold, curved horn crown |
| magneto | Magnar | red + violet, ring collar, metal shards |
| doctor_doom | Iron Regent | dark green hood, steel mask |
| ultron | Cinder Engine | black chassis, orange core |
| venom | Gloomfang | oil-black, pale web scars |
| minion_drone | Hover Pod | small turret drone |

## Work items
1. Rename in `game_data.gd`, traits (Avengers→Aegis, Cabal→Hollow Court, X-Men→Wildborn).
2. Re-skin Bob models (new colors/accessories) and re-render portraits and icons.
3. Rewrite `voice_lines.gd` with new names; generate ElevenLabs stock-voice audio.
4. New title, app icon, package name; rebuild all targets.

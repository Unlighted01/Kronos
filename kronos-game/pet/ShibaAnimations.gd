extends RefCounted
## Shared authored timings. Events are presentation cues, never inventory mutations.
const CLIPS := {
	"idle": [["motion_0_0", 1.8], ["motion_0_1", 0.4], ["motion_0_0", 1.3], ["motion_0_2", 0.12]],
	"blink": [["motion_0_0", 0.3], ["motion_0_2", 0.12], ["motion_0_0", 0.4]],
	"walk": [["motion_1_0", 0.14, "footstep"], ["motion_1_1", 0.14], ["motion_1_2", 0.14, "footstep"], ["motion_1_3", 0.14]],
	"turn": [["motion_0_0", 0.14], ["expression_3_0", 0.12], ["motion_0_0", 0.16, "face_opposite"]],
	"sit": [["motion_2_0", 0.18], ["motion_2_1", 1.1], ["motion_2_2", 0.12], ["motion_2_1", 0.8]],
	"sleep": [["sleep_0_0", 0.35], ["sleep_0_1", 1.0], ["sleep_0_2", 1.0]],
	"wake": [["sleep_0_1", 0.3], ["sleep_0_0", 0.25], ["sleep_0_3", 0.6], ["motion_0_0", 0.3]],
	"anticipate": [["motion_0_0", 0.18], ["motion_3_0", 0.28]],
	"jump": [["motion_3_0", 0.18], ["motion_3_1", 0.24, "takeoff"]],
	"fall": [["motion_3_2", 0.35]],
	"land": [["motion_3_3", 0.16, "land"], ["motion_3_0", 0.13], ["motion_0_0", 0.3]],
	"pet": [["expression_2_0", 0.35, "pet_reaction"], ["expression_2_1", 0.4], ["motion_2_3", 0.3]],
	"eat": [["expression_1_1", 0.3], ["expression_1_2", 0.18, "bite"], ["expression_1_3", 0.22], ["expression_2_1", 0.3, "swallow"]],
	"chew": [["expression_1_2", 0.18], ["expression_1_3", 0.22]],
	"happy": [["expression_2_2", 0.25, "happy"], ["expression_3_2", 0.22], ["expression_3_3", 0.18], ["motion_0_3", 0.6]],
	"play_bow": [["expression_2_3", 0.45], ["expression_1_0", 0.35], ["motion_0_3", 0.5]],
	"food_look": [["expression_1_1", 0.3], ["expression_1_3", 0.3]],
	"sip": [["expression_1_3", 0.2, "lick"], ["expression_1_2", 0.15], ["expression_2_1", 0.3, "swallow"]],
	"lick": [["expression_1_2", 0.15], ["expression_1_3", 0.25]]
}
const LOOPS := ["idle", "walk", "sit", "sleep", "chew", "fall"]
const MOTION_ONLY := ["idle", "blink", "walk", "sit", "anticipate", "jump", "fall", "land"]

static func clips() -> Array:
	return CLIPS.keys()

static func duration(name: String) -> float:
	var total := 0.0
	for step: Array in CLIPS.get(name, []):
		total += float(step[1])
	return total

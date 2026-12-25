extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "mini_golf_3d"
const TITLE := "Mini Golf 3D"
const GOAL := "Sink the ball on every hole in as few strokes as you can."
const HOW := [
	"Drag anywhere with one finger to turn the camera round the ball: sideways turns it (the dotted arrow, your aim, turns with it), up and down tilts it. ◀ ▶ fine-tune the aim.",
	"Set how hard to putt on the Power meter at the bottom (touch or drag it; the arrow grows with it), then press the green HIT.",
	"A soft light pillar marks the cup, so you can find it from the tee.",
	"Anything between the camera and the ball turns see-through, so you can always see your ball.",
	"Each hole has a par: the strokes a good round takes. Under par is a birdie (1 under), an eagle (2 under) or better.",
	"Ramps need a firm putt; too hard and the ball bounces back down. Mushroom bumpers bounce it away. Windmill sails, spinning bars and googly-eyed blocks knock it around: time your putt.",
	#"Boost pads fling the ball through a loop-de-loop. Sand slows it right down. A pond or a fall into the clouds costs a stroke and puts the ball back where it last stopped.",
	"Boost pads push the ball the way their arrows point: one carries it round a loop-de-loop, another launches it over a gap. A firmer putt comes out of the loop faster.",
	"Sand slows the ball right down. A pond or a fall off the course costs a stroke and puts the ball back where it last stopped.",
	"Pirate Cove: roll the ball onto the pad behind a cannon and it is fired across to the next island. A hole with a blinking ring is a tunnel: roll over it gently and the ball pops out by the arrow. Blue currents push a rolling ball sideways. Barrels and crabs stand in the way.",
	"A ball going too fast skips over the cup. After 10 strokes the ball is picked up.",
	"↩ Mulligan takes your last putt back. A hole you took a putt back on, or restarted, counts no birdie or hole in one, and that round sets no record.",
	"⏸ pauses; Resume on the Home screen carries on the round where the ball lies.",
]
const TIPS := [
	"Gentle wins near the cup: a ball that just reaches it drops in.",
	"On a raised green, a medium putt beats a full one.",
	"Watch the windmill sails go round once before you putt through the tunnel.",
	"On the narrow plank, a slow straight putt beats a fast one.",
	"Cross a current with a firm putt: a slow ball is carried a long way.",
]
#const STATS := ["Best round", "Holes in one", "Birdies or better", "Rounds played"]
# One best per course ("Best round: " + the course's name, mini_golf_3d_engine.gd COURSES). The old
# "Best round" counted nine holes and is no longer shown.
#const STATS := ["Best round: Candy Clouds", "Holes in one", "Birdies or better", "Rounds played"]
const STATS := ["Best round: Candy Clouds", "Best round: Pirate Cove", "Holes in one", "Birdies or better", "Rounds played"]

## Learning hook (STANDARDS §15): one shows on the Home screen's
## "Did you know?" card. Checked facts only.
const FACTS := [
	"To get round a loop, a ball must still be moving fast enough at the top that gravity alone can keep it on the track.",
	"A rolling ball keeps some of its energy in the spin, so it climbs a ramp less high than a sliding block launched at the same speed.",
]

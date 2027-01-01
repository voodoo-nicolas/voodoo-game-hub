extends RefCounted

## Beached (id beached2): the animals she can meet and the odd things hidden on the island (owner 2027-01-01: "Add in
## `easter eggs´, and make sure its whimsycal, cynical, humorous, or logical!").
## ANIMALS: tap one and she says something true about it (the facts are checked; keep them true). The first time it goes
## in the journal ("Animals met").
## ODD: hidden things, found by doing something silly or sensible. `clue` is the journal's hint for the next one.
## What is found is kept in engine.flags ("met" / "odd"); the triggers are in beached2_game.gd (`_odd`).

const ANIMALS := {
	"gull": {"en": "Seagull", "fact": "Gulls can drink sea water: glands above their eyes take the salt out. Show-offs."},
	"pelican": {"en": "Pelican", "fact": "A pelican's bill holds more than its belly does. We have that in common."},
	"sandpiper": {"en": "Sandpiper", "fact": "Sandpipers chase each wave out for the food it uncovers, then run from the next one. I know jobs like that."},
	"flamingo": {"en": "Flamingo", "fact": "Flamingos are pink because of what they eat. I must be mostly coconut by now."},
	"toucan": {"en": "Toucan", "fact": "A toucan's beak is light as foam, and it cools the bird down. A radiator with opinions."},
	"parrot": {"en": "Parrot", "fact": "Parrots mostly use one foot, like we use one hand. This one is left-footed and right about everything."},
	"hummingbird": {"en": "Hummingbird", "fact": "A hummingbird's heart can beat over a thousand times a minute. Mine too, near sharks."},
	"owl": {"en": "Owl", "fact": "An owl can turn its head about 270 degrees. It saw everything I did today."},
	"clownfish": {"en": "Clownfish", "fact": "Every clownfish is born male, and the boss of the group turns female. No paperwork."},
	"reef": {"en": "Reef fish", "fact": "Fish swim in schools so a hunter cannot pick just one. I am a school of one. Great."},
	"puffer": {"en": "Pufferfish", "fact": "A scared pufferfish gulps water until it is a ball. I do that with coconuts."},
	"stingray": {"en": "Stingray", "fact": "Rays hide under the sand. Shuffle your feet and they leave. It works on visitors too."},
	"turtle": {"en": "Sea turtle", "fact": "Sea turtles cross oceans and come back to the beach where they hatched. Out of ALL the beaches."},
	"shark": {"en": "Shark", "fact": "Sharks are older than trees. Be polite to your elders. From a distance."},
	"dolphin": {"en": "Dolphin", "fact": "Dolphins sleep with half their brain at a time. I manage whole days like that."},
	"whale": {"en": "Whale", "fact": "A whale's spout is breath, not water. Years of fish breath, straight up."},
	"jellyfish": {"en": "Jellyfish", "fact": "Jellyfish: no brain, no heart, no bones, five hundred million years of success. Draw your own conclusions."},
	"hermit": {"en": "Hermit crab", "fact": "Hermit crabs line up by size to swap shells. The only housing market that works."},
	"lizard": {"en": "Lizard", "fact": "Lizards do push-ups to show who is boss. There is one in every gym."},
	"butterfly": {"en": "Butterfly", "fact": "Butterflies taste with their feet. I tried it. Sand. All of it: sand."},
}

const ODD := [
	{"id": "gary", "en": "Gary", "clue": "Somebody on this beach never says a word. Say hello."},
	{"id": "duck", "en": "A very lost duck", "clue": "Something yellow drifts past now and then. It squeaks."},
	{"id": "crown", "en": "His Majesty", "clue": "One crab in ten thinks it runs the place."},
	{"id": "knock", "en": "Someone is home", "clue": "Listen at the big rock. Then listen again. Keep listening."},
	{"id": "gravity", "en": "Gravity check", "clue": "Is gravity still on? Better test it. Thirty times should do."},
	{"id": "dance", "en": "The crab dance", "clue": "Jump, crouch, jump, crouch, jump, crouch. The crabs are watching."},
	{"id": "stare", "en": "Eye contact", "clue": "Do nothing at all for three minutes. See who blinks."},
	{"id": "late", "en": "Three in the morning", "clue": "Visit at an hour when sensible people sleep."},
	{"id": "calendar", "en": "Special occasion", "clue": "Some days of the year are not like the others."},
	{"id": "name", "en": "I know that name", "clue": "Some names have been stranded before."},
	{"id": "answer", "en": "The answer", "clue": "Keep picking up pebbles. At some number it all makes sense."},
	{"id": "sticks", "en": "Mostly tree", "clue": "How many sticks can one person carry? More than that."},
	{"id": "boots", "en": "A pair", "clue": "One boot is rubbish. Two boots are footwear."},
	{"id": "sea_level", "en": "Rising seas", "clue": "Throw ten stones in the sea. For science."},
	{"id": "buoy", "en": "Small print", "clue": "After a storm, something red floats out there. It has a sign."},
	{"id": "sundial", "en": "Half past dark", "clue": "Ask the sundial for the time. At night."},
	{"id": "barrel", "en": "Peak efficiency", "clue": "Drink from the rain catcher while it rains on you."},
	{"id": "flag", "en": "Rescue services", "clue": "Check on the SOS flag. Somebody might have answered."},
]

## What she says when it happens, in order: the first ones lead up to it, the last one stays.
const SAYS := {
	"gary": ["Hello, rock. I shall call you Gary.", "Gary says nothing. Gary gets me.", "Gary thinks we should see other rocks.", "I told Gary a secret. He took it like a stone.",
		"Gary blinked. ...Gary blinked?"],
	"duck": ["A rubber duck! In 1992 a ship really lost 28,000 bath toys. One of them found me."],
	"crown": ["Your Majesty. I can't eat royalty. Carry on."],
	"knock": ["The rock is breathing. Probably the wind. Probably.", "I knocked. Something knocked back.", "Three knocks. I did two.", "I said \"who is it?\" It said \"who is asking?\""],
	"gravity": ["Thirty jumps. Gravity still works. Somebody had to check."],
	"dance": ["The crabs are dancing. I don't know what I did. I'm not stopping."],
	"stare": ["You're still there, aren't you? I can see you too, you know. Big face. In the sky."],
	"late": ["It's three in the morning. I have an excuse: I'm stranded. What's yours?"],
	"answer": ["Forty-two pebbles. That should answer everything."],
	"sticks": ["One hundred sticks. At this point I am technically a tree."],
	"boots": ["A second boot! That's a pair. Both left. Of course."],
	"sea_level": ["Ten stones in. Sea level: unchanged. I'll need more stones."],
	"buoy": ["There's a sign on the buoy: \"You have reached the end of the world. Please turn around.\""],
	"sundial": ["The sundial says: dark."],
	"barrel": ["Drinking rain out of a barrel, in the rain. Peak efficiency."],
	"flag": ["A plane! It wrote in the sky: \"NICE FLAG\"."],
}

## Names that have been stranded before (lower case, no accents needed) and what she says to them.
const NAMES := {
	"robinson": "Robinson. Ah, the classic. At least he had goats.",
	"crusoe": "Crusoe. No pressure, then.",
	"friday": "Friday! Finally. What a week.",
	"viernes": "Friday! Finally. What a week.",
	"nobody": "Who is stranded? Nobody. Problem solved.",
	"nadie": "Who is stranded? Nobody. Problem solved.",
	"ulysses": "Ulysses. Ten years to get home. Great. Encouraging.",
	"odysseus": "Ulysses. Ten years to get home. Great. Encouraging.",
	"ulises": "Ulysses. Ten years to get home. Great. Encouraging.",
	"gary": "Gary? That's the rock's name. This will get confusing.",
	"admin": "Username: admin. Permission to leave the island: denied.",
	"karen": "I would like to speak to the manager of this island.",
}

## Month-day -> what she says on that day; "fri13" = any Friday the 13th.
const DAYS := {
	"1-1": "New year, same beach. My resolution: less sand. It's not going well.",
	"2-14": "Valentine's Day. I got Gary a smaller rock.",
	"4-1": "April Fools! The rescue ship is here. ...Still hurts.",
	"10-31": "Halloween. I went as a castaway. Very convincing.",
	"12-25": "Merry Christmas! I got sand. Again.",
	"fri13": "Friday the 13th. Careful, or I might get stranded on an island.",
}

static func odd(id: String) -> Dictionary:
	for o in ODD:
		if o.id == id:
			return o
	return {}

## Today's special day for a local date ("" = an ordinary one). `d`: Time.get_datetime_dict_from_system().
static func day_key(d: Dictionary) -> String:
	var k := "%d-%d" % [int(d.month), int(d.day)]
	if DAYS.has(k):
		return k
	return "fri13" if int(d.day) == 13 and int(d.weekday) == Time.WEEKDAY_FRIDAY else ""

static func name_line(typed: String) -> String:
	return str(NAMES.get(typed.strip_edges().to_lower(), ""))

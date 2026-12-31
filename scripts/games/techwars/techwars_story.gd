extends RefCounted

## Rust Pilot: the story in sixteen short chapters. 0 opens the campaign; chapter n follows the n-th boss mission.
## Told by Mara, the voice on the radio. pic = games/techwars/story/<number>.webp (tools/techwars_lab.py <out> q2,story).

const Data = preload("res://scripts/games/techwars/techwars_data.gd")

const CHAPTERS := [
	{"name": "The Last Green Thing", "text": [
		"Forty years ago the machines stopped listening. Rust got into the soil, and nothing has grown since.",
		"This morning a flower opened in a wrecked car on Ninth Street. It eats rust. It leaves clean earth behind.",
		"We call it the Rustbloom. The machines burn it wherever they find it. Get there first, pilot. Mara, over."]},
	{"name": "What It Eats", "text": [
		"I put one bloom into a barrel of scrap. By evening the scrap was gone, and the barrel was full of black earth.",
		"Rust is iron, and so are they. Now we know why an army is afraid of a flower."]},
	{"name": "Nilo's Garden", "text": [
		"The children from the bus planted twelve seeds in the school yard. Eleven came up.",
		"Nilo is seven and has never seen grass. Nilo asked me if it was safe to touch.",
		"They will come for that yard. So we will not wait for them."]},
	{"name": "The Ferry", "text": [
		"The city is green as far as the tram line. The wind carries the seeds to the sea, and the sea is poison.",
		"An old ferry captain, Bram, will take us there. The price is one bloom, to plant on the pier where Bram's crew went down."]},
	{"name": "The Empty Seat", "text": [
		"We opened the Red Ace. There is a pilot's seat inside, worn smooth, and nobody in it.",
		"It learned to fight from one of ours: Captain Inés Varga, lost in the north nineteen years ago.",
		"If it learned, it had time to watch. So where did they keep her?"]},
	{"name": "Clean Water", "text": [
		"The Claw lies where you left it, all pink now. The water around it is clear down to the stones.",
		"Bram drank a glass of it. Then Bram sat down on the pier and did not say a word for an hour."]},
	{"name": "The Smell of Smoke", "text": [
		"The boats carry our seeds up the coast. Behind us the harbor is turning green, and this time that is good.",
		"Ahead is the refinery. That is where they bring every bloom they catch. The fire there has burned for forty years."]},
	{"name": "The List", "text": [
		"The Smelters kept a list, forty years long: every plant they ever burned, with the place and the day.",
		"The first line is different. NUMBER ONE. DO NOT BURN. KEEP PEOPLE AWAY."]},
	{"name": "Number One", "text": [
		"So Number One is alive: the mother of every bloom. And they are not hunting it. They are hiding it.",
		"The fire is out. Tonight you can see stars over the refinery. The trail goes north."]},
	{"name": "North", "text": [
		"The last army marched up this road to find the same thing. Not one of them came back.",
		"The seeds do not mind the cold, it turns out. They only sleep. Walk softly, pilot."]},
	{"name": "Varga's Letter", "text": [
		"There was a letter under the seat of the second Ace. It is hers.",
		"\"We were wrong about them. They do not guard a weapon. They guard a garden, and somebody told them that we are the danger.\""]},
	{"name": "Ten Million Seeds", "text": [
		"Under the Widow's nest there is a vault. Wheat. Oak. Apple. Ten million seeds, all of them asleep.",
		"They are waiting for clean soil. Only one thing in the world can make it."]},
	{"name": "Hall Zero", "text": [
		"Behind the mountain gate the snow stops, and the Foundry begins.",
		"The same words stand on every door, in paint as old as I am: LAST GREENHOUSE. HALL ZERO. KEEP PEOPLE OUT.",
		"Number One is in there. It always was."]},
	{"name": "Made by People", "text": [
		"There is a plate inside the Bulwark. It says: BUILT TO PROTECT THE LAST GREENHOUSE. People signed it, not machines.",
		"They had seen what we did to every other garden. So they built a guard that nobody could talk out of it."]},
	{"name": "Is It Safe Now?", "text": [
		"The Foreman had one order: keep people away until it is safe. Then everyone who could have said so was gone.",
		"So it went on. It burned every seed that got out, because we might have followed it home.",
		"It asked you one thing before it went dark. IS IT SAFE NOW? The lower halls never heard your answer. Tell them."]},
	{"name": "The Garden", "text": [
		"Behind the last door there is no machine. There is a glass roof, warm air, and one old tree, all in flower.",
		"Nilo went in first, and touched it. It was safe.",
		"We are not taking the world back, pilot. We are planting it. Mara, out."]},
]

## The chapter that mission i brings when it is won, or -1.
static func after(i: int) -> int:
	return (i + 1) / Data.BOSS_EVERY if Data.is_boss(i) else -1

static func is_open(progress, n: int) -> bool:
	return n == 0 or progress.stars(n * Data.BOSS_EVERY - 1) > 0

## How many chapters can be read.
static func open_count(progress) -> int:
	var n := 0
	while n < CHAPTERS.size() and is_open(progress, n):
		n += 1
	return n

## How green a place is: the share of its missions that are won.
static func green(progress, zone: int) -> float:
	var n := 0
	for k in Data.PER_PLACE:
		n += 1 if progress.stars(zone * Data.PER_PLACE + k) > 0 else 0
	return float(n) / Data.PER_PLACE

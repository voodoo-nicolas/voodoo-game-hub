extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).
## Written from the 3D game's code (turned2_world.gd, turned2_hud.gd): the same slice as Turned 2D, Prologue
## and Day 1. No learning hook: a gothic story has no natural one (STANDARDS §15).

const ID := "turned2"
const TITLE := "Turned"
const GOAL := "1900. You wake up thirsty, with two marks on your neck. Find out what happened, and stay out of the sun."
const HOW := [
	"Hold the phone sideways. The stick (lower left) walks; hold the Run button to run. Drag anywhere else to turn the view, two fingers bring it nearer or further. A says what it does: Examine, Read, Take, Talk, Go in.",
	"On a computer: WASD or the arrows walk, Shift held down runs, the mouse (or Q and R) turns the view and its wheel brings it nearer, E does what the sign says, C sneaks, Tab opens the notebook, M the map, Esc pauses.",
	"With a gamepad: the left stick walks, the right stick turns the view and comes nearer when you press it in. A does what the sign says, B sneaks, hold X or LB to run. Y opens the map, View the notebook, Start pauses. In the notebook LB and RB change the pages and B closes it.",
	"At first only A works. Follow what it says; the rest comes when you are ready to walk.",
	"A golden light marks what you are looking for, and the line at the top says what it is. The compass shows which way: walk towards the gold mark. Tap the compass (M on a computer) to see the map of the city.",
	"Search the bedroom for clues. Each one goes in the notebook. Look at yourself in the bathroom mirror.",
	"Outside, the sun burns you: your Health (red bar) drops. Stand in the shade of an awning, a tree or a wall and it slowly comes back.",
	"If Health runs out you wake in the nearest shade with half your Health back and a quarter of your Blood gone.",
	"In the alley something new wakes up: Sneak. You walk slower and quieter, and people notice you later.",
	"The game saves when you leave the house, in the alley, and every time you pause. Resume starts from there.",
]
const TIPS := [
	"Plan your way from shade to shade. The shadows on the ground are real: if you stand in one, you are safe.",
	"Inside a house the sun cannot reach you. Your own front door is always open.",
	"A scarf on the piano stool hides the marks from people who do not already know.",
	"Everyone in the street has something to say. Walk up to them.",
	"If the picture is slow, choose a lower quality in Options, Picture.",
]
const STATS := ["Times died", "Clues found"]

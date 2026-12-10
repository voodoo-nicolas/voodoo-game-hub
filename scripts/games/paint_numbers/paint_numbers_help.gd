extends RefCounted

## How to Play text and stats for GameInfo (scripts/common/game_info.gd).

const ID := "paint_numbers"
const TITLE := "Paint by Numbers"
const GOAL := "Paint every square in its numbered colour and reveal the picture."
const HOW := [
	"Every square shows the number of its colour. The numbered colours are along the bottom.",
	"Tap a colour, then tap one square with its number: every connected square of that colour fills in at once. The squares of the picked number are tinted blue so they are easy to find.",
	"A square painted in the wrong colour shows a red line and counts as a mistake: paint it again with the right colour.",
	"A colour shows ✓ when all its squares are done. The picture is finished when every square is right.",
	"Stars: 3 with no mistakes, 2 with up to 3, 1 otherwise.",
	"▶ Next picture plays the first one you haven't painted. 🖼 Gallery shows them all (grey until painted).",
	"🪣 Fill this colour paints every square of the picked number (3 helps; one comes back 24 hours after the last use).",
	"⏸ pauses; Resume on the Landing carries on the same picture.",
]
const TIPS := [
	"Start with the colour that has the most squares.",
	"Drag along rows: it is quicker than tapping each square.",
]
const STATS := ["Pictures painted", "Perfect pictures", "Gallery complete", "Games played"]
const NO_TIER_BADGES := ["Gallery complete"]

const ACHIEVEMENTS := [
	{"id": "first_picture", "icon": "🖌", "title": "First Picture", "key": "Pictures painted", "at": 1, "xp": 15},
	{"id": "steady_hand", "icon": "🎯", "title": "Steady Hand", "key": "Perfect pictures", "at": 10, "xp": 30},
	{"id": "full_gallery", "icon": "🖼", "title": "Full Gallery", "key": "Gallery complete", "at": 22, "xp": 50},
]

## Learning hook (STANDARDS §15): checked facts only.
const FACTS := [
	"Screens make every colour from tiny dots of red, green and blue light.",
	"Pointillist painters such as Georges Seurat built pictures out of small dots of pure colour that the eye mixes from a distance.",
]

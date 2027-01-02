extends RefCounted

## Turned (3D): what she wears (owner 2027-01-02: 'once your back at your house, make it so you can change your clothes, to a variety of outfits').
## The wardrobe in her bedroom opens the scene "wardrobe" (turned2_dialogues.json); each answer is "stage:wear_<id>". The cuts and the
## cloth come from tools/turned2_people.py. Out of doors the stranger's coat goes over everything until the story no longer needs it
## (the greenhouse); after that she may leave it on its chair.

## id -> [the figure, its model, its painted cloth, what the notebook calls it]
const ALL := {
	"": ["you", "you", "you", "My brown waistcoat, a cream blouse and the dark skirt."],
	"blue": ["you_blue", "you", "you_blue", "The blue stripes, with a white blouse. It is the colour I wore to the seaside."],
	"green": ["you_green", "you_green", "you_green", "The bottle-green walking suit, with the brass buttons."],
	"grey": ["you_grey", "you_green", "you_grey", "The dove-grey travelling suit. It has not travelled far."],
	"red": ["you_red", "you", "you_red", "The burgundy dress. Nobody sees a stain on it."],
	"black": ["you_black", "you", "you_black", "Mourning black. I have not decided for whom."],
}

static func known(id: String) -> bool:
	return ALL.has(id)

static func name_of(e) -> String:
	return str(ALL.get(e.outfit, ALL[""])[3]) if e != null else ""

## The figure she is now: in the coat out of doors, in her own clothes at home.
static func figure(e, indoors_at_home: bool) -> String:
	if not indoors_at_home and e.journal.has("coat") and not e.coat_off:
		return "you_coat"
	return str(ALL.get(e.outfit, ALL[""])[0])

## The model and the painted cloth of a figure of hers (any other figure has files of its own name).
static func files(fig: String) -> Array:
	for id in ALL:
		if ALL[id][0] == fig:
			return [ALL[id][1], ALL[id][2]]
	return [fig, fig]

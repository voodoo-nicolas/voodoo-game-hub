extends RefCounted

## The Hunt: its lists. Regions and what lives there, rifles, gear, goals, organs. No code that plays.
## The bodies (shape, bones, where the organs lie) come from tools/hunt_species.py by the same animal id.
##
## size 1..5 = how big a rifle it takes (RIFLES[..].power). `find` = how rare it is: 3 often .. 1 seldom.
## sight / nose / ear = metres at which it notices a hunter who stands / whose wind it gets / who walks.
## herd = [least, most]. walk / run in m/s. danger = how likely it turns on you when hurt or crowded (0..1).
## legal false = protected: never shoot it. Every protected animal looks a little like one you may take.
## fact = one line for the Field Guide. Checked by web search 2026-12-29 (every number and date, and): elk, coyote, wisent, viscacha,
## capybara, guanaco, puma, jaguar, rabbit, wallaby, dingo, kangaroo, buffalo, tolai and Cape hare, sika, tahr, tiger, panda,
## Ussuri boar, reindeer, snow sheep, brown bear, Amur leopard, muskox, kudu, zebra, elephant, giraffe, lion; where heart and
## lungs lie. The other lines are general knowledge, not looked up one by one.

## Shown on the loading screen: raise it with every build that is handed out (pack 5 was the old game).
const VERSION := "v7 test 1"

const ANIMALS := {
	# North America
	"jackrabbit": {"name": "Jackrabbit", "size": 1, "pts": 40, "find": 3, "herd": [1, 2], "sight": 55, "nose": 30, "ear": 26, "walk": 1.0, "run": 13.0, "danger": 0.0, "home": "open", "kg": 3, "fact": "A jackrabbit is a hare. Its long ears give off heat and keep it cool."},
	"coyote": {"name": "Coyote", "size": 2, "pts": 110, "find": 2, "herd": [1, 2], "sight": 120, "nose": 150, "ear": 60, "walk": 1.5, "run": 14.0, "danger": 0.0, "home": "open", "kg": 14, "fact": "A coyote runs with its tail low. A wolf holds it straight out."},
	"whitetail": {"name": "White-tailed Deer", "size": 2, "pts": 120, "find": 3, "herd": [2, 4], "sight": 110, "nose": 140, "ear": 55, "walk": 1.1, "run": 13.0, "danger": 0.0, "home": "edge", "kg": 70, "fact": "It lifts its white tail like a flag to warn the others."},
	"black_bear": {"name": "Black Bear", "size": 3, "pts": 260, "find": 1, "herd": [1, 1], "sight": 75, "nose": 200, "ear": 50, "walk": 1.0, "run": 12.0, "danger": 0.35, "home": "forest", "kg": 130, "fact": "No shoulder hump and a straight face: that tells it from a grizzly."},
	"elk": {"name": "Elk", "size": 3, "pts": 240, "find": 2, "herd": [2, 5], "sight": 130, "nose": 160, "ear": 60, "walk": 1.2, "run": 14.0, "danger": 0.05, "home": "edge", "kg": 320, "fact": "A bull's antlers can weigh 18 kg, and he grows them new every year."},
	"moose": {"name": "Moose", "size": 4, "pts": 420, "find": 1, "herd": [1, 1], "sight": 85, "nose": 170, "ear": 75, "walk": 1.1, "run": 12.0, "danger": 0.40, "home": "water", "kg": 480, "fact": "The largest deer on Earth. It can feed with its head under water."},
	"bison": {"name": "American Bison", "size": 5, "pts": 640, "find": 1, "herd": [2, 4], "sight": 90, "nose": 180, "ear": 55, "walk": 0.9, "run": 14.0, "danger": 0.65, "home": "open", "kg": 800, "fact": "Its hump is muscle on tall spines, strong enough to plough snow with its head."},
	"grizzly": {"name": "Grizzly Bear", "size": 5, "legal": false, "find": 1, "herd": [1, 1], "sight": 70, "nose": 200, "ear": 50, "walk": 1.0, "run": 13.0, "danger": 0.9, "home": "forest", "kg": 270, "fact": "Look for the hump over its shoulders. Protected in most of the United States."},
	"red_wolf": {"name": "Red Wolf", "size": 2, "legal": false, "find": 1, "herd": [1, 3], "sight": 130, "nose": 180, "ear": 60, "walk": 1.5, "run": 14.0, "danger": 0.0, "home": "edge", "kg": 28, "fact": "Only a handful still live in the wild. Bigger than a coyote, with longer legs."},
	# Europe
	"hare": {"name": "European Hare", "size": 1, "pts": 40, "find": 3, "herd": [1, 2], "sight": 55, "nose": 30, "ear": 26, "walk": 1.0, "run": 14.0, "danger": 0.0, "home": "open", "kg": 4, "fact": "It never digs a burrow: it rests in a hollow in the grass."},
	"red_fox": {"name": "Red Fox", "size": 1, "pts": 70, "find": 2, "herd": [1, 1], "sight": 95, "nose": 130, "ear": 60, "walk": 1.4, "run": 12.0, "danger": 0.0, "home": "edge", "kg": 7, "fact": "It can hear a mouse move under the snow."},
	"roe_deer": {"name": "Roe Deer", "size": 2, "pts": 110, "find": 3, "herd": [1, 3], "sight": 105, "nose": 140, "ear": 55, "walk": 1.1, "run": 13.0, "danger": 0.0, "home": "edge", "kg": 25, "fact": "When it is alarmed it barks, almost like a dog."},
	"chamois": {"name": "Chamois", "size": 2, "pts": 150, "find": 2, "herd": [2, 5], "sight": 150, "nose": 130, "ear": 50, "walk": 1.1, "run": 12.0, "danger": 0.0, "home": "hill", "kg": 40, "fact": "Its hooves have soft edges that grip bare rock."},
	"wild_boar": {"name": "Wild Boar", "size": 3, "pts": 230, "find": 2, "herd": [1, 4], "sight": 55, "nose": 180, "ear": 65, "walk": 1.1, "run": 11.0, "danger": 0.45, "home": "forest", "kg": 100, "fact": "Weak eyes, superb nose: it will smell you long before it sees you."},
	"red_deer": {"name": "Red Deer", "size": 3, "pts": 250, "find": 2, "herd": [2, 5], "sight": 130, "nose": 160, "ear": 60, "walk": 1.2, "run": 14.0, "danger": 0.05, "home": "edge", "kg": 190, "fact": "In autumn the stags roar all night to win the hinds."},
	"moose_eu": {"name": "Eurasian Moose", "size": 4, "pts": 420, "find": 1, "herd": [1, 1], "sight": 85, "nose": 170, "ear": 75, "walk": 1.1, "run": 12.0, "danger": 0.30, "home": "water", "kg": 420, "fact": "In Europe many people call it an elk. In America an elk is another deer."},
	"wisent": {"name": "European Bison", "size": 5, "legal": false, "find": 1, "herd": [2, 3], "sight": 90, "nose": 170, "ear": 55, "walk": 0.9, "run": 12.0, "danger": 0.5, "home": "forest", "kg": 700, "fact": "It died out in the wild in 1927. Every one alive comes from twelve animals kept in captivity."},
	"lynx": {"name": "Lynx", "size": 2, "legal": false, "find": 1, "herd": [1, 1], "sight": 140, "nose": 90, "ear": 70, "walk": 1.2, "run": 14.0, "danger": 0.0, "home": "forest", "kg": 20, "fact": "Black tufts on the ears and a stub of a tail. Never take it for a fox."},
	# South America
	"viscacha": {"name": "Plains Viscacha", "size": 1, "pts": 45, "find": 3, "herd": [2, 5], "sight": 50, "nose": 30, "ear": 28, "walk": 0.8, "run": 9.0, "danger": 0.0, "home": "open", "kg": 5, "fact": "It collects bones, sticks and stones and piles them at its burrow."},
	"peccary": {"name": "Collared Peccary", "size": 2, "pts": 130, "find": 3, "herd": [3, 6], "sight": 45, "nose": 170, "ear": 55, "walk": 1.0, "run": 9.5, "danger": 0.25, "home": "forest", "kg": 22, "fact": "It looks like a pig but belongs to another family. Its tusks point down."},
	"capybara": {"name": "Capybara", "size": 2, "pts": 110, "find": 3, "herd": [2, 5], "sight": 80, "nose": 90, "ear": 45, "walk": 0.8, "run": 9.5, "danger": 0.0, "home": "water", "kg": 50, "fact": "The largest rodent in the world. It can stay under water for five minutes."},
	"brocket": {"name": "Red Brocket Deer", "size": 2, "pts": 150, "find": 2, "herd": [1, 1], "sight": 90, "nose": 140, "ear": 65, "walk": 1.0, "run": 12.0, "danger": 0.0, "home": "forest", "kg": 30, "fact": "Short spikes instead of branched antlers slip easily through thick forest."},
	"guanaco": {"name": "Guanaco", "size": 3, "pts": 230, "find": 2, "herd": [3, 6], "sight": 170, "nose": 100, "ear": 45, "walk": 1.2, "run": 15.0, "danger": 0.0, "home": "hill", "kg": 110, "fact": "The wild ancestor of the llama. The male stands guard and gives the alarm."},
	"puma": {"name": "Puma", "size": 3, "pts": 380, "find": 1, "herd": [1, 1], "sight": 160, "nose": 120, "ear": 75, "walk": 1.2, "run": 16.0, "danger": 0.25, "home": "hill", "kg": 60, "fact": "Plain coat, long tail. It purrs like a house cat and cannot roar."},
	"jaguar": {"name": "Jaguar", "size": 3, "legal": false, "find": 1, "herd": [1, 1], "sight": 150, "nose": 120, "ear": 75, "walk": 1.1, "run": 15.0, "danger": 0.6, "home": "water", "kg": 95, "fact": "Spots inside its rosettes. The strongest bite of any cat for its size."},
	"tapir": {"name": "Lowland Tapir", "size": 4, "legal": false, "find": 1, "herd": [1, 1], "sight": 55, "nose": 160, "ear": 60, "walk": 0.9, "run": 10.0, "danger": 0.0, "home": "water", "kg": 210, "fact": "A cousin of horses and rhinos. The seeds it drops plant the forest."},
	# Australia
	"rabbit": {"name": "Rabbit", "size": 1, "pts": 35, "find": 3, "herd": [1, 4], "sight": 45, "nose": 28, "ear": 26, "walk": 0.8, "run": 10.0, "danger": 0.0, "home": "open", "kg": 2, "brought": true, "fact": "Brought from Europe in 1859. Within 50 years it had spread over most of the country."},
	"wallaby": {"name": "Red-necked Wallaby", "size": 2, "pts": 100, "find": 3, "herd": [1, 3], "sight": 85, "nose": 60, "ear": 50, "walk": 1.2, "run": 12.0, "danger": 0.0, "home": "edge", "kg": 16, "fact": "A joey stays in the pouch for about nine months."},
	"dingo": {"name": "Dingo", "size": 2, "pts": 140, "find": 2, "herd": [1, 3], "sight": 130, "nose": 160, "ear": 60, "walk": 1.5, "run": 14.0, "danger": 0.05, "home": "open", "kg": 17, "fact": "It came to Australia by boat with people more than 3,000 years ago."},
	"kangaroo": {"name": "Red Kangaroo", "size": 3, "pts": 220, "find": 3, "herd": [2, 5], "sight": 130, "nose": 70, "ear": 60, "walk": 1.4, "run": 16.0, "danger": 0.05, "home": "open", "kg": 70, "fact": "The largest marsupial. Hopping fast costs it hardly more effort than hopping slowly."},
	"camel": {"name": "Feral Camel", "size": 4, "pts": 380, "find": 2, "herd": [2, 4], "sight": 150, "nose": 130, "ear": 50, "walk": 1.3, "run": 13.0, "danger": 0.05, "home": "open", "kg": 500, "brought": true, "fact": "Brought in to cross the desert, then set free. The herds drain the waterholes."},
	"water_buffalo": {"name": "Water Buffalo", "size": 5, "pts": 660, "find": 1, "herd": [1, 3], "sight": 80, "nose": 180, "ear": 60, "walk": 0.9, "run": 12.0, "danger": 0.70, "home": "water", "kg": 700, "brought": true, "fact": "Brought from Asia in the 1820s. It tramples the wetlands of the north."},
	"wombat": {"name": "Wombat", "size": 2, "legal": false, "find": 1, "herd": [1, 1], "sight": 30, "nose": 60, "ear": 30, "walk": 0.6, "run": 9.0, "danger": 0.0, "home": "edge", "kg": 27, "fact": "Its droppings are cubes, so they do not roll away."},
	"rock_wallaby": {"name": "Yellow-footed Rock-wallaby", "size": 2, "legal": false, "find": 1, "herd": [1, 2], "sight": 90, "nose": 60, "ear": 50, "walk": 1.2, "run": 12.0, "danger": 0.0, "home": "hill", "kg": 9, "fact": "Rings on the tail and yellow feet: protected. The red-necked wallaby has neither."},
	# Asia
	"tolai_hare": {"name": "Tolai Hare", "size": 1, "pts": 45, "find": 3, "herd": [1, 2], "sight": 55, "nose": 30, "ear": 26, "walk": 1.0, "run": 13.0, "danger": 0.0, "home": "open", "kg": 2, "fact": "It lives from the Caspian Sea to China, on steppe and half desert."},
	"muntjac": {"name": "Indian Muntjac", "size": 2, "pts": 130, "find": 3, "herd": [1, 1], "sight": 85, "nose": 140, "ear": 60, "walk": 1.0, "run": 11.0, "danger": 0.0, "home": "forest", "kg": 20, "fact": "Known as the barking deer. The buck has small tusks."},
	"sika": {"name": "Sika Deer", "size": 2, "pts": 150, "find": 3, "herd": [2, 5], "sight": 115, "nose": 140, "ear": 55, "walk": 1.1, "run": 13.0, "danger": 0.0, "home": "edge", "kg": 60, "fact": "One of the few deer that keep their spots when they are grown."},
	"bharal": {"name": "Blue Sheep", "size": 3, "pts": 260, "find": 2, "herd": [2, 5], "sight": 160, "nose": 110, "ear": 45, "walk": 1.0, "run": 11.0, "danger": 0.0, "home": "hill", "kg": 55, "fact": "It freezes among the rocks: its blue-grey coat hides it. Snow leopards live on it."},
	"tahr": {"name": "Himalayan Tahr", "size": 3, "pts": 280, "find": 2, "herd": [2, 4], "sight": 150, "nose": 110, "ear": 45, "walk": 1.0, "run": 11.0, "danger": 0.0, "home": "hill", "kg": 85, "fact": "The male's mane reaches down to his knees."},
	"nilgai": {"name": "Nilgai", "size": 4, "pts": 420, "find": 1, "herd": [1, 3], "sight": 150, "nose": 100, "ear": 55, "walk": 1.2, "run": 13.0, "danger": 0.05, "home": "open", "kg": 220, "fact": "The largest antelope of Asia. Its name means blue bull."},
	"tiger": {"name": "Tiger", "size": 4, "legal": false, "find": 1, "herd": [1, 1], "sight": 160, "nose": 120, "ear": 80, "walk": 1.2, "run": 16.0, "danger": 0.8, "home": "forest", "kg": 200, "fact": "No two tigers have the same stripes. About 5,500 are left in the wild."},
	"panda": {"name": "Giant Panda", "size": 3, "legal": false, "find": 1, "herd": [1, 1], "sight": 50, "nose": 120, "ear": 45, "walk": 0.7, "run": 7.0, "danger": 0.0, "home": "forest", "kg": 100, "fact": "It eats bamboo for up to 14 hours a day."},
	# Russia
	"mountain_hare": {"name": "Mountain Hare", "size": 1, "pts": 60, "find": 3, "herd": [1, 2], "sight": 55, "nose": 30, "ear": 26, "walk": 1.0, "run": 13.0, "danger": 0.0, "home": "edge", "kg": 3, "fact": "Brown in summer, white in winter: its coat follows the snow."},
	"wolf": {"name": "Grey Wolf", "size": 2, "pts": 190, "find": 2, "herd": [2, 4], "sight": 150, "nose": 200, "ear": 80, "walk": 1.6, "run": 15.0, "danger": 0.10, "home": "edge", "kg": 42, "fact": "A pack is a family: two parents and their young of the last years."},
	"boar_ru": {"name": "Ussuri Boar", "size": 3, "pts": 270, "find": 2, "herd": [1, 4], "sight": 55, "nose": 180, "ear": 65, "walk": 1.1, "run": 11.0, "danger": 0.50, "home": "forest", "kg": 170, "fact": "The largest kind of wild boar. A big male can pass 250 kg."},
	"reindeer": {"name": "Reindeer", "size": 3, "pts": 250, "find": 3, "herd": [3, 6], "sight": 130, "nose": 170, "ear": 55, "walk": 1.2, "run": 14.0, "danger": 0.0, "home": "open", "kg": 130, "fact": "The only deer whose females grow antlers too."},
	"snow_sheep": {"name": "Snow Sheep", "size": 3, "pts": 300, "find": 2, "herd": [2, 4], "sight": 170, "nose": 110, "ear": 45, "walk": 1.0, "run": 11.0, "danger": 0.0, "home": "hill", "kg": 95, "fact": "The rings on its horns tell its age, like the rings of a tree."},
	"moose_ru": {"name": "Siberian Moose", "size": 4, "pts": 480, "find": 1, "herd": [1, 1], "sight": 85, "nose": 170, "ear": 75, "walk": 1.1, "run": 12.0, "danger": 0.40, "home": "water", "kg": 560, "fact": "Its splayed hooves and long legs carry it over deep snow and bog."},
	"brown_bear": {"name": "Brown Bear", "size": 5, "pts": 760, "find": 1, "herd": [1, 1], "sight": 75, "nose": 220, "ear": 55, "walk": 1.0, "run": 13.0, "danger": 0.85, "home": "forest", "kg": 350, "fact": "It sleeps through the winter and can lose a third of its weight."},
	"amur_leopard": {"name": "Amur Leopard", "size": 3, "legal": false, "find": 1, "herd": [1, 1], "sight": 160, "nose": 120, "ear": 80, "walk": 1.2, "run": 15.0, "danger": 0.3, "home": "hill", "kg": 45, "fact": "The rarest big cat: little more than a hundred live in the wild."},
	"muskox": {"name": "Muskox", "size": 5, "legal": false, "find": 1, "herd": [2, 4], "sight": 90, "nose": 120, "ear": 45, "walk": 0.8, "run": 10.0, "danger": 0.5, "home": "open", "kg": 300, "fact": "It was gone from Russia for some 3,000 years. People brought it back in 1974."},
	# Africa
	"cape_hare": {"name": "Cape Hare", "size": 1, "pts": 50, "find": 3, "herd": [1, 2], "sight": 55, "nose": 30, "ear": 26, "walk": 1.0, "run": 14.0, "danger": 0.0, "home": "open", "kg": 2, "fact": "It lies still until the last moment, then darts away in zigzags."},
	"springbok": {"name": "Springbok", "size": 2, "pts": 160, "find": 3, "herd": [3, 6], "sight": 170, "nose": 90, "ear": 50, "walk": 1.2, "run": 16.0, "danger": 0.0, "home": "open", "kg": 35, "fact": "It leaps two metres straight up to show how fit it is."},
	"warthog": {"name": "Warthog", "size": 3, "pts": 240, "find": 3, "herd": [1, 4], "sight": 60, "nose": 150, "ear": 60, "walk": 1.0, "run": 12.0, "danger": 0.30, "home": "open", "kg": 80, "fact": "It runs with its tail up like an aerial, and backs into its burrow tusks first."},
	"wildebeest": {"name": "Blue Wildebeest", "size": 3, "pts": 270, "find": 3, "herd": [3, 6], "sight": 140, "nose": 110, "ear": 50, "walk": 1.2, "run": 15.0, "danger": 0.05, "home": "open", "kg": 230, "fact": "Over a million walk a great circle each year, following the rain."},
	"zebra": {"name": "Plains Zebra", "size": 4, "pts": 360, "find": 2, "herd": [3, 5], "sight": 160, "nose": 100, "ear": 60, "walk": 1.2, "run": 15.0, "danger": 0.0, "home": "open", "kg": 300, "fact": "Its stripes seem to confuse biting flies, which hardly land on it."},
	"kudu": {"name": "Greater Kudu", "size": 4, "pts": 440, "find": 1, "herd": [1, 3], "sight": 130, "nose": 130, "ear": 85, "walk": 1.1, "run": 14.0, "danger": 0.0, "home": "forest", "kg": 240, "fact": "A bull's horns make two and a half turns, up to 1.8 m along the curl."},
	"cape_buffalo": {"name": "Cape Buffalo", "size": 5, "pts": 820, "find": 2, "herd": [2, 5], "sight": 95, "nose": 190, "ear": 60, "walk": 0.9, "run": 13.0, "danger": 0.90, "home": "water", "kg": 700, "fact": "Never hunted lightly: when hurt it circles back and charges."},
	"elephant": {"name": "African Elephant", "size": 5, "legal": false, "find": 1, "herd": [2, 3], "sight": 60, "nose": 200, "ear": 70, "walk": 1.1, "run": 9.0, "danger": 0.6, "home": "water", "kg": 5000, "fact": "Its heart weighs about 15 kg. Endangered: killed for its tusks."},
	"rhino": {"name": "White Rhino", "size": 5, "legal": false, "find": 1, "herd": [1, 2], "sight": 40, "nose": 180, "ear": 75, "walk": 0.9, "run": 12.0, "danger": 0.7, "home": "open", "kg": 2200, "fact": "Its horn is made of keratin, like your fingernails."},
	"giraffe": {"name": "Masai Giraffe", "size": 5, "legal": false, "find": 1, "herd": [1, 3], "sight": 220, "nose": 80, "ear": 60, "walk": 1.4, "run": 14.0, "danger": 0.0, "home": "edge", "kg": 1100, "fact": "Seven bones in its neck, as many as in yours. Its heart pumps the blood 2 m up."},
	"lion": {"name": "African Lion", "size": 4, "legal": false, "find": 1, "herd": [1, 2], "sight": 150, "nose": 130, "ear": 75, "walk": 1.1, "run": 16.0, "danger": 0.8, "home": "open", "kg": 190, "fact": "The only cat that lives in a family group. Its roar carries 8 km."},
}

## The seven hunting grounds. land = the world's recipe (sniper_hold_land.gd, _look.gd). price in points.
const REGIONS := [
	{"id": "north_america", "name": "North America", "place": "Rocky Mountains", "price": 0, "land": "rockies",
		"animals": ["jackrabbit", "coyote", "whitetail", "black_bear", "elk", "moose", "bison"], "safe": ["grizzly", "red_wolf"]},
	{"id": "europe", "name": "Europe", "place": "Alpine Forest", "price": 600, "land": "alps",
		"animals": ["hare", "red_fox", "roe_deer", "chamois", "wild_boar", "red_deer", "moose_eu"], "safe": ["wisent", "lynx"]},
	{"id": "south_america", "name": "South America", "place": "Green River", "price": 1200, "land": "jungle",
		"animals": ["viscacha", "peccary", "capybara", "brocket", "guanaco", "puma"], "safe": ["jaguar", "tapir"]},
	{"id": "australia", "name": "Australia", "place": "Red Outback", "price": 2200, "land": "outback",
		"animals": ["rabbit", "wallaby", "dingo", "kangaroo", "camel", "water_buffalo"], "safe": ["wombat", "rock_wallaby"]},
	{"id": "asia", "name": "Asia", "place": "Himalayan Foothills", "price": 3500, "land": "himalaya",
		"animals": ["tolai_hare", "muntjac", "sika", "bharal", "tahr", "nilgai"], "safe": ["tiger", "panda"]},
	{"id": "russia", "name": "Russia", "place": "Siberian Taiga", "price": 5000, "land": "taiga",
		"animals": ["mountain_hare", "wolf", "boar_ru", "reindeer", "snow_sheep", "moose_ru", "brown_bear"], "safe": ["amur_leopard", "muskox"]},
	{"id": "africa", "name": "Africa", "place": "Golden Savanna", "price": 7000, "land": "savanna",
		"animals": ["cape_hare", "springbok", "warthog", "wildebeest", "zebra", "kudu", "cape_buffalo"], "safe": ["elephant", "rhino", "giraffe", "lion"]},
]

## power = the biggest size it takes. speed = m/s of the bullet, zoom = the scope's strongest, sway / kick 1 = normal,
## loud = metres at which the shot startles, mag = rounds before a reload, bolt = seconds between shots.
const RIFLES := [
	{"id": "r22", "name": "Small-game .22", "power": 1, "price": 0, "speed": 390.0, "zoom": 5.0, "sway": 0.75, "kick": 0.25, "loud": 60.0, "mag": 8, "bolt": 0.7, "wood": "8a5a32"},
	{"id": "r243", "name": "Deer Rifle .243", "power": 2, "price": 150, "speed": 900.0, "zoom": 6.5, "sway": 0.95, "kick": 0.6, "loud": 150.0, "mag": 5, "bolt": 1.1, "wood": "6e4426"},
	{"id": "r308", "name": "All-round .308", "power": 3, "price": 900, "speed": 830.0, "zoom": 8.0, "sway": 1.0, "kick": 0.9, "loud": 180.0, "mag": 5, "bolt": 1.15, "wood": "4a4f3e"},
	{"id": "r300", "name": "Magnum .300", "power": 4, "price": 2800, "speed": 960.0, "zoom": 10.0, "sway": 1.05, "kick": 1.25, "loud": 210.0, "mag": 4, "bolt": 1.25, "wood": "3a3a3c"},
	{"id": "r338", "name": "Long-range .338", "power": 4, "price": 5200, "speed": 920.0, "zoom": 14.0, "sway": 0.75, "kick": 1.1, "loud": 220.0, "mag": 4, "bolt": 1.3, "wood": "8c7d5c"},
	{"id": "r416", "name": "Big-game .416", "power": 5, "price": 7500, "speed": 740.0, "zoom": 6.0, "sway": 1.1, "kick": 1.7, "loud": 250.0, "mag": 3, "bolt": 1.4, "wood": "5a2e1a"},
]

## Three steps each. add = what one step gives (see engine / game for what it does).
const GEAR := [
	{"id": "camo", "name": "Camouflage", "what": "Animals see you later", "add": 0.14, "prices": [200, 700, 1800]},
	{"id": "boots", "name": "Soft Boots", "what": "Your steps are quieter", "add": 0.18, "prices": [150, 600, 1500]},
	{"id": "scent", "name": "Scent Cover", "what": "The wind gives you away less", "add": 0.18, "prices": [200, 700, 1800]},
	{"id": "tracker", "name": "Tracker's Eye", "what": "You see tracks from further off", "add": 0.40, "prices": [150, 500, 1300]},
	{"id": "rest", "name": "Shooting Sticks", "what": "Your aim is calmer", "add": 0.15, "prices": [250, 900, 2200]},
	{"id": "calls", "name": "Animal Calls", "what": "Brings animals closer", "add": 0.25, "prices": [300, 1000, 2400]},
]

## What a bullet can meet inside. mult = times the animal's points; run = seconds it still runs before it falls (-1: it gets away).
## Order = which one counts when the bullet passes through several (the first in this list).
const ORGANS := {
	"heart": {"name": "Heart", "mult": 3.0, "run": 1.2, "col": "ff3b46", "vital": true},
	"brain": {"name": "Brain", "mult": 2.5, "run": 0.0, "col": "ffb3c8", "vital": true},
	"lungs": {"name": "Lungs", "mult": 2.0, "run": 3.0, "col": "ff9aa8", "vital": true},
	"spine": {"name": "Backbone", "mult": 1.5, "run": 0.0, "col": "fff3cf", "vital": true},
	"liver": {"name": "Liver", "mult": 1.0, "run": 7.0, "col": "c8583c", "vital": true},
	"kidneys": {"name": "Kidneys", "mult": 0.8, "run": 9.0, "col": "b8483a", "vital": false},
	"stomach": {"name": "Stomach", "mult": 0.4, "run": 14.0, "col": "d8b088", "vital": false},
	"guts": {"name": "Intestines", "mult": 0.3, "run": 16.0, "col": "e0a08c", "vital": false},
	"muscle": {"name": "Muscle", "mult": 0.0, "run": -1.0, "col": "b06a5a", "vital": false},
}
const ORGAN_FACTS := {
	"heart": "The heart lies low in the chest, just behind the top of the front leg.",
	"lungs": "The lungs fill the chest behind the shoulder: the biggest vital target.",
	"brain": "The brain is small and high in the head. Easy to miss, so aim for the chest.",
	"spine": "The backbone runs lower than the back line, under the tall bones of the shoulder.",
	"liver": "The liver sits right behind the lungs. You were a hand too far back.",
	"kidneys": "The kidneys lie high, under the backbone. Aim further forward.",
	"stomach": "Too far back: the stomach is behind the ribs. Move up to the shoulder.",
	"guts": "Much too far back. Heart and lungs are in front of the last rib.",
	"muscle": "Only muscle: nothing vital there. It will heal.",
}

## Five things to do in every region. kind: take n of an animal, any n, organ on an animal, far shot, calm (unaware) animals, all kinds.
const GOAL_POINTS := [60, 120, 200, 300, 600]
const GOALS := {
	"north_america": [{"k": "take", "a": "jackrabbit", "n": 2}, {"k": "organ", "o": "lungs", "n": 2}, {"k": "take", "a": "elk", "n": 1}, {"k": "far", "m": 180}, {"k": "all"}],
	"europe": [{"k": "take", "a": "roe_deer", "n": 2}, {"k": "calm", "n": 3}, {"k": "take", "a": "wild_boar", "n": 2}, {"k": "organ", "o": "heart", "n": 3}, {"k": "all"}],
	"south_america": [{"k": "take", "a": "capybara", "n": 2}, {"k": "organ", "o": "heart", "n": 2}, {"k": "calm", "n": 4}, {"k": "take", "a": "puma", "n": 1}, {"k": "all"}],
	"australia": [{"k": "take", "a": "kangaroo", "n": 2}, {"k": "far", "m": 200}, {"k": "take", "a": "camel", "n": 2}, {"k": "organ", "o": "lungs", "n": 4}, {"k": "all"}],
	"asia": [{"k": "take", "a": "sika", "n": 2}, {"k": "take", "a": "tahr", "n": 1}, {"k": "organ", "o": "heart", "n": 4}, {"k": "far", "m": 220}, {"k": "all"}],
	"russia": [{"k": "take", "a": "wolf", "n": 2}, {"k": "take", "a": "snow_sheep", "n": 1}, {"k": "calm", "n": 6}, {"k": "take", "a": "brown_bear", "n": 1}, {"k": "all"}],
	"africa": [{"k": "take", "a": "springbok", "n": 2}, {"k": "far", "m": 240}, {"k": "take", "a": "kudu", "n": 1}, {"k": "take", "a": "cape_buffalo", "n": 1}, {"k": "all"}],
}

const TAGS := 4                 # animals you may take in one hunt
const ROUNDS := 12              # rounds you carry
const DAY := 540.0              # seconds of a hunt
const FINE := 300               # points a protected animal costs
const NEW_BONUS := 0.5          # the first of a kind
const CALM_BONUS := 0.25        # it had not noticed you

static func animal(id: String) -> Dictionary:
	return ANIMALS.get(id, ANIMALS.jackrabbit)

static func legal(id: String) -> bool:
	return bool(animal(id).get("legal", true))

static func region_index(id: String) -> int:
	for i in REGIONS.size():
		if REGIONS[i].id == id:
			return i
	return 0

static func region_of(animal_id: String) -> int:
	for i in REGIONS.size():
		if animal_id in REGIONS[i].animals or animal_id in REGIONS[i].safe:
			return i
	return 0

static func find(list: Array, id: String) -> Dictionary:
	for x in list:
		if x.id == id:
			return x
	return list[0]

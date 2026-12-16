extends RefCounted

## What the crew say when the captain talks to them aboard (plan step 5, "crew you can see"): constants
## only. Three lines each, in the order heard (they wrap). The roles and races are the owner's
## (runner2_spiral.gd CREW); the lines only voice them. The first talk of a day is worth TALK_LOYALTY.

const TALK_LOYALTY := 2
const LOW := "Pay me what you owe, captain. Then we talk."      # said instead while loyalty is under LOW_AT
const LOW_AT := 30

const LINES := {
	"C01": ["Pip found seventeen bolts today. Pip is keeping eleven. The ship may have six.",
		"Beep. That was a joke. Pip is told a joke needs a beep.",
		"This hull is old. Pip likes old. Old things have more parts to save."],
	"C02": ["I plotted Concord convoys for nine years. Your routes are worse, and I like them better.",
		"Keep her under the patrol lanes and nobody asks for papers. I drew half of those lanes.",
		"Marrow flew alone. It shows: every chart aboard has his coffee on it."],
	"C03": ["You came back from that fight with all your fingers. I count them, you know.",
		"Sunken Orbital taught me to work wet and fast. A dry ship is a holiday.",
		"Sleep. That is a prescription, captain, not a suggestion."],
	"C04": ["You fly like someone who has never fallen. On the Spire we fall first, then we learn.",
		"Give me a storm front and a bad engine and I am home.",
		"Your ship creaks in a turn. She is talking. Learn the words."],
	"C05": ["I planted beans behind the galley shelves. Do not tell the cat.",
		"A field and a firing line want the same thing: patience, and good ground.",
		"Brass Garden counts seasons. Out here I count jumps. It is nearly the same."],
	"C06": ["Space is a sea with the water taken out. The currents are still there.",
		"I am mapping your ship. There is a draught by the engine room that should not be.",
		"The Chorus sings when a ship passes. I wonder what it sings about us."],
	"C07": ["A duel has rules. A boarding has none. I am learning to enjoy both.",
		"My blade arm is yours while the Covenant's honour allows. So far it allows.",
		"You roll well for a Terran. Roll sooner."],
	"C08": ["I am one voice of many, a long way from the many. It is quiet. I have not decided if I mind.",
		"The Ledger and my Synthesis both keep accounts. Only one of them asks first.",
		"I have run your odds, captain. I will not tell you. You fly better without them."],
	"C09": ["Your papers were terrible. They are now beautiful. You are a grain merchant from Frostline.",
		"The Veil says a name is a coat. I have made you several coats.",
		"Do not look at my desk. Half of it is evidence and the other half is drying."],
	"C10": ["Next wreck, I go first. You Terrans open doors too politely.",
		"Vermillion taught me two things: hit first, and count the loot twice.",
		"Your gun is small. Your nerve is not. I can work with that."],
	"C11": ["I left the Concord with a ship and a headache. I still have the headache.",
		"If a patrol hails us and asks for Lieutenant Orlov, he died. Sad business.",
		"You pay on time. You would be surprised how rare that is."],
	"C12": ["The hive greets your ship. It finds the damp corner behind the engine most welcoming.",
		"We do not say 'I'. With you I am practising. I think it is going well. We think so too.",
		"Everything rots, captain. That is not a threat. It is how gardens happen."],
	"C13": ["I left the Synthesis to have ideas of my own. Most of them are about your engine.",
		"Do not touch the blue cable. Or the red. Honestly, do not touch cables.",
		"She will give you ten percent more if you stop asking her nicely. Let me ask."],
	"C14": ["I used to collect for people like Kessel. You owe her? Pay her. I mean it kindly.",
		"On Meridian the smile comes before the knife. Out here I get to skip the smile.",
		"Stand behind the crate, not beside it. I have seen what beside gets you."],
	"C15": ["The Rock threw me out for flying too well past the wrong captain. Worth it.",
		"A Kestrai without a flock is a pirate. A pirate with a flock is your crew, it seems.",
		"Burn hard, turn late. If the hull complains, it is still attached."],
	"C16": ["Guild rule: the contract is the contract. You are the contract. Relax.",
		"I have hunted worse things than Ledger machines. Those at least hold still to think.",
		"You talk before a fight. I eat. We are both ready, in our way."],
}

# Chess 3D: set ideas

## The owner's list (2026-12-31, "for ideas"), in his words

- **Pirate** set?
- **War / soldier** set
- **Roman mythology** set (gods + peasants vs monsters + peasants); especially Medusa for queen
- **Aquatic**
  - Sea, good side: horses are sea horses, bishops are mermaids
  - Monsters of the seas: king Cthulhu, peons can be short tentacles, horses are octopus
- **Egyptian**: pharaoh male and female, horse is the dog head, rooks are the obelisks, bishops are some Egyptian priest or
  something (negative side can be the same thing but with a zombie retexture)
- **Asian**: samurai? ninjas?
- **Soccer** inspired? by country?
- **Death**: Grim reaper, ghosts for pawns
- **Holidays**, they come out each holiday. Now, Christmas: elves for pawns, reindeer for horses, big bag of toys for rooks,
  Santa Claus and Mrs Claus for king and queen, nutcracker for bishops

**Built** (2027-01-01, pack v4): Pirate, Asian (Ink Clan, samurai kings), Soccer, Christmas (Winter Holidays), Roman mythology (Gods and
Monsters, with Medusa), War (Toy Soldiers). Still ideas: Aquatic, Egyptian, Death. The new four are made mostly by code
(`tools/chess_3d_folk.gd`), so "no models" below no longer stops an idea. Open (owner): soccer by country (two made-up teams today).

## What the list asks of the set format

- **Two different armies in one set** (gods vs monsters, sea vs sea monsters, living vs zombie Egyptians). So a set's manifest
  describes `light` and `dark` separately; `dark` may say "same as light, with this retexture" (Egyptian) or be its own six pieces.
  The basic set is the simple case: one army, two colours.
- **A piece need not be a person**: obelisk and toy-bag rooks, sea-horse and octopus knights, tentacle pawns. So every piece names
  its own model, skeleton and clips; a piece without a skeleton (an obelisk) moves and fights by the plain fallback (slide, hop,
  crumble), which the set format has anyway.
- **Holiday sets that come out each holiday**: one more unlock entry, `{ "type": "season", "from": "12-01", "to": "01-06" }`.
  Open (owner): during its season is the set free to play for everyone, or only on sale then? Kept for good once bought or earned?

## Notes per idea

| Idea | Ties to one of our games? | Models in `D:/dev/3d` today | Name / IP |
|---|---|---|---|
| Pirate | none (generic) | yes: Quaternius Pirate Kit (captain, Anne, Henry, Mako, Sharky, skeletons, ships, cannons), CC0 | fine |
| War / soldier | Red Mist, Rust Pilot, Tank Clash, Deadly Divas could each tie one | no soldier models | generic soldiers only: no real armies' insignia |
| Roman mythology | Voyage of Aeneas (`roman_voyage`, not published) | no gods or monsters; medieval woman, peasants (Quaternius outfits) | myths are free to use; own designs, not a film's or a game's look |
| Aquatic, both sides | none yet | fish (Quaternius cute fish), shark, tentacle (Pirate Kit); no mermaid, sea horse or octopus | "Cthulhu": the 1928 story is out of copyright; our own design and our own name for him keeps clear of later games' versions |
| Egyptian | none | none | fine (the "dog head" is Anubis, ancient) |
| Asian: samurai, ninjas | Ink Ninja (ninjas) | KayKit hooded rogue re-dressed; no samurai | fine |
| Soccer by country | none | none | flags and colours are fine; no federation crests, club badges, kit-maker logos or real players |
| Death | DEATH (skeleton crews), Crypt Crawler | Quaternius skeleton (DEATH's own), Kenney graveyard kit (ghost, skeleton, zombie) | fine |
| Christmas | none | none | Santa, elves, reindeer, nutcracker are free to use; own designs (no film's look, no named reindeer from the song) |

Most of these need models made or found (CC0 / CC BY first, every one credited). Sets that can be built from what is in the
library today: Pirate, Death, ninjas.

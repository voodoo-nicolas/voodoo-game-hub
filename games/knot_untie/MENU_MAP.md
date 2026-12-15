# Knot Untie — menu map (menu-redesign skill §6)

**Tier: stock** (skill §6 step 0). Two ways to play (campaign levels, daily knot), no setup: the shared base
`menu_carousel.gd` as it is, three woven ropes as the thread. Code: `knot_untie_carousel.gd`.

Before: S9 "marquee" Landing (`menu_styles.gd`, now unused): ▶ Levels, 📅 Daily knot (with a description line),
plus the kit's usual rows. In play: ⏸ / ↶ on the top bar, a text hint line and three text help buttons.

## Action map

| Old location | Action | New location |
|---|---|---|
| Landing ▶ Levels | Continue campaign | Landing PLAY (sub "Level 22"); RESUME if a board is saved |
| Landing 📅 Daily knot | Today's board | Landing DAILY KNOT |
| Landing 🏆 / 🏅 / 📊 | Boards, badges, stats | 🏆 RECORDS (kit tabs) |
| Landing ❓ How to Play | Rules | Auto on first play; ⏸ Pause ❓ |
| Landing ⚙ Options | Skin, app settings | ⚙ OPTIONS (kit) |
| Landing ← Hub | Back to hub (N1) | Landing ← corner |
| Top bar ↶ | Undo | Bottom bar ↶ (icon) |
| Bottom ✂ / 🔓 / 💡 text buttons | Helps | Bottom bar round icon buttons with the count |
| Hint line under the board | Rule reminder | Removed (How to Play has it) |
| Pause / Restart / Home | — | Kit pause: RESUME / Restart / Records / Options / Home, ❓ 📸 |
| Android back | One step up | Records/Options → Landing; Landing → hub; play → pause |

## Screen plan

| Screen | Type | Content | Title | Thread | Back |
|---|---|---|---|---|---|
| landing | landing | woven ropes, PLAY, DAILY KNOT, 🏆 ⚙ | KNOT UNTIE | ropes (hero) | ← Hub |
| records, options, howto, pause | kit | kit cards, yellow card_look | — | ropes top-right | ← / 🏠 |

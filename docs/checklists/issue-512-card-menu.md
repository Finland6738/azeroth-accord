# Issue #512: the "Accord card" entry in the right-click menu, in the game

The entry *Accord card* of a guildmate's menu ([SPEC-05 §6](../specs/SPEC-05-roster-alts-contacts.md), [Guild Roster](../wiki/Guild-Roster.md)). **Nothing here has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first. The dump has no `Menu` table, so the first row is the one that decides everything.

| | Do | Look at |
|---|---|---|
| 1 | `[verify on Forever]` `/run print(Menu and Menu.ModifyMenu)` then `/accord debug` → *Accord card menu* | a function, and `hooked N menus`. If it says `not available`, the entry cannot exist on Forever: write down what the first command printed |
| 2 | Target a guildmate and right-click their portrait | the game's menu with **Accord card** at the bottom (after *Add to blacklist* if you see it, with one divider); a click opens Accord's roster with their card |
| 3 | Right-click a guildmate's name in guild chat, in the party frame, in a raid frame | the same entry |
| 4 | `[verify on Forever]` Open the game's own guild roster (**J**, Guild) and right-click a member | the entry appears: if not, write down which window it was; the tags `MENU_UNIT_COMMUNITIES_GUILD_MEMBER` and `MENU_UNIT_COMMUNITIES_MEMBER` are a guess. Without it, the roster of Accord opens the card |
| 5 | Right-click yourself, a player of another guild, an NPC, an alt of a guildmate that is outside the guild | no **Accord card** |
| 6 | In combat (a training dummy) right-click the target if it is a guildmate, then the chat names | the entry shows and opens the card (or, if the window cannot open in combat, nothing happens); **no error** and **no *action blocked by an addon* message** (`/console scriptErrors 1`; the target menu is the one that can taint) |
| 7 | Open the target menu of an NPC or an enemy player in combat | the menu opens normally, nothing extra |
| 8 | After using the target menu in combat, try a normal action in the game (a spell on the target, setting focus) | no *action blocked by an addon* message naming Azeroth Accord |

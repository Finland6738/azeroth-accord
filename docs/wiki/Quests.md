# Quests

> **New in `v0.16.0`**. Nothing on it has been checked in the real game.

The **Quests** page lists the quests in the quest logs of your guildmates with Accord, **online and offline**, one row per quest. Open it with the **Events** icon of the rail (the calendar) and the **Quests** page (after **Schedule** and **Group finder**), or with `/accord quests`. A text after the command searches for it: `/accord quests deadmines`.

## The list

| Column | What it says |
|---|---|
| **Quest** | the title, with a mark for an **elite** quest (crown), the **suggested group** (people and a number) and a **daily or weekly** quest (circling arrows) |
| **Level** | the quest level and the **ideal range**, two levels around it: *Lv 24, ideal 22–26*, in a colour that depends on your level |
| **Zone** | the header the quest sits under in the quest log |
| **Characters** | how many characters have it; a green dot when at least one of them is online |
| **Ready** | how many of them are ready to turn it in |

The quests with the most characters come first. Click a column title to sort by it; click again to reverse. Hover a row for the details.

Alts count: the column counts **characters**, not players. Only members who use Accord are known; a member without it is never shown as missing.

## The colours

The colours are Accord's own, not the game's. They compare **your** level with the quest's:

| Your level compared with the quest | Colour |
|---|---|
| 7 or more above | gray: too easy |
| the same, or up to 6 above | green |
| 1 or 2 below | yellow: challenging |
| 3 or 4 below | orange: hard |
| 5 or more below | red: your level is too low |

## Filters

The filters above the list, each with its icon (hover one to read what it does), combine: all the ones switched on have to hold.

- **Group by zone**: the quests under a heading for each zone, in alphabetical order, *Other* last.
- **Online**: only quests that at least one online character has.
- **I have it too**: only the quests of the character you are playing.
- **Elite or group**: elite quests, or quests that suggest a group.
- **Suited to my level**: your level is inside the ideal range.
- **Hide gray**: hides the quests that are gray for you.

The search box at the top searches the titles. Search, filters and sorting are remembered for each of your characters.

## Titles and zones

The titles come **only from the game**, in your client's language. For a quest your game does not know yet, Accord asks it (only for the rows on screen) and meanwhile shows the title a guildmate's game sent, or *Quest #* and its number. Zone headings are written by the guildmate's game, so in a guild that plays in two languages the same place can appear under two names.

## Who has a quest

At the right end of the filters, **Table** / **Detailed** chooses how you see who has a quest. Your choice is remembered for each character.

**Table** (the default): click a quest and it **opens under its row**, with one row for each character that has it (name, level, class, online and zone, *Ready to turn in* or *Failed*) and their **Whisper** and **Invite** buttons. Only one quest is open at a time: opening another closes the first, and a second click closes it. The last row has **Find a group for this quest** and, when a character's log hides some quests under a collapsed header, a note saying so.

**Detailed**: the compact table; click a quest and a panel opens at the right with one row for each character that has it, the online ones first: name, level (in the colour for **that** character's level), class, *main* or *alt* when the account has more characters, online with the zone or offline, *Ready to turn in* or *Failed*, and how old the information is. A character who is offline shows the age of the log it left. Click the quest again, or the close button, to close the panel.

- **Whisper** opens the chat box with a whisper to that character: you write it and send it. It is there for offline characters too (the game will tell you they are not online).
- **Invite** invites to your group. It is only there for characters who are **online** and not already in your group, and not during combat. If you are in a group, you need to be its leader. If the game refuses the invitation to the addon, a line in chat says that nothing was sent.
- **Find a group for this quest**, at the bottom, opens **Create group** of the [[group finder|Groups]] already filled in: the kind *Quest*, the quest's name, its ideal levels and your role. Nothing is listed until you press **Create**; if you already have a listed group, **Cancel** brings you back to it.

Accord never whispers or invites by itself.

## What is shared

Your quest log (the quests, their level, group, marks and zone heading, never your objectives or where you are) goes to your guild when you accept, finish or abandon a quest. There is **no switch**: the log is always shared (if an earlier version had it switched off, it is sent again after the update).

## Known limits

- A quest under a heading that is **collapsed** in your quest log may be unknown to Accord, which never opens or closes headings.
- A character who is offline stays listed with the log it had. Somebody who joins later gets it when that player or an officer with Accord is online.

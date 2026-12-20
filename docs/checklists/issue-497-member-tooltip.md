# Issue #497: main, alts and professions in a guildmate's tooltip, and the main in guild chat

The *Main*, *Alts* and *Professions* lines of the player tooltip and the *(main: Name)* of guild chat ([SPEC-05 §5](../specs/SPEC-05-roster-alts-contacts.md), [Guild Roster](../wiki/Guild-Roster.md)). **Nothing here has been tried in the game yet.** It is in `v0.31.0`, not in a published version: install the copy of the repository first.

**You need:** a guildmate with the addon who has an alt in the guild, and one who has two or more alts (ask them to log in once with each character so the lists are shared).

| | Do | Look at |
|---|---|---|
| 1 | Hover an **alt** of a guildmate (in the world, in the party frame, on a nameplate) | the game's tooltip, then **Main** with the main's name, **Alts** with the others (at most 3, then *+N*) and **Professions** with levels |
| 2 | Hover the **main** | **Alts** only (no *Main* line) |
| 3 | Hover somebody with no alt, a player of another guild, an NPC, yourself | no Accord lines, and nothing missing from the game's own tooltip |
| 4 | An alt of yours outside the guild | never named on a tooltip or in chat |
| 5 | Ask the alt to say something in guild chat | the line ends with **(main: Name)** in grey; the player name, the link on it (click it: the whisper menu opens) and the message are the same as without Accord; links in the message still work |
| 6 | Say something yourself with an alt | no label on your own account's lines |
| 7 | `[verify on Forever]` | `/run print(TooltipDataProcessor ~= nil)`; `/accord debug` → *Member tooltip* says `tooltip processor` or `script` and `chat on` |
| 8 | In combat (a training dummy) hover a guildmate you did not hover before, and read guild chat | no lines for the new one, no error, no lag; one you hovered before still shows; chat lines keep their labels |
| 9 | `[verify on Forever]` | inside a dungeon or raid: tooltips and chat have no error (`/console scriptErrors 1`); if the game gives names or messages as secret values the lines are simply missing |
| 10 | `[verify on Forever]` | no *action blocked by an addon* message after hovering players or reading guild chat in combat |

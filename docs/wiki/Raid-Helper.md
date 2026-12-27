# Raid-Helper events

If your guild collects sign-ups with the **Raid-Helper** bot on Discord, an officer can turn such an event into an
**official [[event|Events]]** of Accord: copy its export, paste it in the game. Accord never contacts Discord or
Raid-Helper: an addon has no internet access.

> **Not verified in the game yet**, and Raid-Helper's export has not been tried with a real event. See
> [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## 1. Copy the export

- **JSON** (recommended): open `https://raid-helper.xyz/api/v4/events/<event id>` in your browser, select all the text
  and copy it. The event id is the id of the event's message on Discord.
- **CSV**: copy the CSV export of the event. Its first line must name the columns: a name (`Name`, `Discord name` or
  `User`) and at least one of class, role or status.

## 2. Paste it into Accord

For who may make official events. On the **Schedule** page press **Import from Raid-Helper**, paste with **Ctrl+V** and
press **Check**.

Accord says what it read: the title, the date, how many names matched a member and which matched nobody. **Make the
event** then opens the form of a new official event, filled in. Choose where, and press **Publish**. Nothing is written
before that.

- A CSV has no title and no date: write them in the two fields of the box (`YYYY-MM-DD HH:MM`, realm time).
- The time of a JSON export is turned into the **realm's time**. Check it, above all around a change to or from summer
  time.
- A text that is cut, too big (over 200 KB or 200 sign-ups) or not an export is refused with a message.
- The same paste twice makes two events. To bring in later answers from Discord, make a new event.

## 3. Match the names

Each sign-up is matched to a guild member by, in this order:

1. a match you made by hand before;
2. the **Discord name** in the member's contacts;
3. a character name equal to the Discord name.

Raid-Helper shows the nickname on the Discord server, which may differ. In the box, choose a name that matched nobody,
write the member's character name and press **Match**: Accord remembers it for later pastes. A name that fits two
players is matched to nobody.

## 4. The answers from Discord

| In Raid-Helper | On the event's card |
|---|---|
| Signed up with a class | From Discord: *Coming* |
| Late | From Discord: *Late* |
| Bench, or waiting in the queue | From Discord: *Reserve* |
| Tentative | From Discord: *Tentative* |
| Absence | From Discord: *Not coming* |

They are **not sign-ups and give no place**. A player reads *From Discord: Coming. Answer here to confirm.*, and leaves
that list as soon as they answer in Accord. In the line-up they are under *Not placed*, with their role from Discord.

At most about 60 answers fit; the preview says how many were left out.

## What is shared

The event and the answers of the matched members reach the guild, as for any event. Your hand matches stay on your
computer, and the pasted text is not saved.

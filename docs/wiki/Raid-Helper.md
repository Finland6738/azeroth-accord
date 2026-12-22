# Raid-Helper events

> **New in `v1.0.0`**, with the guild [[events|Events]] on the new sync engine: nothing on this page has been checked in the real game, and Raid-Helper's export has not been tried with a real event yet. Up to `v0.30.0` a paste was an import into the old Events page and could be written into the game calendar; that is gone.

Many guilds collect raid sign-ups with the **Raid-Helper** bot on Discord. Accord can bring such an event into the game: an officer copies the event's export and pastes it, and the paste makes an **official guild event** of Accord. Accord **never contacts Discord or Raid-Helper**: an addon has no internet access, and nothing leaves your computer for them.

## 1. Copy the export

- **JSON** (recommended): open `https://raid-helper.xyz/api/v4/events/<event id>` in your browser, select all the text and copy it. The event id is the id of the event's message on Discord.
- **CSV**: copy the CSV export of the event from Raid-Helper. Its first line must name the columns: a name (`Name`, `Discord name` or `User`) and at least one of class, role or status.

## 2. Paste it into Accord

Who may make official events only (officers, the Guild Master and the ranks they chose). On the **Schedule** page (`/accord schedule`, see [[Events|Events]]) press **Import from Raid-Helper** at the end of the filters' row, paste with `Ctrl+V` and press **Check**.

Accord says what it read: the title, the date and time, how many members matched and which names matched nobody. Then press **Make the event**: the form of a new official event opens with the title and the time of the export, and the places and roles of the guild's target composition. The export has no place and no description: choose where, write what you want, and press **Publish**. Nothing is written before that.

- A CSV has no title and no date: write them in the two fields of the box (date as `YYYY-MM-DD HH:MM`, in the realm's time). The same fields replace those of a JSON export, if you need to correct them.
- The time of a JSON export is turned into the **realm's time**. Check it, above all around a change to or from summer time.
- Text that is not a Raid-Helper export, that is cut, or that is too big (over 200 KB or 200 sign-ups) is refused with a message. Accord only reads the text: it never runs anything from it.
- The same paste twice makes two events: delete the one you do not want. To bring later Discord answers in, paste again and make a new event.

| In Raid-Helper | On the card |
|---|---|
| Signed up with a class | From Discord: *Coming* |
| Late | From Discord: *Late* |
| Bench, or waiting in the queue | From Discord: *Reserve* |
| Tentative | From Discord: *Tentative* |
| Absence | From Discord: *Not coming* |

## 3. Matching names to members

Each sign-up is matched to a guild member, in this order:

1. a match you made by hand before;
2. the **Discord name** in the member's contacts (the one the game shows, or the one they typed in the settings);
3. a character name of the guild equal to the Discord name.

Capital letters, a leading `@` and a trailing `#0000` do not matter. All the characters of a player count as one: the sign-up goes to the character of the class they signed up with, else to the one of their season declaration, else to their main. A name that fits two players is matched to nobody.

Raid-Helper shows the **nickname on the Discord server**, which may differ from the name in Accord. In the box, under the preview, choose a name that matched nobody, write the member's character name and press **Match**: Accord reads the same text again, and remembers the match for later pastes.

## 4. From Discord

The answers of Discord go with the new event, in its line-up record (one record, the officer's: nobody writes somebody else's answer). They are **not sign-ups and give no place**:

- The card has a list **From Discord** with each answer, for everybody. A player reads *From Discord: Coming. Answer here to confirm.*, and **leaves the list as soon as they answer in Accord**, with any character, also with *Not coming*.
- In the **line-up** page they are under *Not placed*, with their role from Discord; *Fill by role* counts *Coming* and *Late* as sure. Placed, they are marked *added by hand* until they answer.
- At most about 60 answers fit; the preview says how many were left out (the last ones: not coming, then tentative).

## What is shared

- The **event** and the **answers of the matched members** (their character, answer and role) reach the guild with the event, as for any guild event.
- Your **hand matches** stay on your computer and are never sent; a hand match is removed when that character leaves the guild.
- The pasted text itself is not saved.
- Nothing is written into the game calendar, and nothing here records who was at a raid.

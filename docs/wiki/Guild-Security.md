# Guild security

> **New in `v0.21.0`**. Nothing on this page has been checked in the real game.

**Guild security** is for **officers**. It gives each character in the guild a light and a score that say how **unusual** the activity Accord observed is, so that you know where to look first. It is a hint, **never proof**: Accord does nothing by itself. It never kicks anyone, changes a rank or a note, or writes to a player. The officers decide, by hand.

A member sees nothing of it in the addon. This page is where the guild can read what the officers' addons observe (below).

## What Accord observes

While at least one officer with Accord is online, that officer's addon notes, for every character of the guild:

- when it **comes online and goes offline** (a session), and how long it stays;
- the **kind of zone** it is in (a capital, a starting zone, an instance, the open world) and the most frequent capital or starting zone;
- its **level**, and how fast it grows per hour online;
- **how many messages** it writes in guild chat, **never the text**;
- the **group time** with players of other accounts, and the accounts it proved to share with other guild characters (from the declared alts);
- whether it **alternates** with another character (one goes out as the other comes in), and whether it is online **outside a guild raid** when the guild raids.

Only **weekly totals** are kept (8 weeks, then lifetime totals), never a list of logins with the hour, never a position, never the zones visited. The officers' addons share them **only among officers**, on the officer channel once it works; a member's addon stores and receives nothing.

Accord sees only what happens while an officer with Accord is online: the page always says how many hours were observed. With too little observed, the light is grey and there is no number.

## The Security page

*Officers → Security* (icon `security`). A table, one row per character:

| Column | What it shows |
|---|---|
| Character, Account | The character and the proved account (a main and its alts) |
| Light | A shape, a word and the score from 0 to 100 |
| Main facts | For example *always in Orgrimmar*, *short sessions*, *Probably an alt of Name* |
| Label | The label an officer set, if any |
| Observed | How long the character was observed |

The lights each have their own **shape and word**, never a colour alone:

| Light | Word | Score |
|---|---|---|
| Green circle | Usual activity | 0–39 |
| Yellow triangle | Worth a look | 40–64 |
| Red octagon | Unusual activity | 65–100 |
| Empty circle | Not enough data | no number |

The line above the table says the hours observed, the state of the officer channel and *A hint, not proof*. Until the guild has about 10 hours of officer time online in the last 4 weeks the page shows *Accord is still observing* instead of rows.

You can filter by light and by label, show or hide the **cleared** characters and the **former members** that still have a label, and sort by score. On a small window the columns *Main facts*, *Observed* and *Account* leave first.

Officers can also add a **Security** column to the roster (column chooser; it is not on by default): the shape and the score, with the facts in the tooltip. A member never has it.

## Labels

Click a row to open the member card. **Right-click** it for the menu: **Set label…**, **Remove label**, **Open member card**, **Whisper**, **Invite**. The same is in the *Security* section of the member card. **Remove label** asks for **Confirm** (from the menu it opens the label window). The four labels:

- **Suspected**: keep an eye on it; the score does not change.
- **Verified**: you checked who it is; the character leaves the signal (*Cleared*).
- **Legitimate**: unusual but explained (*Cleared*).
- **Malicious**: confirmed hostile, for example it passes information to a rival guild or scams members. The light stays red whatever the score, and a **reason is required**. Accord still does nothing by itself.

A label records who set it and when, may have a short reason (up to 120 characters), and is seen by every officer, also after the character leaves and comes back. Removing a label is also shared. Labels, scores and facts are **never** in an export or a backup.

## Account links to check

*(From `v0.31.0`. Not tried in the game yet.)* *Officers → Account links* lists, for officers only, the places where Accord's way of joining characters into one player rests on little. It is **read-only**: it changes nothing about how characters are joined, sends nothing and uses only what your addon already holds. It never shows a BattleTag or an account key. Each row says which characters and what to look at; it is **a thing to check, never an accusation**.

| Kind | What it means |
|---|---|
| **Two account keys** | Characters that confirm each other as one player, but whose addons give two different account keys. It happens with a new computer or a reinstall. |
| **Same BattleTag only** | Characters joined only because their addons say the same BattleTag, while their own lists do not confirm each other. Accord counts them as one player (one like, one row) but never lends one's contacts or bank deliveries to the other. |
| **One-way link** | One character lists another as its own, but the other does not list it back (or has no Accord record to say so). Accord does not join them. |

Click a row to open the card of its first character; the chips and the search box filter the list. A member sees none of this: the page is not there.

## Limits

- It cannot see what happens while no officer with Accord is online.
- A bank alt, a new player who comes and goes, or a streamer can look unusual: that is why the words are neutral and why *Legitimate* exists.
- An officer who is demoted loses all of it from their computer; if promoted again, the others send it back.
- In the demo (`/accord demo`) the page shows an invented guild; nothing is observed or sent.

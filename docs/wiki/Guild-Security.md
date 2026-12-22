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

Only **weekly totals** are kept (8 weeks, then lifetime totals), never a list of logins with the hour, never a position, never the zones visited. (With the score of version 2, below, the totals also say which days a login falls on and the time of day in 15-minute slots, still never a list.) The officers' addons share them **only among officers**, on the officer channel once it works; a member's addon stores and receives nothing.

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

## The score of version 2 (issue 829)

> **Not on yet.** The score below is built and tested offline but **switched off**: it is behind the officers' switch `securityv2`, which stays **off** until the sync change-over of the guild (M31.4) is done and the owner says so. Until then officers see the first version described above. Nothing here has been checked in the real game.

Version 2 looks for **low-integration characters**: very short logins, "check-in" logins, absence from the evening, little play and never grouped with other players. It also observes **which days** a login falls on, **how long** it lasts and the **time of day in 15-minute slots**, still only as counters: never a list of logins.

**Nine signals in five families.** A family is a kind of behaviour; two signals of one family are one behaviour seen twice, never two confirmations.

| Family | Signals |
|---|---|
| Session behaviour | short sessions (under 5 minutes), check-in days |
| Time | absence from the prime band, regularity of login times |
| Guild integration | low activity together with isolation, raid avoidance |
| Character activity | stalled levels, zones (capital and starting zone) |
| Communication | silence in guild chat (the number of messages, never the text) |

**The lights.** Same shapes and words as above. **Red needs two independent families**: a total of 65 or more that rests on one family only is shown as **yellow** with the line *Only one kind of signal*. No family can reach red alone.

**N/A is not 0.** A signal that cannot be computed (too few sessions, fewer than 14 observed days for the check-in days, too little of the evening seen by officers, too few comparable members) is shown as *n/a* with the reason; it adds no points and is never spread over the others. *Prime time: 0* and *Prime time: n/a* mean different things. If fewer than 3 of the 5 families can be computed, or under 60 of the 100 points, the whole score is *Not enough data* (grey).

**The check-in pattern.** A day with two or more short logins (under 30 minutes) and none longer is a *check-in day*. Many of them give **Worth a look** and the tooltip adds that an honest player with little time who logs in briefly twice a day looks the same. It never implies guilt.

**A declared and verified alt.** A character whose account link is proved (both lists confirm it) and not contested is **yellow at most**; the raw score stays visible to officers (*72/100, shown as yellow: declared alt of Name*). It is never made green automatically: *Legitimate* stays an officer's decision. A link that is only a public note, or one that is contested (the other list no longer confirms it, or the character has the label *Suspected* or *Malicious*), gets the normal light. *(How "verified" and "contested" are read is still open for the owner: SPEC-10 Q350.)*

**The prime band.** The evening hours that count as prime time (by default 20:00–24:00, guild realm time) are a setting under the table of *Officers → Security*, for officers only and only with `securityv2` on. Changing it does not reclassify the past: weeks recorded with another band are ignored by that signal, which stays *n/a* until enough weeks with the new band are observed.

**Two long-term scores.** The tooltip shows the long-term score of the first version and the new one **apart**, never added together as if they were alike; the new one appears after 4 folded weeks.

**What officers observe, in short.** Per character and week: the days with logins, how long they last, the time of day in 15-minute slots, the minutes in the prime band, level, zone kind, group time and the **number** of guild chat messages. Only officers' addons keep and share it, only among officers; a member's addon stores and sends nothing, and a member sees nothing. A client of the first version keeps working and ignores the new fields.

**A hint, not proof.** Every tooltip ends with *A hint, not proof: check before acting.* Accord never kicks anyone, changes a rank or a note, or writes to a player: officers look and decide by hand.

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

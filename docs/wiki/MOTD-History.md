# MOTD History

*Italiano: [[Storico del MOTD|MOTD-History-it]]*

> **Not available yet.** The MOTD history is part of milestone M14 and stays **hidden until M14 is complete** (planned for `v0.14.0`): in the addon you have now there is no page, no command and nothing is recorded or sent. Nothing on this page has been checked in the real game.

The **MOTD history** page keeps the past messages of the day of your guild, so you can read the ones you missed. Open it with the **Home** icon of the Accord panel and the **MOTD history** tab, or with `/accord motd`. Accord only reads the guild message: it never changes it.

## Reading

A table with one line per message, newest first:

- **Date**: when a guild member's addon saw the new message. When nobody saw the change happen, it says **between** the last day the old message was seen and the day the new one was found.
- **Message**: the text, without colours and link codes. **(cleared)** means the message was removed.
- **Status**: **Current** marks the message the game shows now.

Click a column title to sort by it, a second click to reverse. The search box looks in the texts. Point at a line to read the whole message and see **who recorded it**. The game does not say who wrote a message, and neither does Accord. **Seen here too** means your own computer saw that change. The same message recorded twice in a row makes one line.

The line under the table says since when the history goes: nothing from before can be known. Entries are kept for **180 days** and the **100** newest are shown. New members see the history too.

## Who records

Any member who uses Accord. When the message changes, officers' addons write it after a few seconds, other members' addons later, and only if nobody else did: the same change gives one entry. A change made while nobody was online is recorded by the first one who logs in, a couple of minutes after the guild data arrived.

## False entries

A member with a modified addon could record a message the game never showed. Officers can select a line and press **Hide entry**, then **Confirm**: it disappears for the whole guild. Officers still see it, marked **Hidden**, and can press **Show again**.

## What is shared

The entries (the text, the time, the character that recorded it) and the officers' hidings go to your guild, to members who use Accord. See [[Privacy and Data|Privacy-and-Data]].

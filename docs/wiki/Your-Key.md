# Your key

> **Not active yet.** This page describes a part of Accord's new way of keeping the guild in sync. It is switched off in every version you can download. It will be switched on for the whole guild together, in `v0.31.0`. Until then there is no key and no such page in the game, and nothing here has been checked in the real game.

## What it is

Guild data go from player to player: there is no server. So how do you know that a text with your name really comes from you? Accord puts a **seal** on what you write, like the wax seal on an old letter. The seal is your key.

- Accord makes it by itself while you play, in a few minutes. **You do not have to do anything.** If you want it at once, press **Make it now** and move the mouse for a few seconds, until the bar is full.
- It is the same for officers: **every officer makes their own key**, on their own computer.
- There is one key for each computer. If you play on two computers you have two.
- The key is **not** a password. You never type it, and nobody ever needs it.

You find it in **Settings**, page **Key**.

![Settings, Key: the key is being made, and an unknown one](../specs/mockups/previews/sync-key.webp)

*Design preview, not a screenshot.*

## What you should know

The key is saved on your computer as plain text, with the addon's data. The game gives addons no better place. **Every addon that you install can read it**, so install only addons you trust. It is never sent to anybody, and it is not in the text of your [[backup|Settings]] nor in `/accord debug`.

If you lose your files nothing bad happens: Accord makes a new key, and your character keeps all its rights.

How random a key made in the game really is has **not been measured yet**. Accord never says that the keys are strong. If the measure shows that they are not, officers will make their key outside the game again.

### No key twice

Accord makes sure that nobody else in your guild has the same key as you. If a new key happens to be one that the guild already knows, Accord simply makes another one; you only see the bar fill once more. If it cannot find a free one after five tries, the page says so: do a `/reload` and try again.

Your BattleTag is mixed into your key, so that two players never get the same one. Everybody in the guild can see your BattleTag, so this is **not** a protection against anybody: it only keeps keys apart.

## "Another player uses your key"

If a character of another player writes with your key, somebody has a copy of your files. Accord makes a new key for you at once and shows a red row in the [[Action Center|Action-Center]]. When the new key is ready, take the old one back (below).

## "An unknown key writes in your name"

Accord tells you when a key that this computer does not know writes for your character. Nearly always it is yours:

- you play on a second computer, or
- you lost Accord's files some time ago: it is your old key.

Then press **It is mine**. If you are sure that it is not, press **It is not mine**.

## Taking a key back

Do this if somebody may have a copy of your files.

1. First get a new key: press **Make a new key** and move the mouse. The old one goes on working until the new one is ready.
2. Under *Old key of this computer* press **Take it back**.
3. Choose **until when the key was only yours**. Choose a moment **before** anybody else could have it. If you are not sure, choose an earlier one.
4. Accord says how many of your records stay. Press **Take it back**, then **Confirm**.

![The moment has to be before anybody else could have the key](../specs/mockups/previews/sync-take-back.webp)

What was written with that key **after** the moment you chose is gone for the whole guild, also what you wrote yourself: you can write it again. What was written before stays, even if the thief deleted it, as long as you do this **within 14 days**. It cannot be undone.

Accord tells the guild at once, and tells it again to who comes online later.

## For officers

Your key is made in the game like everybody's, and **it counts for what you write as an officer** (the handbook, events, notes…). Nobody else makes it, and nobody ever sends it. Your officer key is confirmed by itself, by the Guild Master's computer or by the computers of two other officers, as soon as they hear it. Until then, guildmates who never met you online wait for that confirmation before they show what you wrote as an officer.

![Settings, Key, for an officer](../specs/mockups/previews/sync-officer-key.webp)

### A key made outside the game (optional)

If you prefer, you can still make your key outside the game and paste it, **once for each computer**. It has the same rights as the key that Accord makes.

1. In **Settings**, page **Key**, press **Copy the address**, then Ctrl+C. Open the address in your browser.
2. Download the file `officer-key.html` and open it. It is one small page that works without the internet and keeps nothing.
3. Press **Make a key**, then **Copy**.
4. Back in the game, click in the box, press Ctrl+V, then **Use this key**.

- **Never** paste the key in the chat, in Discord or in an email.
- **Never** give it to anybody: not to another officer, not to the Guild Master, not to somebody who says they are from Accord. Nobody needs it.

Who has it can write in your name. If you made a mistake, make a new key and take the old one back, as above.

On the day of the change-over one officer brings the handbook, the public profile and the blocked players over with their key: [[Bringing the old data over|Bringing-Over]].

## For the Guild Master: Officers' keys

In **Settings**, page **Officers' keys** (only the Guild Master has it), you see every officer of the roster and their keys:

- *confirmed by the Guild Master* or *by N officers*: everything is fine;
- *waiting for a confirmation*: your computer will confirm it within some minutes;
- *No key heard yet*: your computer has not heard a key from this officer. **That does not mean they have none**: they may simply never have been online with Accord at the same time as you since they made it.

![Settings, Officers' keys](../specs/mockups/previews/sync-officer-keys.webp)

You never see anybody's secret part, and you do not make keys for the officers. If an officer's key is in the wrong hands, press **Take back** on their card, choose until when the key was only theirs, then **Take it back** and **Confirm**. It counts at once for the whole guild, and the officer makes a new key on their page **Key**.

## "This copy of Accord belongs to another player"

Accord remembers whose files these are (a fingerprint of the BattleTag, kept only on your computer). If the files were copied from another player, Accord shows only this window and no tabs.

![The window of a copied file](../specs/mockups/previews/sync-copied-file.webp)

Press **Start again**, then **Confirm**. Accord deletes the other player's data from this copy, reloads the interface and makes a new key for you. Deleting the addon would not help: the saved data are in the game's `WTF` folder and would stay.

**Did you change your BattleTag?** Then do not press the button: close the window and log in once with a character that you already played on this computer. Accord takes your new BattleTag and the window does not come back.

## Questions

**I lost my files many times. Am I locked out?** No. Old keys do not take up room. If you make more than four in one month, the next one starts to count when an officer with Accord has been online.

**Who decides that a key is mine?** You do, by playing: the game's server says which character sends a message. Officers' computers then write down whose key it is, so that who was away knows it too.

**I am an officer. Do I still need `officer-key.html`?** No. It is only there for those who prefer it.

See also: [[Two versions of the same thing|Two-Versions]].

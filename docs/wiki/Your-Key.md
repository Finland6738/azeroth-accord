# Your key

Guild data go from player to player: there is no server. So how do you know that a text with somebody's name really
comes from them? Accord puts a **seal** on what you write, like the wax seal on an old letter. The seal is your key.
*Settings → Key*.

> **Not verified in the game yet**, and how random a key made in the game really is has **not been measured**: Accord
> never says that the keys are strong. See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## At a glance

| You read | What to do |
|---|---|
| nothing special | nothing. Accord makes the key by itself while you play, in some minutes |
| *Another player uses your key* | wait for the new key, then [take the old one back](#take-a-key-back) |
| *An unknown key writes in your name* | press **It is mine** or **It is not mine**: [which one?](#an-unknown-key-writes-in-your-name) |
| *This copy of Accord belongs to another player* | press **Start again**: [why?](#this-copy-of-accord-belongs-to-another-player) |

## What to know

- There is one key for each computer. If you play on two, you have two.
- In a hurry? Press **Make it now** and move the mouse until the bar is full.
- The key is **not a password**: you never type it, and nobody ever needs it.
- It is saved on your computer as plain text, with the addon's data. **Every addon you install can read it**, so install
  only addons you trust.
- It is never sent to anybody, and it is not in your [[backup|Settings#backup-and-restore]] nor in `/accord debug`.
- If you lose your files, Accord makes a new key and your character keeps all its rights.
- If a new key happens to be one that the guild already knows, Accord makes another one.

![Settings, Key: the key is being made, and an unknown one](../specs/mockups/previews/sync-key.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented characters.*

## An unknown key writes in your name

Nearly always it is yours: you play on a second computer, or you lost Accord's files some time ago and it is your old
key. Then press **It is mine**. If you are sure that it is not, press **It is not mine**.

If a character of **another player** writes with your key, somebody has a copy of your files. Accord makes a new key at
once and shows a red row in the [[Action Center|Action-Center]]. When the new key is ready, take the old one back.

## Take a key back

Do this if somebody may have a copy of your files.

1. Get a new key first: press **Make a new key** and move the mouse. The old one works until the new one is ready.
2. Under *Old key of this computer* press **Take it back**.
3. Choose **until when the key was only yours**: a moment **before** anybody else could have it. If you are not sure,
   choose an earlier one.
4. Accord says how many of your records stay. Press **Take it back**, then **Confirm**.

![The moment has to be before anybody else could have the key](../specs/mockups/previews/sync-take-back.webp)

*Design preview, not a screenshot.*

What was written with that key **after** the moment you chose is gone for the whole guild, also what you wrote yourself.
What was written before stays, even if the thief deleted it, as long as you do this **within 14 days**. It cannot be
undone.

## For officers

Your key is made in the game like everybody's, on your own computer, and it counts for what you write as an officer. It
is **confirmed by itself**, by the Guild Master's computer or by those of two other officers, as soon as they hear it.
Until then, guildmates who never met you online wait before they show what you wrote as an officer.

![Settings, Key, for an officer](../specs/mockups/previews/sync-officer-key.webp)

*Design preview, not a screenshot.*

### A key made outside the game (optional)

It has the same rights as the one that Accord makes. Once for each computer:

1. In *Settings → Key* press **Copy the address**, then **Ctrl+C**. Open the address in your browser.
2. Download `officer-key.html` and open it. It is one small page that works without the internet and keeps nothing.
3. Press **Make a key**, then **Copy**.
4. In the game, click in the box, press **Ctrl+V**, then **Use this key**.

**Never** paste the key in a chat or an email, and never give it to anybody: not to another officer, not to the Guild
Master, not to somebody who says they are from Accord. Who has it can write in your name.

## For the Guild Master: officers' keys

*Settings → Officers' keys* shows every officer of the roster:

| You read | What it means |
|---|---|
| *confirmed by the Guild Master*, *by N officers* | everything is fine |
| *waiting for a confirmation* | your computer will confirm it within some minutes |
| *No key heard from this officer yet* | your computer has not heard a key from this officer. They may simply never have been online with Accord at the same time as you |

![Settings, Officers' keys](../specs/mockups/previews/sync-officer-keys.webp)

*Design preview, not a screenshot.*

If an officer's key is in the wrong hands, press **Take back** on their card, choose until when it was only theirs, then
**Take it back** and **Confirm**. It counts at once for the whole guild, and the officer makes a new key.

## This copy of Accord belongs to another player

Accord remembers whose files these are, on your computer only. If they were copied from another player, it shows only
this window.

![The window of a copied file](../specs/mockups/previews/sync-copied-file.webp)

*Design preview, not a screenshot.*

Press **Start again**, then **Confirm**: Accord deletes the other player's data from this copy and makes a new key for
you. Deleting the addon would not help, because the saved data are in the game's `WTF` folder.

**Did you change your BattleTag?** Then do not press the button: close the window and log in once with a character that
you already played on this computer.

## Questions

**I lost my files many times. Am I locked out?** No. If you make more than four keys in one month, the next one starts
to count when an officer with Accord has been online.

**Who decides that a key is mine?** You do, by playing: the game's server says which character sends a message.
Officers' computers then write down whose key it is, so that who was away knows it too.

**Why is my BattleTag mixed into the key?** Only to keep the keys of two players apart. It protects against nobody: your
guild can see your BattleTag.

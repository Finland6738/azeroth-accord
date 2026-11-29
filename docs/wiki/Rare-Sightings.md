# Rare Sightings

*Italiano: [[Avvistamenti dei rari|Rare-Sightings-it]]*

> **Coming in `v0.15.0`**: written, switched off until then. Nothing of it has been checked in the real game.

When you see a rare creature, Accord can tell the guildmates who want to know. It is **opt-in**: off, you send and receive nothing.

## Switching it on

**Settings**, page **Community**: *Share and receive rare sightings*. The officers can switch the feature off for the whole guild on the same page; then it is off for everybody.

## What happens

- You target a rare, a rare elite or a world boss, or its name plate shows, **outside instances and battlegrounds**. Accord asks: a notice "Rare: Scargil in Hillsbrad Foothills" with a **Share** button, good for two minutes. The same button is on the **Sightings** page, and `/accord rares share` does the same. With *Share rares without asking* it is sent at once.
- An **elite** is never offered by itself: target it and use `/accord rares share` or *Share my target*.
- The same creature in the same zone is asked about, and sent, once in 15 minutes, also when somebody else sent it.
- You can send one sighting every 2 minutes and 6 an hour.

## What is sent, and to whom

The creature's name and number, whether it is rare, elite or a boss, **the name of the zone**, alive or dead, and the time. **Never coordinates**, a subzone, a map or a direction.

It goes in whispers to at most **25** guildmates who also switched it on and are online, the ones Accord heard from most recently; in a large guild the others do not get that one from you. It never goes to the guild channel, and who receives it does not pass it on. A guildmate learns that you switched it on at your addon's next greeting, within about 20 minutes.

## The Sightings page

Open it with the **Community** icon and the **Sightings** tab, or with `/accord rares`. The table has **Rare**, **Zone**, **Seen**, **By** and **State** (*Alive* or *Dead*); click a column title to sort. Hover a row to see who else saw it. A notice tells you about a rare a guildmate saw (its switch is in [[Settings|Settings]]; quiet hours apply).

Sightings stay **two hours**, only in memory: they are never saved, not even in the notice history after you log out, and they are not in your backup.

## Known limits

The game may hide a creature's classification from addons; then nothing is offered by itself. A modified addon could invent a sighting, which only costs a notice.

## What is shared

See [[Privacy and Data|Privacy-and-Data]].

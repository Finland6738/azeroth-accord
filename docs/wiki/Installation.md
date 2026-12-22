# Installation

> **Test version.** The first release is `v0.8.0`. It has been tested offline only: the in-game checks are not done yet, so expect problems and [report them](Reporting-Bugs-and-Feedback).

1. Download the zip of the latest release from the repository's *Releases* page.
2. Extract the `AzerothAccord` folder into `<WoW folder>/_forever_/Interface/AddOns/`.
3. Start the game; at the character screen, open *AddOns* and check that Azeroth Accord is enabled.
4. In game, open the guild window: the **Accord** tab is under the four tabs of the game. You can also type `/accord`, or click the Accord button by the minimap.

The interface follows the language of your game client when Accord is translated into it (nine languages), else it is in English; you can also choose it in *Settings → General → Language* (see [Languages](Languages)).

![The Roster in the Italian interface](../specs/mockups/previews/it-roster.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items, because the addon has not been run in the game yet ([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## Updating to `v0.31.0`: the whole guild together, from zero

`v0.31.0` moves the guild to Accord's new sync. **It exchanges nothing with `v0.30.0` or older**, so the whole guild updates on the same day, which the officers choose. The guild's shared data **start from zero**: most of it comes back by itself while people play, one officer brings over the handbook, the guild page and the blocked players, and some things are finished or written down before the day ([[Bringing the old data over|Bringing-Over]]). Nothing is uninstalled and no file is deleted: the old data stay on your computer, where the previous version can still read them. Who has not updated sees the notice *A newer version of Azeroth Accord is used in your guild*; what they change before updating does not come over. Your computer makes your key by itself in some minutes ([[Your key|Your-Key]]).

## Updating to `v0.25.0`: the whole guild together

`v0.25.0` changes how the guild's addons talk to each other (sync protocol 2). **`v0.25.0` and older versions no longer exchange any data**, so the whole guild should update on the same day. Nothing you saved is lost: at the first start Accord keeps a copy of your own data first, and an older Accord keeps its data and catches up once it updates. Members on the old version are told that a newer version is used in the guild; officers see their names in the [[Action Center|Action-Center]]. See also the [[FAQ|FAQ]].

Every member who installs it adds their own data (characters, contacts, recipes): the more guildmates use it, the more complete it is.

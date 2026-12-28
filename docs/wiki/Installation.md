# Installation

Azeroth Accord runs on **World of Warcraft: Forever** only (interface `16001`). It is one folder, with everything it
needs inside.

> **Not verified in the game yet.** The current version, `v1.0.4`, is tested offline on a simulated client only
> ([[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]]).

## Install from a release

1. Open the [latest release](https://github.com/Finland6738/azeroth-accord/releases/latest) and download the addon's
   zip. Do not take the *Source code* archives: they are not the addon.
2. Extract the `AzerothAccord` folder into `<WoW folder>/_forever_/Interface/AddOns/`.
3. Start the game. At the character screen, open **AddOns** and check that *Azeroth Accord* is enabled.
4. Log in and open the guild window: the **Accord** tab is under the four tabs of the game. `/accord` and the Accord
   button by the minimap open it too.

Every member who installs it adds their own data (characters, contacts, recipes): the more guildmates use it, the more
complete it is.

Next: the [[interface tour|Interface-Tour]].

## After the first login

| What | What to do |
|---|---|
| Your characters and profession levels | nothing: they reach the guild by themselves a few seconds after you log in |
| Your recipes | open each profession window once |
| The guild bank | somebody with Accord has to open the vault once |
| Your main character | choose it when Accord asks, or in [Settings](Settings#main-character) |
| Your key | nothing: Accord makes it by itself in some minutes ([Your key](Your-Key)) |

## Update

Replace the `AzerothAccord` folder with the one from the new zip, then **close the game and start it again**: a
`/reload` does not read new files. Your settings and your data are kept. `v1.0.4` works together with `v1.0.0`
to `v1.0.3`: nobody has to update on the same day. While somebody still has `v1.0.2` or older, the donations, the goals
and the time played together can show different numbers to two players.

### From `v0.30.0` or older: the whole guild together

`v1.0.0` brought a new sync that **exchanges nothing with `v0.30.0` or older**, and the guild's shared data **start from
zero**. So the whole guild updates on the same day, which the officers choose.

- Most of the data comes back by itself while people play.
- One officer brings over the handbook, the guild page and the blocked players; some things are finished or written down
  before the day. The steps are in [[Bringing the old data over|Bringing-Over]].
- Nothing is uninstalled and no file is deleted: the old data stay on your computer, where the previous version can
  still read them.
- Who has not updated reads *A newer version of Azeroth Accord is used in your guild*. What they change before updating
  does not come over.

## Remove

Delete the `AzerothAccord` folder. The saved data stay in the game's saved variables
(`<WoW folder>/_forever_/WTF/Account/<account>/SavedVariables/`) until you delete them there too.

## Language

The interface speaks 25 languages and follows the language of your game when it has a translation, English otherwise.
You can choose another one in *Settings → General → Language* ([[Languages|Languages]]).

![The Roster in the Italian interface](../specs/mockups/previews/it-roster.webp)

*Design preview, not a screenshot, with invented characters.*

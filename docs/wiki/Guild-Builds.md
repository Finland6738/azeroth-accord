# Guild builds

*Italiano: [[Build di gilda|Guild-Builds-it]]*

> **Coming in `v0.15.0`**: the data is written and switched off until then; the **Builds** page comes in the next step. Nothing has been checked in the game.

Officers keep a small library of talent builds for the guild: for each class and spec, one list per context (**raid**, **dungeon**, **levelling**, **PvP**), each build with a title and a note. Members look at them and copy them. **Accord never changes your talents**: you pick them yourself in the game.

## Who writes them

Only the **officers** and the Guild Master, as the handbook pages: any officer can edit or remove any build. A member's client cannot write one, and the other clients refuse a build that does not come from an officer. There are at most 5 builds per class, spec and context and 100 for the guild. A removed build stays hidden for 30 days, so a computer that was offline does not bring it back.

## The build code

A build is copied as a short code that **only Accord** reads and writes, for example:

```
ACB1.WARRIOR.3f9a.1342.25._.c4
```

- `ACB1` is the version of the format, `WARRIOR` the class;
- `3f9a` is a print of the shape of the class's talent trees: a code made for trees that changed after a game update is recognised and shown as *Made for other talent trees*, without the tree;
- then the three trees: each chosen talent is its place in the tree (1 to 9, then a to z, row by row from the top) and its rank; `_` is a tree without points;
- the last two characters are a check: a character changed while copying is caught (*The code is damaged*).

It is not the code of another addon or of a talent site, and Accord links no website.

## Where the trees come from

Accord reads the shape of the trees (rows, columns, ranks, prerequisites) **from the game client**, read only. For a class the client does not describe, a table made from the talentsforever.com data (CC BY 4.0) can be added; it is not in the addon yet, and when it is, its credit is in [[About and credits|About]]. Without either, a build of that class shows its code and note only.

For a bug report about the trees, type `/accord debug talents`: it shows the trees as your client gives them (numbers only, no names) to copy.

## Switching it off

**Settings**, page **Community**, from `v0.15.0`: officers can switch the builds off for the whole guild, and each player for themselves.

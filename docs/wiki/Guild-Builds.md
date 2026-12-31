# Guild builds

The officers' advice for every class and spec: a **talent build**, a **gear set**, the **stat priority** and **guides**,
for raids, PvP and questing. Members read them, copy the talent code and see which recommended items they already have.
**Accord never changes your talents and never equips an item.**

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## At a glance

| Page | What it shows |
|---|---|
| **Builds** | one card for each spec, with the talents, the equipment you have, the stats and the guides |
| **Talent trees** | the build drawn like the game's talent window |
| **Equipment** | the gear set, slot by slot, with a mark on the items you have |
| **Stats** | the stats in order, with how much one matters more than the next |
| **Guides** | texts written by the officers |

Open them with the **Builds** icon of the rail (a wrench), or `/accord builds`. All five share one choice: the **class**
and the **spec** at the left, the **content** chips on top. At the start you see your own class, *Raid* and your spec.

![The Builds overview](../specs/mockups/previews/builds-overview.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented data
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

## Talent trees

The three trees side by side, each talent with its rank, and the game's own tooltips. When a spec has more than one
build, a menu chooses among them.

- **Copy code** selects the build's code: press **Ctrl+C**.
- **Open a code** shows the trees of any Accord code you paste, without saving anything.

![The Talent trees page](../specs/mockups/previews/builds-talent-trees.webp)

*Design preview, not a screenshot.*

Besides the three trees, three classes have one more spec for builds: **Guardian** (Druid), **Smiter** (Priest) and
**Shockadin** (Paladin).

## Equipment

Each slot has its item, the officers' note and up to two alternatives. A mark shows what you have: worn, in your bags,
bank or mail, or on another of your characters. It is worked out **on your computer only** and never sent.

![The Equipment page](../specs/mockups/previews/builds-equipment.webp)

*Design preview, not a screenshot.*

## Stats

The stats in the officers' order. Between two of them, a symbol and its words: `>` more important than the next, `>=` a
little more important, `=` as important.

## Guides

The guides of the class at the left, the reader at the right. They hold **no web addresses**. Your client asks an
officer who is online for them when you open the page; if none is, you see the ones you received before.

![The Guides page](../specs/mockups/previews/builds-guides.webp)

*Design preview, not a screenshot.*

## Search

The search box works on all five pages. It finds a build by class, spec, content, author, title, talent, item, stat or
guide; every word must be found. The cards say **why** they matched, for example *Talent: …*.

## For officers

Any officer can write, edit or remove; members only read.

- **Talent trees**: **New build** or **Edit**, then click a talent to add a rank, right-click to remove one (with
  **Shift**, all of them). **Save** works when every point is spent. You can also paste a code, **Use my talents**, or
  **Import from Wowhead** with a link of its talent calculator for WoW Forever; the link is not stored or opened.
- **Equipment**: type an item number in a slot, or Shift-click an item link. Accord warns when it does not go there.
- **Stats**: add them in order, choose the relation with the next, and a short note.
- **Guides**: title, spec, content and text (`#` heading, `##` smaller heading, `-` list, `1.` numbered list).

If another officer saved the same thing while you were editing, you are asked before saving over it. A notice tells
members of the class when something new is written for them. The builds can be switched off for the whole guild in
[[Settings, Community|Settings#community]].

## The build code

```
ACB1.WARRIOR.3f9a.1342.25._.c4
```

A short code that **only Accord** reads and writes: the format, the class, a print of the shape of the class's trees,
the three trees, and a check. A code made before a game update changed the trees shows as *Made for other talent trees*;
a mistake in the copy as *The code is damaged*.

## Where the names come from

The layout of the talent trees of all nine classes (rows, ranks, arrows and the name of each icon) comes with the
addon, from [talentsforever.com](https://talentsforever.com) (CC BY 4.0), so officers can write builds for every class.
Icons, items, stats and tooltips are drawn or read by your game, in its language. A talent of a class other than yours can
show its rank without a tooltip. After a game update that changes the trees, a new version of Accord is needed. If a
class's trees look wrong, send `/accord debug talents` with your [[report|Reporting-Bugs-and-Feedback]].

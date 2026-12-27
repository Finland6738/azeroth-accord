# Two versions of the same thing

Two officers open the same handbook page and both press **Save**. Accord keeps **both texts**, shows the newest one, and
lets an officer choose. This page explains the lines you can read at the foot of a page, and how officers settle them.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

## What a page can say

Most of the time it says nothing: everything is in order.

| You read | What it means | What to do |
|---|---|---|
| **Two versions** | two people changed this without knowing of each other. The newest one is shown | nothing: an officer chooses |
| **A newer version is missing** | somebody wrote a newer version, and nobody who is online has it | nothing: it comes by itself |
| **Waiting for an officer** | a change is here, but Accord does not know yet whether its author may write it. It is not shown | nothing: it appears when an officer or the author is online |
| **Only on this computer** | you wrote it, and nobody else has received it yet | nothing: it goes out when a guildmate with Accord is online. Until then, do not delete Accord's files |

![A handbook page that two officers changed at once, and another one that waits for its newest text](../specs/mockups/previews/sync-two-versions.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented characters.*

## For officers: to review

*Officers → To review* lists what needs you. It is also in the [[Action Center|Action-Center]].

1. Click a row. You see both texts, with who wrote them and when; what is different is bright.
2. Press **Keep this one** under the text you want.

The whole guild then sees that text, written again **with your name**, because you chose it.

![Officers, To review: both texts side by side](../specs/mockups/previews/sync-to-review.webp)

*Design preview, not a screenshot.*

- **Open its page** is for a bit of both: what you save there takes the place of both texts.
- If one of the two is *Deleted*, keeping it deletes the record for everybody.
- Announcements belong to their author: if somebody wrote one from two computers, only they can choose.

### By a former officer

A change can arrive after its author stopped being an officer. Accord does not show it to the guild, and asks you:

- **Accept the change**: the guild sees it, and the author's name stays.
- **Leave it out**: nothing changes for the guild, and you are not asked again.

## The default pages

If somebody presses *Create the default pages* late, the empty pages never cover one that your guild wrote or deleted.

Who wrote what is proved by [[a key|Your-Key]].

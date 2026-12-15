# Two versions of the same thing

> **Not active yet.** This page describes what Accord will show with its new way of keeping the guild in sync. It is switched off in every version you can download. It will be switched on for the whole guild together, in `v0.31.0`. Until then nothing on this page appears in the game, and nothing has been checked in the real game.

Two officers open the same handbook page and both press **Save**. Today the later one wins and the other text is gone for everybody but its writer. With the new sync **both texts stay**, and an officer chooses.

![A handbook page that two officers changed at once, and another one that waits for its newest text](../specs/mockups/previews/sync-two-versions.webp)

*Design preview, not a screenshot: drawn from the addon's own layout and texts with invented characters.*

## What a page can say

Most of the time it says nothing: everything is in order. When there is something to know, a line at the foot of the page says what and how many. Put the mouse on it to read more.

| You read | It means | What you do |
|---|---|---|
| **Two versions** | Two people changed this at the same moment. The newest one is shown. | Nothing. An officer chooses. |
| **A newer version is missing** | Somebody wrote a newer version, and nobody who is online has it. You see the one before. | Nothing. It comes by itself. |
| **Waiting for an officer** | A change is here, but Accord does not know yet whether its author may write it. It is not shown. | Nothing. It appears when an officer or the author is online. |
| **Only on this computer** | You wrote it, and nobody else has received it yet. | Nothing. It goes out when a guildmate with Accord is online. If you delete Accord's files before that, it is lost. |

Accord does not say things that last a moment: in the first minutes after you log in, data are simply still arriving.

## For officers: To review

**Officers**, page **To review**, lists what needs you. It is also in the [[Action Center|Action-Center]].

![Officers, To review: both texts side by side](../specs/mockups/previews/sync-to-review.webp)

1. Click a row. You see both texts, with who wrote them and when. What is different is bright, what is the same is dim.
2. Press **Keep this one** under the text you want.

The whole guild then sees that text. It is written again **with your name**, because you chose it. Any officer can do this.

- **Open its page** is for when you want a bit of both: what you save in the page takes the place of both texts.
- If one of the two versions is *Deleted*, keeping it deletes the record for everybody.
- Announcements belong to their author: if somebody wrote one from two computers, only they can choose.

### By a former officer

Sometimes a change arrives after its author stopped being an officer. Accord does not show it to the guild, and asks you:

- **Accept the change**: the guild sees it, and the author's name stays.
- **Leave it out**: nothing changes for the guild, and you are not asked again.

## The default pages

If somebody presses *Create the default pages* late, the empty default pages never cover a page that your guild wrote or deleted.

See also: [[Your key|Your-Key]].

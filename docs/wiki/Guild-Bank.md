# Guild bank

> Available from the first release (`v0.8.0`). The addon has not been checked in the real game yet: the first tests are with the owner's guild (the in-game check is [docs/checklists/M5.md](https://github.com/Finland6738/azeroth-accord/blob/main/docs/checklists/M5.md)).

- The game shows the bank only at the vault. Whenever a guildmate with the addon opens it, the addon saves what each tab holds and shares it, so the **Bank** view works anywhere. Each tab shows how old its contents are.
- Tabs that your rank cannot see in the game stay hidden in the addon too.
- **Logs and donations**: deposits and withdrawals are collected over time; the donations list shows who helped the guild in the last 30 days, the last year and in total.
- **Requests**: press *Request* on an item of the bank, or *New request* for gold or something the bank does not hold: ask for it (*Withdraw*, with an optional tip in gold: the *Tip* box appears once an item is in the item box, never for gold), offer an item (*Deposit*) or pledge a *Donation*. Officers approve or reject it and mark it as fulfilled in the **Inbox**; handing the item over happens in the game (mail, trade or the vault). An empty Inbox has a **New request** button. A refused change says why in words (for example *the request has changed in the meantime*).

## Who sees what

- What you see in the vault is shared with the guild so that a guildmate who never visits the vault sees it too, as old as your visit.
- The game does not tell the addon which ranks may see a tab, only whether *your* rank can. So a tab you read is shown to members of your rank and above. A tab read by an **officer** is shared with officers only (on the officer channel) and never reaches the members' computers. If every rank may see a tab but only officers have opened the vault, members see that tab once a member has opened it too.

## The Bank view

![Bank, Tabs: the tab as the game draws it, the guild money and how old the snapshot is](../specs/mockups/previews/bank-tabs.webp)

![Bank, Requests: every item once with its total and where it is, and the Request button of each row](../specs/mockups/previews/bank-requests-accord.webp)

Open it with the **Bank** page of the **Economy** icon or `/accord bank`. The modes (Tabs, Requests, Inbox, Log, Donations, Money) are in a **menu at the left** of the page, each with its icon; the open one is highlighted, and *Inbox* carries, for officers, a red count of the requests that wait. *(new)* With the menu of pages at the side, the modes are under the **Bank** page in that menu, not in a second menu; in the panel inside the guild window and in a narrow window it shows the icons only (point at one for its name), and with the pages at the top the modes are a menu at the left of the page. The Bank is a page of the **Economy** icon of the rail.

- **Tabs**: one chip per tab you may see, the guild's money and how old it is, and the tab laid out like in the game (14 columns of 7 slots). Under the tab chips you read *seen 2 h ago by Bob*: the age of the contents and the guildmate whose addon read them. Hover an item for its tooltip; **click it** to ask for it: the request panel opens on the Requests page with that item and the size of the stack.
- **Requests** *(new; before, a page called *Items* and another with a form and the list)*: one row per item over all the tabs you may see, with the total, where it is and a **Request** button. The search box of the panel filters by item name, item number or tab name.
- With nothing to show yet, the view says so: somebody must open the vault once.

## Logs, donations and money

- **Log**: who deposited or withdrew what, newest first. The game keeps only a short history and shows it only at the vault; the addon adds every visit of a guildmate with the addon to the history, without listing the same event twice, so it grows beyond the game's. Search by name or item. Click a column title to sort by it (a second click reverses). The last column, with the **eye** icon, says **how many guildmates' addons saw the entry**; point at a row to see which ones. The log is what all of them read, put together, so this is how you can tell an entry that many saw from one that only one addon has. One is normal: a fresh entry, or a tab that few ranks can read, is seen by few. A column counts players, not characters, and only the logs your rank may read.
- **Donations**: what each player deposited (gold and items) in the last 30 days, the last 365 days or ever (chips at the top choose the period; click a column title, *Gold*, *Items* or *Deposits*, to change the order), all the characters of a player together. Withdrawals and repairs do not count. The list is visible to every member (the owner may restrict it to officers).
- **Money**: how the guild's money changed over the last 30 days, from what the addons have seen, and under the chart the money log (when, who, what, amount), sortable by its titles.

![Bank, Log: the merged bank log without duplicates](../specs/mockups/previews/bank-log.webp)

![Bank, Donations: deposits per player over 30 days, 365 days or all time](../specs/mockups/previews/bank-donations.webp)

![Bank, Money: the guild's money over the last 30 days](../specs/mockups/previews/bank-money.webp)

## Requests

![Bank, Requests: the side panel of a request, with the item of the row loaded](../specs/mockups/previews/bank-requests.webp)

![The Requests page with numbered notes](../specs/mockups/img/03-bank-requests.webp)

### Making a request

- Press **Request** on the row of an item (point at the button for its name; in a narrow window only the icon shows). A **side panel** opens with that item loaded; you can still change it. Beside the Accord window it stands outside the window, like the member card; inside the guild window it stands at the right of the page, or over it when the page is narrow.
- Or click an item on the **Tabs** page: the same panel opens, with the size of that stack as the quantity. Check it, then press *Send request*.
- Press **New request** above the list to open the panel empty: for **gold**, or for an item that is not in the bank.

- **Withdraw**: ask for an item from the bank, or for gold; **Deposit**: offer an item; **Donation**: promise items or gold. Add how many (how many gold pieces while the item box is empty) and a reason, then press *Send request*. You can have five open requests at once.
- The panel confirms that the request was sent: **Go to Inbox** shows it there, *New request* starts another. The cross or **Esc** closes the panel (beside the Accord window, the first Esc closes only the panel).
- The addon never moves items or gold: after an approval the item reaches you by mail, trade or at the vault, as the officers decide.

### Picking an item from the bank

- In a **Withdraw**, click the item box: a list shows the items of the bank tabs you can see, each with the quantity available. Type part of a name (or an item number) to narrow it, and click a row.
- The line under the box says how many the bank holds and how old that picture is (the age label: hover it to see who read the bank; it dims after seven days). The quantity stops at what is available, and is never more than 9999.
- An item that is not in the list (an old picture, a tab you cannot see, no picture yet): paste its link or write its number. Then only the 1–9999 limit applies. Leave the box empty to ask for gold.
- *Deposit* and *Donation* offer something you have: paste a link or write the number.

### The tip

- When you ask for an item, you may promise a **tip** in whole gold, up to 10000 (leave it empty or 0 for none). It is a plain donation to the guild bank, not a bet or a price: the officers decide your request as they see fit.
- The tip is a **promise**. The addon never moves gold: you pay it by depositing the gold in the guild bank yourself.
- Who sees it: the whole guild, as the rest of the request. In `v0.8.0` the addon shows it only to you (and your other characters), the officers and the Guild Master.
- Once sent, the tip cannot be changed: cancel the request and send a new one.
- A guildmate with an older version of the addon sees the request without the tip.

## The Inbox

The list of the requests is in the **Inbox**, for every member. Every guildmate sees every request, with its status. It shows the open and approved ones; the chips **Show closed ones too** and **Only mine** change that. Each row shows the **date and time**, who asked, the item, the quantity, the tip, the status and the kind with the reason. It starts with the oldest; click a column title to sort by it, for example *Date and time* for the newest first or *Tip* for the highest tip. Hover over a row to read its history. You can **cancel** your own request while it is still open.

### Requests of people who left the guild

A request never expires: it lasts until it is cancelled or answered. When the player who made it leaves the guild, they cannot cancel it any more, so it is closed for them:

- An **officer's** addon closes it, once the whole guild roster has been read and the player has been missing from it for two minutes. If no officer is online, it stays open until one is.
- The status reads **Left the guild** (turn on **Show closed ones too** to see it), the row keeps the player's name and the tooltip says what happened.
- A player who still has another character in the guild has not left: the request stays. This needs the addon's proof that both characters are one account; a shared BattleTag alone is not enough.
- It does not count as a rejected request in the requester ranks. A guildmate with an older version of the addon sees it as *Rejected*.

### For officers

- **Officers** answer with *Approve*, *Reject* (a small window asks for the reason, which you may leave empty) and *Fulfilled*. Only officers can change a request's status: the other addons ignore anything else. *Cancel* and *Fulfilled* close a request for good, so the button first turns into **Confirm**: click it again.
- **Four eyes**: an officer cannot **approve** or mark as **fulfilled** a request of their own account (made with any of their characters): another officer or the Guild Master does it. The two buttons are disabled and say why when you point at them. The **Guild Master** can answer their own request. You can always *Cancel* your own open request, and *Reject* it. The addons also ignore such an approval coming from another player. Two characters count as one account only when the addon can prove it (see [[Guild Roster|Guild-Roster]]); the same BattleTag alone is not enough.
- **Requester ranks** (officers only): an icon before the name, in the colour of the player's class, says how much that player has taken from the bank (its shape says the rank), counting the **withdrawals fulfilled in the last 90 days** by all their characters: a leaf *New* (none), a hand *Occasional* (1–2), a gift *Regular* (3–5), a piggy bank *Frequent* (6–9), a money bag *Very frequent* (10 or more). Point at the icon for the requests asked, fulfilled and rejected, what the player deposited in the same days and the last delivery. Items taken from the vault without a request in the addon are not counted.
- The buttons of a request's row (*Cancel*, *Approve*, *Reject*, *Fulfilled*) have an icon; in a narrow window only the icons show, and pointing at one says its name.

![Bank, Inbox: the requests with the officers' buttons, the counter and one chat line per new request](../specs/mockups/previews/bank-inbox.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items, because the addon has not been run in the game yet ([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

- A red badge with a number appears on the Accord tab of the guild window (and on the panel's Bank tab) when requests are waiting for you. Members never see it.
- When the bank log shows the matching movement (the requester took the item out, or deposited it, or the gold), the row says *Looks delivered*; you still mark it yourself, because handing over stays manual.
- When the money log shows a gold deposit by the requester (any of their characters) after the request, of at least the tip, the row says *Looks paid*. One deposit counts for one tip, the oldest request first; several small deposits are not added up. It is only a hint: check it yourself. The addon records nothing about the payment; after you mark the request as fulfilled, the hint is in its tooltip in the *Inbox* (*Show closed ones too*). The bank log gives rounded times, so an old deposit read late may not be recognised.
- You get one notice (a chat line and, from `v0.15.0`, a box on screen) when a new request arrives; the requester gets one when you approve, reject or fulfil it. Notices are never repeated after a reload, and the first time the addon runs it does not announce the requests that already exist. From `v0.9.0` these notices are part of the notices of the [[Action Center|Action-Center]].

## Guild goals

> **New in `v0.13.0`**. Nothing of it has been checked in the real game.

**Goals** is a page of **Economy** (`/accord goals`): collective targets in materials or gold, such as "500 linen for the guild bags". Officers and the Guild Master press **New goal**: items (a pasted link, a number, or the name of an item your game knows) or gold, how many, for how many days (30 unless you say otherwise, 180 at most), a title and a note. A guild can have at most 5 open goals. **Edit** changes the title, the note and moves the end later (never earlier); what is collected and the target do not change. **Cancel goal** asks for a second click (**Confirm**).

- The **progress** is never typed by anybody: every addon adds up the **deposits** in the guild bank logs between the first and the last day of the goal. Withdrawals and repairs are not subtracted: a goal counts what the guild gave.
- The logs reach Accord only when a member with the addon opens the bank. The page says how old the newest log is, and mutes the bar after 7 days. The game's log times are rounded, so a deposit on the first or last day may fall outside.
- If your rank cannot see some bank tabs, your numbers can be **lower** than an officer's: the page says from how many tabs it counted.
- The game keeps short logs: in a busy bank, old deposits can drop out before an addon reads them. Open the bank now and then.
- A goal **closes** when it is reached (everybody gets one notice) or after its last day. *Closed* shows the goals of the last 90 days. Your addon remembers a goal it saw reached even if the entries leave the logs.
- Click a goal to see its first three contributors (the characters of a player together) and its note. Every column title sorts the list.
- What open goals in items still miss is part of the [[material demand|Professions-and-Recipes]].

Accord never moves gold or items: you deposit by hand, in the game's bank.

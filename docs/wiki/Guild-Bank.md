# Guild bank

The guild bank, readable from anywhere, with a history longer than the game's and requests that the officers answer. The
game shows the bank only at the vault: whenever a guildmate with Accord opens it, Accord saves what it holds and shares
it. *Economy → Bank*, or `/accord bank`.

> **Not verified in the game yet.** See [[What is tested, and what is not|Limits#what-is-tested-and-what-is-not]].

> **Accord never moves gold or items.** After an approval the item reaches you by mail, trade or at the vault.

## At a glance

| Page | What it shows |
|---|---|
| **Tabs** | each tab as the game draws it, with its age, and the guild's money |
| **Requests** | every item once, with its total and where it is. Ask for it from here |
| **Inbox** | the requests of the whole guild, and for officers the answers |
| **Log** | who deposited or withdrew what |
| **Donations** | what each player gave, over 30 days, 365 days or ever |
| **Money** | how the guild's money changed over the last 30 days |

![Bank, Tabs: the tab as the game draws it, the guild money and how old the snapshot is](../specs/mockups/previews/bank-tabs.webp)

![Bank, Requests: every item once with its total and where it is, and the Request button of each row](../specs/mockups/previews/bank-requests-accord.webp)

*Design previews, not screenshots: drawn from the addon's own layout and texts with invented characters and items
([all previews](https://github.com/Finland6738/azeroth-accord/blob/main/docs/specs/mockups/previews/README.md)).*

*seen 2 h ago by Bob* is the age of a tab and the guildmate whose addon read it. With nothing to show yet, somebody has
to open the vault once.

## Requests

1. Press **Request** on an item, click an item on the **Tabs** page, or press **New request** for gold or something the
   bank does not hold.
2. Choose the kind: **Withdraw** (ask for an item or gold), **Deposit** (offer an item) or **Donation** (promise items
   or gold).
3. Write how many and why, then press **Send request**. You can have five open requests.

![Bank, Requests: the side panel of a request, with the item of the row loaded](../specs/mockups/previews/bank-requests.webp)

![The Requests page with numbered notes](../specs/mockups/img/03-bank-requests.webp)

*Design previews, not screenshots.*

- An item that is not in the list: paste its link or write its number. An empty item box asks for gold.
- **The tip** is an optional promise in whole gold when you ask for an item: a donation that you deposit yourself.
  Accord shows it to you, the officers and the Guild Master.
- A request cannot be changed: cancel it and send a new one.
- It never expires. If its author leaves the guild, an officer's addon closes it as **Left the guild**.

## The Inbox

Every member sees every request with its status. *Show closed ones too* and *Only mine* change the list; point at a row
for its history. You can **cancel** your own request while it is open.

### For officers

![Bank, Inbox: the requests with the officers' buttons, the counter and one chat line per new request](../specs/mockups/previews/bank-inbox.webp)

*Design preview, not a screenshot.*

| Button | What it does |
|---|---|
| **Approve** | says yes; the item is still to hand over |
| **Reject** | says no, with a reason if you like |
| **Fulfilled**, then **Confirm** | closes the request once the item is handed over |

- **Four eyes**: an officer cannot approve or fulfil a request of their own account; another officer or the Guild Master
  does. The Guild Master can answer their own.
- *Looks delivered* and *Looks paid* are hints from the bank log. You still mark the request yourself.
- **The icon before the name** says how much the player took through requests in the last 90 days: a leaf *New*, a hand
  *Occasional* (1–2), a gift *Regular* (3–5), a piggy bank *Frequent* (6–9), a money bag *Very frequent* (10 or more).
- A red badge on the Accord tab and on *Economy* counts the requests that wait. The requester gets a notice when you
  answer.

## Logs, donations and money

- **Log**: the game keeps a short history and shows it only at the vault. Accord adds up every visit of a guildmate,
  without listing the same event twice. The column with the **eye** says how many guildmates' addons saw an entry; one
  is normal for a fresh one.
- **Donations**: gold and items deposited, all the characters of a player together. Withdrawals and repairs do not
  count. Every member sees it. [Which deposits count](#which-deposits-count) is below.
- **Money**: a chart of the last 30 days, and the money log.

![Bank, Log: the merged bank log without duplicates](../specs/mockups/previews/bank-log.webp)

![Bank, Donations: deposits per player over 30 days, 365 days or all time](../specs/mockups/previews/bank-donations.webp)

![Bank, Money: the guild's money over the last 30 days](../specs/mockups/previews/bank-money.webp)

*Design previews, not screenshots.*

The game rounds the times of its log, and old entries can drop out of it before an addon reads them: open the vault now
and then.

## Which deposits count

A deposit adds to the donations and to the guild goals when **two players'** addons saw it in the bank log, or when an
**officer's** did. All the characters of one player count as one player.

- A deposit that only one other player saw stays in the log and **waits**. Nobody has to do anything special: it counts
  as soon as a second player with Accord opens the vault while the game still lists it.
- So it helps when more than one of you opens the vault from time to time.
- An officer's reading of a tab reaches the members [whose rank may see it](#who-sees-what), so it counts on their screens too.
- Deposits made before this rule arrived count as before, and a goal that was reached stays reached.

The addon does not say that a deposit is false: only that not enough players saw it yet.

### What the pages show

Only when something waits:

| Where | What you see |
|---|---|
| **Donations** | under a player's gold and items, how much of it waits (*+5g waiting*, *+20 waiting*); point at the row to see what makes it count. A player whose deposits all wait comes after the others, with no place |
| **Goals** | *Waiting for a second look* in the goal's tooltip and in the bar under the table. The progress counts the rest |
| **Log** | the tooltip of a deposit that one player saw says that it waits |
| **Inbox**, officers | *Looks delivered* and *Looks paid* add *seen by one player only*; the tooltip of the icon before a name adds what of that player waits |

If the period has deposits and none counts yet, a line over the Donations list says so. On a member's screen the texts
about items speak of the bank logs that reach you.

## Guild goals

*Economy → Goals*, or `/accord goals`: collective targets, such as *500 linen for the guild bags*.

- The **progress** is never typed by anybody: every addon adds up the **deposits** in the bank logs between the first
  and the last day, those that [count](#which-deposits-count). Withdrawals are not subtracted.
- The page says how old the newest log is. If your rank cannot see some tabs, your numbers can be lower than an
  officer's.
- A goal closes when it is reached, with one notice to everybody, or after its last day. Click it for its first
  contributors.
- **Officers**: **New goal** asks for items or gold, how many, for how many days (30 unless you say otherwise, 180 at
  most), a title and a note. At most 5 are open.

## Who sees what

- What you see at the vault is shared with the guild, as old as your visit.
- Tabs that your rank cannot see in the game stay hidden in Accord. The game tells an addon only whether *your* rank can
  see a tab, so a tab you read is shown to your rank and above.
- An **officer's** reading of a tab, its item log included, reaches a rank when a member of that rank or below it has opened
  the tab in the last 30 days: that is how Accord knows the rank may see it. Until then it goes to officers only, so
  it helps that members open the vault from time to time. It takes effect the next time an officer opens the bank.
- A member whose rank does **not** see the tab stops it: their Accord says so at their next visit to the vault, and the
  officer's reading no longer goes to that rank or lower ones.
- If the Guild Master takes a tab away from a rank, that happens as soon as one of its members opens the bank, and
  after 30 days at the latest. What was already received stays on its computers.

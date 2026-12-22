# Guild applications

> **New in `v0.22.0`**. Nothing on this page has been checked in the real game.

A player **without a guild** can send **one application**, with a message, to a guild they found with [[Guild discovery|Guild-Discovery]]. The guild's officers see every application in a table and answer from there: they whisper the player, invite them, or send a ready-made reply.

- **Only through an application.** The guild's profile never offers to whisper its members; the application is the one way in.
- **Accord never acts by itself.** Whisper, Invite and Reply do their work only when an officer clicks the button. The game's own invitation does the inviting.
- **One application per guild.** The same player cannot apply twice to the same guild.

## If you have no guild: apply

1. Discover the guild (right-click a member, **Discover guild**). On the guild's page, under the tags, press **Apply**. The line under the button says *One application per guild: write it with care.*
2. **Step 1, the message.** It is required: at most 300 characters and 6 lines, with a counter. You may also choose the roles you play and your language. Accord adds your character, class, level and, when it knows it, item level, and shows them to you. **Next** does not go on with an empty message.
3. **Step 2, the confirmation.** *It goes to the officers of the guild through the member you asked. You cannot change it after you send it.* **Send application** sends it; **Back** keeps your text.
4. Follow it in **Guilds → My applications**: one row for each application with the guild, the character, the day and the **status** (icon and word, never the colour alone):

| Status | Meaning |
|---|---|
| On its way | Sent, not yet at an officer |
| Held by a member since *date* | A member's Accord keeps it until an officer logs in; the day is when your Accord first heard so |
| With the officers | An officer's Accord has it |
| Accepted | You are in the guild's roster: watch for the invitation |
| Declined | An officer declined it |
| Withdrawn | You withdrew it |
| Expired | Nobody answered in time |
| Not delivered | It could not reach the guild |
| Not accepted | You were blocked by the guild (see below) |

**How long is left.** An open application expires 30 days after you sent it. The *Next* column says the day and how many days are left. In the **last 7 days** it gets a warning icon, and the row's tooltip says what happens: if the application is with the officers and nobody answers, you can never apply to that guild again; if it has not reached an officer, you can apply again. Accord cannot tell whether an officer has read your application, so it does not say.

A number on the **Guilds** icon of the rail and the word *New* show an answer you have not seen yet.

### If Apply is off: Ask now

The application goes through a member you asked since you logged in. If you open a guild you discovered earlier, **Apply** is off and **Ask now** shows under it. Target a member of that guild who is online and click it: it is the same request as *Discover guild*, with the same limits. The line shows that Accord is waiting; when the member answers, **Apply** turns on. If nobody answers in 15 seconds, it says so: try another member. Accord does not remember the names of the members you asked, so it cannot pick one for you.

**Cancel** or **Esc** with a written message asks first: **Keep writing** or **Discard**.

### If it stays "On its way": send it again through another member

An application goes through the member you asked. If that member, and no officer, comes online, the application waits *On its way*. You do not have to withdraw it (and wait a week):

- **Discover the guild again** from another of its members. Accord adds that member to your application, and the next try goes through them.
- In *My applications*, **Send again** sends the **same application** at once through the member of that guild you reached last in this session. The tooltip says who. It is not a new application: it keeps its date and still expires 30 days after you first sent it, and it does not count toward your open applications. You can use it once a minute. The officers see it once, even when it reaches them twice.

### Withdraw, and when you can apply again

**Withdraw** (in *My applications*) asks you to confirm and tells you the date. After a withdrawal you can apply to that guild again **only after seven days**; the Apply button is off until then and says on which day it opens again. After a **decline** or an **expiry** you can **never** apply to that guild again, and the button says so. Only an officer's answer counts as a decline. An application that never reached an officer (it waited with a member for 30 days) does not count, and when you **join a guild**, your open applications to other guilds are withdrawn for you, with no seven-day wait and no "never": the guilds learn it the next time you are without a guild.

### If you are blocked

If the officers block you (for example for repeated applications), your applications no longer reach the guild, and you read only *Not accepted*. You can still ask for the guild's public profile. Nothing says that you were blocked, or by whom.

### Applications while no officer is online

The application goes by whisper through the member you asked (the one you right-clicked) to an officer who is online. If none is, the member **keeps it** and hands it to the first officer who logs in, even hours later. Once the member has told you, the status reads *Held by a member since* and the day; before that it reads *On its way*.

## If you are an officer: the table

The Guild Master and the officers have a page **Officers → Applications**. A **toast** (and a line in the [[Action Center|Action-Center]], module *Applications*) tells you about each new application, once. You can switch it off in *Settings → Notices*.

Every row has the player (with the word *Blocked* if so), the class, the level, the roles, the message (one line; the whole message, language and item level in the tooltip), the date and the status. Every column sorts; the chips *Open*, *Accepted*, *Declined*, *Withdrawn, expired*, *All* and *Archived* filter, each with its count.

| Button | What it does |
|---|---|
| **Whisper player** | Opens the chat on a whisper to the player: you write and send. |
| **Invite to guild** | Uses the game's own guild invitation, when your rank can invite. The application closes as *Accepted* when the player shows up in the guild roster. If the game refuses the invitation to the addon, nothing was sent: a line in chat says so; click again, or type `/ginvite` and the name. |
| **Reply** | Opens a window with a ready-made text (English or Italian, with the guild's name in it). You can edit it; **Whisper** puts it in the chat for you to send. Your changes are kept for your account (200 characters at most); **Default text** brings the original back. |
| **Decline application** | After a confirmation, declines it for good: that player can never apply to your guild again. |
| **Archive** / **Unarchive** | Hides a closed application from the table, **on your computer only**. |
| **Block player** | After a confirmation, stops the player's applications from reaching the guild; open ones close. |

A button that cannot act is off, and its tooltip says why. All the officers see the same applications and the same decisions: the first decision wins.

### The icon on your screen

From the next version the Guild Master and the officers also have a small round **icon on screen** with the **guild emblem** (the emblem of the published profile, or the custom logo when it is shown; a plain shield with the guild's initial when nothing is published). A red badge counts the applications **waiting for an answer**.

- **Left click** opens or closes Accord.
- **Right click** opens the **quick list**: the latest five open applications (player, class and level, date), each with **Invite to guild** and **Decline application** (it asks first, as in the table), then **Open all applications** and **Open Accord**. Escape closes it.
- **Shift-drag** moves the icon; each character keeps its own place. It hides during combat.
- By default it shows only while an application waits: *Settings → Notices → Only when something is pending*. *Notification icon on screen* hides it altogether. The **sound** of a new application is the *Sound* switch of the *Applications* notices, in the same card.

The applications waiting are also a line of the [[Action Center|Action-Center]] (*Guild applications waiting for an answer: 2*, a click opens the table) and of the minimap button's tooltip. A member never sees any of this.

Without a guild, the same icon is the **Guild Finder** icon: its badge counts the answers to your applications that you have not seen yet ([[Guild discovery|Guild-Discovery]]).

### Blocked players

The **Blocked players** list says who is blocked, who blocked them and when, with **Unblock**. A block never expires: it lasts until you unblock. After **Unblock** the player may apply again, under the same rules (a week after a withdrawal, never after a decline). A block stops applications only: the player still gets the guild's public profile when they ask for it.

## Who sees what

- Only the Guild Master and the officers see the table. A member has no page and receives **no copy** of any application: the applications are kept and synced among the officers alone.
- A member's Accord holds an application only while it waits for an officer to log in, and passes it on.
- Nothing about a guild's members goes to the applicant.

## Names in the side bar

Since `v0.22.0` the names under the icons of the side bar are **off for everybody** (a one-time reset: the owner's decision, so that the bar is icons only, with the name in a tooltip). Switch them on again in *Settings → Appearance → Names in the side bar* (or with the arrow button at the top of the bar); Accord keeps your choice from then on. Since the next release the names are written **beside** the icons, in a wider bar, instead of under them.

# German glossary (`Locale/deDE.lua`)

The German table of Azeroth Accord (SPEC-27 §10, M23.3). It is a **first translation**, written for Accord and not copied from the game (LANG-05); native speakers are asked to correct it with the *Translation* issue template. This page keeps the choices, so a fix of one word is a fix everywhere ([ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md)).

## Style

| | |
|---|---|
| **Tone** | *Du*, as the German game client does. Commands and buttons are infinitives or bare nouns (*Öffnen*, *Speichern*). |
| **Quotation marks** | `»…«`, never `„…“` (LANG-40: the fonts of Accord draw them badly). |
| **Punctuation** | No space before `:` `;` `?` `!`. Numbers shown by the addon have no thousands separator (LANG-71); the fixed limits written in a sentence use the German dot (`3.000 Bytes`). |
| **Capitals** | German nouns are capitalised everywhere, in buttons and in running text. Titles are in sentence case. |
| **Gender** | The masculine for general terms (*Spieler*, *Mitglied*, *Offizier*); no star or colon forms, to keep the lines short. |
| **Plurals** | One form for one (`…_ONE`) and one for more. Unknown counts use `(e)`, `(n)` or `(en)` (`%d Gildenkamerad(en)`). |
| **Compounds** | Long compounds are broken with a space only where German allows it (*Gildenkamerad*, *Berufsfenster*). Where a box is narrow the wording is shortened and the tooltip says it whole. |
| **Date and time** | ISO dates and 24 h times as in every language (LANG-72); `JJJJ-MM-TT` in hints. |

## Terms

Game terms follow the words of the German game client's own interface (names only, never sentences).

| English | German | Note |
|---|---|---|
| Guild / guildmate | Gilde / Gildenkamerad | |
| Guild Master / officer / rank | Gildenmeister / Offizier / Rang | |
| Guild bank | Gildenbank | tab = *Reiter*, vault = *Tresor* |
| Roster | Mitglieder | the view and the list of members |
| Member card | Mitgliedskarte | |
| Main / alt | Main / Twink | `Hauptcharakter` in sentences |
| Professions / recipe / craft | Berufe / Rezept / herstellen | |
| Reputation, standing | Ruf | Hasserfüllt, Feindselig, Unfreundlich, Neutral, Freundlich, Wohlwollend, Respektvoll, Ehrfürchtig |
| Raid / dungeon / battleground | Raid / Dungeon / Schlachtfeld | |
| Tank / healer / damage / melee / ranged | Tank / Heiler / Schaden / Nahkampf / Fernkampf | `DPS` stays `DPS` |
| Loot | Beute | loot council = *Beuterat* |
| Whisper | flüstern / Flüstern | |
| Quest | Quest | |
| Talents / build / spec | Talente / Build / Skillung | |
| Auction / bid | Auktion / Gebot | |
| Mail / bags / gold | Post / Taschen / Gold | `g`, `s`, `k` for the coins |
| Season | Saison | season roster = *Saisonliste* |
| Action Center | Aktionszentrale | |
| Notice | Hinweis | |
| Handbook | Handbuch | |
| Announcement | Ankündigung | |
| Poll | Umfrage | |
| Mentor | Mentor | |
| Application / apply | Bewerbung / bewerben | |
| Trial | Probezeit | |
| Legacy | Vermächtnis | the guild's firsts |
| Bounty | Kopfgeld | bingo bounties |
| Kudos, like | Kudos, Like | loanwords, kept |
| Secret Santa | Wichteln | |
| Rally | Sammelruf | |
| Wishlist / shopping list | Wunschliste / Einkaufsliste | |
| Discover (a guild) | Entdecken | |
| Blacklist | Schwarze Liste | |
| Cooldown / lockout | Abklingzeit / Instanzsperre | |
| Quiet hours | Ruhezeiten | |

## Kept in English

`Azeroth Accord`, `Accord`, the theme names `Nebula`, `Aurora`, `Accord`, build codes, `FDCP`, `Raid-Helper`, `Discord`, `BattleTag`, `CSV`, `WTS`/`WTB`, `MS1`/`MS2`/`OS`, `DKP`, `iLvl`, `Patto`, `Casual`/`Softcore`/`Hardcore`, `Housing` and the commands (`/accord …`). The class names of the game arrive in the client's language (LANG-53).

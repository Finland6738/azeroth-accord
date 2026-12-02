# French glossary (`Locale/frFR.lua`)

The French table of Azeroth Accord (SPEC-27 §10, M23.3). It is a **first translation**, written for Accord and not copied from the game (LANG-05); native speakers are asked to correct it with the *Translation* issue template. This page keeps the choices, so a fix of one word is a fix everywhere ([ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md)).

## Style

| | |
|---|---|
| **Tone** | *Vous* in every text addressed to the player, as the French game client does. Infinitives for commands and buttons (*Ouvrir*, *Enregistrer*). The only *tu* is in the ready-made whispers a player sends to another player (`CR_WHISPER`, `ADDONS_WHISPER`, `WISH_WHISPER`, `APPDESK_REPLY_DEFAULT`): guild talk between players. |
| **Quotation marks** | `« … »` with ordinary spaces (not no-break spaces: the fonts of Accord may lack that glyph). |
| **Punctuation** | A space before `:` `;` `?` `!` as French writes them. Numbers shown by the addon have no thousands separator (LANG-71); the fixed limits written in a sentence use the French space (`3 000 octets`). |
| **Capitals** | Sentence case for titles and buttons (*Liste de courses*), names of views as in the rail. Days and months in lower case in running text; the week days are capitalised in the Availability grid. |
| **Gender** | *Joueur*, *membre*, *camarade de guilde* in the masculine, as general terms. |
| **Plurals** | One form for one (`…_ONE`) and one for more; zero takes the plural (`0 membres`). Unknown counts use `(s)` (`%d camarade(s)`). |
| **Date and time** | ISO dates and 24 h times as in every language (LANG-72); `AAAA-MM-JJ` in hints. |

## Terms

Game terms follow the words of the French game client's own interface (names only, never sentences).

| English | French | Note |
|---|---|---|
| Guild / guildmate | Guilde / camarade de guilde | |
| Guild Master / officer / rank | maître de guilde / officier / rang | |
| Guild bank | banque de guilde | tab = *onglet*, vault = *chambre forte* |
| Roster | Effectif | the view and the list of members |
| Member card | fiche du membre | |
| Main / alt | principal / reroll | `reroll` is the word French players use; *personnage principal* in sentences |
| Professions / recipe / craft | Métiers / recette / fabriquer | |
| Reputation, standing | Réputation | Hated … Exalted: Haï, Hostile, Inamical, Neutre, Amical, Honoré, Révéré, Exalté |
| Raid / dungeon / battleground | Raid / donjon / champ de bataille | |
| Tank / healer / damage / melee / ranged | tank / soigneur / dégâts / mêlée / distance | `dps` stays `dps` |
| Loot | butin | loot council = *conseil de butin* |
| Whisper | chuchoter / chuchotement | |
| Quest | quête | |
| Talents / build / spec | talents / build / spé | |
| Auction / bid | enchère / offre | the game's *hôtel des ventes* for the auction house |
| Mail / bags / gold | courrier / sacs / or | `po`, `pa`, `pc` for the coins |
| Season | saison | season roster = *effectif de saison* |
| Action Center | Centre d'actions | |
| Notice | avis | the on-screen popup is also an *avis* |
| Handbook | Manuel | |
| Announcement | annonce | |
| Poll | sondage | |
| Mentor | mentor | |
| Application / apply | candidature / postuler | |
| Trial | essai | |
| Legacy | Héritage | the guild's firsts |
| Bounty | prime | bingo bounties |
| Kudos, like | Kudos, like | loanwords, kept |
| Secret Santa | Père Noël secret | |
| Rally | ralliement | |
| Wishlist / shopping list | liste de souhaits / liste de courses | |
| Discover (a guild) | Découvrir | |
| Blacklist | liste noire | |
| Cooldown / lockout | délai de récupération / verrouillage | |
| Quiet hours | heures calmes | |

## Kept in English

`Azeroth Accord`, `Accord`, the theme names `Nebula`, `Aurora`, `Accord`, build codes, `FDCP`, `Raid-Helper`, `Discord`, `BattleTag`, `CSV`, `WTS`/`WTB`, `MS1`/`MS2`/`OS`, `DKP`, `iLvl`, `Patto` and the commands (`/accord …`). The class names of the game arrive in the client's language (LANG-53).

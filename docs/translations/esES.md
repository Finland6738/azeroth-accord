# Spanish (`esES`, also for `esMX`) glossary

First translation (M23.4), written for Accord and **not yet reviewed by native speakers**. Report a wrong, unnatural or too long text with the *Translation report* issue template ([SPEC-27 §10](../specs/SPEC-27-languages.md)). Game terms follow the names of the game's own Spanish interface, taken as single words and never as copied sentences; the neutral forms are chosen so that a Latin American client reads them too.

## Style

- **Tone**: *tú* (the game uses *tú*). Imperatives in the singular (*Pulsa*, *Elige*, *Escribe*).
- **Quotes**: straight `"…"`; no Spanish opening marks `«»`. Questions and exclamations keep `¿?` and `¡!`.
- **Punctuation**: as in English; decimal point kept in numbers (`%.1f`), thousands with a point in the long texts (`3.000 bytes`).
- **Capitals**: only the first word of a title or button and proper names (Spanish sentence case); days and months start with a capital in the date lists only where English does.
- **Plurals**: one form for one and one for more where English has a `_ONE` key; otherwise the English pattern (`(s)`) is kept.
- **Short labels**: where a column or a drop-down box is narrow, a shorter word is used (`Clases` for *All classes*, `Rangos`, `Profesiones`, `Online`, `Máx.`, `%d jug.`). The width check of `Tests/test_locales.lua` keeps this list honest.

## Terms

| English | Spanish | Note |
|---|---|---|
| Accord, Azeroth Accord | Accord, Azeroth Accord | name, never translated |
| guild | hermandad | the game's word |
| Guild Master | Maestro de hermandad | |
| officer | oficial | |
| rank | rango | |
| roster (view) | Miembros | the view is named by what it lists |
| guild bank | banco de hermandad | |
| vault (bank, at the NPC) | cámara | |
| raid | banda | the game's word (*banda*) |
| dungeon | mazmorra | |
| battleground | campo de batalla | |
| group, party | grupo | |
| loot | botín | |
| loot council | consejo de botín | |
| season | temporada | |
| Season roster | Plantilla de temporada | |
| line-up, bench | alineación, banquillo | |
| Action Center | Centro de acciones | |
| Handbook | Manual | the guild's guide pages |
| Notices | Avisos | |
| Announcements | Anuncios | |
| Polls | Encuestas | |
| Kudos | Kudos | loanword, kept |
| Like | Like | loanword, kept |
| Legacy | Legado | |
| Rare sightings | Avistamientos de raros | |
| Bingo, Quiz | Bingo, Concurso | |
| Secret Santa | Amigo invisible | |
| Builds | Builds | loanword; *talent tree* is *árbol de talentos* |
| gear set | conjunto de equipo | |
| stat priority | prioridad de estadísticas | |
| Mentors | Mentores | |
| trial (member on trial) | prueba / a prueba | |
| tank, healer, dps | tanque, sanador, dps | `ROLE_DAMAGER` keeps `dps` |
| melee, ranged | cuerpo a cuerpo, a distancia | |
| main, alt | principal, alter | `alters` in the plural |
| profession, recipe | profesión, receta | |
| craft (verb), crafter | fabricar, artesano | |
| reputation, Exalted … Hated | reputación; Exaltado, Reverenciado, Honorable, Amistoso, Neutral, Adverso, Hostil, Odiado | |
| quest, quest log | misión, registro de misiones | |
| whisper | susurro, susurrar | |
| cooldown, lockout | reutilización, bloqueo | |
| auction house | casa de subastas | |
| mailbox | buzón | |
| Alliance, Horde | Alianza, Horda | |
| trinket | abalorio | |
| tabard | tabardo | |
| item level | nivel de objeto | short: `NivObj` |
| settings | Ajustes | |
| language | idioma | |
| reload | recargar | |
| Pop out | Separar | |
| elite, rare elite, world boss | élite, élite rara, jefe de mundo | |
| Online / offline | conectado / desconectado | the narrow filter pill uses `Online` |

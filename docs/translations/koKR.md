# Korean glossary (`Locale/koKR.lua`)

The first translation of Accord into Korean (M23.6, [SPEC-27](../specs/SPEC-27-languages.md) §10.2, [ADR 0039](../adr/0039-nine-interface-languages-client-language-or-account-setting.md)). It is written for Accord: no text is copied from the game, from other addons or from websites (LANG-05). For the things of the game it uses the **terms** of the Korean game client, taken as single names. It is a machine-made first draft: **native speakers are asked to read it and to report what is wrong** with the *Translation report* issue template (`.github/ISSUE_TEMPLATE/translation.yml`); a correction changes the key, and this glossary when it is a term (LANG-95).

## Style

| Point | Rule |
|---|---|
| **Tone** | Polite *합니다* / *-세요* in the sentences Accord shows to the player (*저장했습니다*, *고르세요*), as the Korean client does. Buttons, columns and menu entries are short nouns or noun phrases (*저장*, *가입 신청*, *모두 보기*). The texts the player sends to a guildmate (the craft whisper, the wishlist whisper, the addon request, the reply to an applicant) are polite *-요* sentences. |
| **Names** | A player's name takes *님* where a sentence speaks about them (*%s님이 수락했습니다*); a name in a table cell or a list does not. |
| **Particles** | A name or an item from a placeholder takes the double form *을(를)*, *이(가)*, *은(는)*, *(으)로*, *와(과)* when the particle depends on the last letter of a text Accord does not know. |
| **Quotes** | Straight `"…"` around a quoted text, as the Korean client writes them. Commands, key names and codes (`QUIZ1`, `/accord debug`, `YYYY-MM-DD`) stay as they are. |
| **Spaces** | Korean puts spaces between words: the texts wrap at the spaces, like English (SPEC-27 LANG-62). Numbers take their counter without a space (*3명*, *5일*, *2시간*); *레벨* follows the number with a space (*60 레벨*). |
| **Numbers** | `%d`, `%s` and the order of the placeholders are those of English (LANG-64): where Korean wants another order, the sentence is rewritten around them. One form for every number: the `_ONE` keys say the same as the plain ones. |
| **Units** | *골드*, and *골* / *실* / *코* for gold, silver and copper in the short amounts; *분*, *시간*, *일*, *개월*, *년*; *바이트* for the byte counters (a Hangul syllable takes 3 bytes, and the hint of a note says so). |
| **Dates** | `YYYY-MM-DD` and `HH:MM` where the player types a date, the same as English. The chart of gold uses *1월 … 12월*; its date label stays `%d %s` (day, then month) because the order of its two values is fixed [to review]. |
| **Names of Accord** | *Azeroth Accord*, *Accord*, the themes *Nebula*, *Aurora*, *Accord*, `FDCP`, `MS1`, `MS2`, `OS`, `PvP`, `DKP`, `CSV`, `Discord`, `BattleTag`, `Battle.net`, `CurseForge`, `Raid-Helper`, `Wowhead`, `Ko-fi`, `NEBULA` and the build codes stay in Latin letters (LANG-54). The spec names *Smiter* and *Shockadin* are the players' own words and stay in Latin letters. |
| **Font** | Korean is drawn with the game's own font (SPEC-27 §5, LANG-41): Accord's Outfit, Orbitron and JetBrains Mono have no Hangul. |

## Terms

| English | Korean | Note |
|---|---|---|
| Accord, Azeroth Accord | Accord, Azeroth Accord | name, never translated |
| guild | 길드 | |
| Guild Master | 길드장 | |
| officer | 관리자 | the officers' page and tools: *관리자* |
| rank | 등급 | |
| member, guildmate | 길드원 | |
| roster (view) | 길드원 목록 | |
| main, alt | 본캐릭터, 부캐릭터 | short: *본캐*, *부캐* |
| guild bank, vault | 길드 은행, 금고 | |
| deposit, withdrawal | 입금, 출금 | |
| raid | 공격대 | |
| dungeon, instance | 던전, 인스턴스 | |
| battleground | 전장 | |
| group, party | 파티 | the guild group finder: *파티 찾기* |
| leader (of a group) | 파티장 | |
| boss | 우두머리 | |
| loot | 전리품 | |
| loot council | 전리품 위원회 | |
| roll | 주사위 | |
| tank, healer, dps | 탱커, 힐러, 딜러 | melee / ranged: *근접 딜러*, *원거리 딜러* |
| spec | 전문화 | the spec names are the client's (*무기*, *신성*, *냉기* …) |
| talent, talent tree | 특성, 특성 트리 | |
| build (talent build) | 빌드 | |
| gear set | 장비 세트 | |
| stat priority | 능력치 우선순위 | stats: the client's names (*힘*, *민첩성*, *치명타* …) |
| item level | 아이템 레벨 | short column: *템렙* |
| profession, recipe | 전문 기술, 제조법 | |
| skill (profession level) | 숙련도 | |
| craft, crafter | 제작, 제작자 | |
| trainer | 전문 기술 상급자 | short: *상급자* |
| reputation (Accord's view) | 평판 | the game's standings: *증오 … 확고한 동맹* |
| like, kudos | 좋아요, 칭찬 | |
| social index | 사회 지수 | |
| quest, quest log | 퀘스트, 퀘스트 목록 | |
| whisper | 귓속말 | |
| online, offline | 접속 중, 오프라인 | |
| cooldown, lockout | 재사용 대기시간, 귀속 | |
| auction house, auction, bid | 경매장, 경매, 입찰 | |
| mailbox, mail | 우편함, 우편 | |
| Alliance, Horde | 얼라이언스, 호드 | |
| faction (reputation), faction (side) | 세력, 진영 | |
| zone, capital | 지역, 수도 | |
| realm | 서버 | |
| calendar, event | 달력, 일정 | sign up / tentative / decline: *참가 / 미정 / 불참* |
| season, season roster | 시즌, 시즌 명단 | |
| line-up, bench | 편성, 대기 | |
| Action Center | 할 일 센터 | |
| notices | 알림 | quiet hours: *방해 금지 시간* |
| announcements | 공지 | |
| message of the day | 오늘의 메시지 | |
| handbook | 안내서 | the guild's handbook: *길드 안내서* |
| polls | 투표 | |
| board (buy and sell) | 게시판 | WTS / WTB: *판매 / 구매* |
| orders, wishlist, demand, shopping list | 주문, 희망 목록, 수요, 구매 목록 | |
| goals | 목표 | |
| rallies | 소집 | |
| legacy | 길드 역사 | |
| bingo, bounty | 빙고, 현상금 | |
| quiz | 퀴즈 | decks: *문제 모음* |
| Secret Santa | 비밀 산타 | |
| sightings (rares) | 목격 | rare / rare elite / world boss: *희귀 / 희귀 정예 / 필드 우두머리* |
| mentors | 멘토 | |
| trial | 수습 | |
| inactive, absence | 비활동, 부재 | |
| timeline | 연대기 | |
| officer note | 관리자 메모 | |
| applications | 가입 신청 | |
| public profile | 공개 프로필 | |
| discover (a guild) | 길드 알아보기 | |
| blacklist | 차단 목록 | |
| guild security, label | 보안, 라벨 | |
| emblem, tabard | 문장, 휘장 | |
| settings | 설정 | |
| language | 언어 | |
| reload | 다시 불러오기 | |
| pop out | 분리 | |
| demo mode | 체험 모드 | |
| What I share | 내가 공유하는 것 | |

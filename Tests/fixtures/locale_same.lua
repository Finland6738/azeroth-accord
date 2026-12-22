-- Strings that are the same as English on purpose, one list per language (SPEC-27 LANG-91): names, loanwords and bare
-- numbers. Tests/test_locales.lua fails on any other string identical to English; tools/locale_status.py counts them as
-- unchanged. One block per table, KEY = true, in the order of SPEC-27 §2.
return {
itIT = {
	COLL_CHIP = true,   -- #526: "%s (%d)" (a name and a count)
	EVTF_TIME_FORMAT = true,   -- M32.5: the format of a date or a time, as in English
	EVTF_MIN = true, EVTF_H = true, EVTF_HMIN = true,   -- M32.5: the same word or unit in this language
	PRG_COL_RAID = true,   -- #517: "Raid" in Italian too
	MYCH_COL_IL = true,   -- #504: "iLvl" in this language too
	STATE_COUNT = true, REV_TITLE = true, REV_FIELD = true, REVF_NO = true,   -- the new sync engine (M30.4): "%s: %s" and words that are the same
	SENTENCE_SEP = true, SENTENCE_STOP = true,   -- #485: a space and "%s." in this language too
	SHARE_INPUT_PAD = true,   -- "controller" is the Italian word too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	BK_WHY_TITLE = true,   -- "Build: %s", "Talent: %s", "Item: %s": the same word (#421)
	GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPED_ROLE_DAMAGE = true, GPED_ROLE_HEALER = true, GPED_ROLE_TANK = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	RALLY_HOURS = true,   -- "%d h", the rallies' whole hours (issue #384): numbers only
	DIGEST_CHAT_LIKES_ONE = true, DIGEST_CHAT_LIKES = true,   -- "like" is the word in Italian too
	HANDBOOK_TPL_CHAT = true,   -- "chat" too
	GPED_COUNT = true,   -- "12/60", a counter of the profile editor (M20.3)
	NAV_HOME = true, NAV_RAID = true, NAV_COMMUNITY = true,   -- the names of the rail's destinations (ui-style §9.11)
	TL_LINE = true, ONT_OTHER = true, TRI_NOTE_LINE = true, EXPORT_ROSTER = true, EXPORT_CSV = true, EXPORT_DISCORD = true,
	RECRUIT_DISCORD = true, RECRUIT_TANK_ONE = true, RECRUIT_HEALER_ONE = true,   -- "Discord", "tank", "healer" in Italian too
	MEN_TOPIC_PVP = true, MEN_MAIN = true, MEN_NEW_LINE = true,   -- M12.5
	GEAR_ITEM_LINE = true,   -- "%s: %s", the slot and the item (M19.6)
	SHOP_GUILD_ITEM = true, SHOP_TIMES = true, SHOP_PART = true, SHOP_PART_AGE = true, ORD_ITEM_OWNED = true,   -- M13.4: numbers only
	ADDONS_COL_NAME = true,   -- "Addon" in Italian too
	MAP_PARTNER = true,   -- the group graph's tooltip: "name: hours", no words
	BK_OV_BUILD = true, BK_OV_MORE = true,   -- the Builds overview (M18.13): "points · title" and "+2", no words
	MYCH_BAGS = true, MYCH_RECIPES_SHORT = true, MYCH_REST_PCT = true, MYCH_REST_ABOUT = true,   -- My characters (M19.2): numbers only
	ISRCH_WHERE = true, ISRCH_MORE_SHORT = true,   -- Search (M19.3): numbers only
	TMR_HOURS = true, TMR_MINUTES = true,   -- Timers (M19.4): numbers only
	PRG_TIP_REP_TOP = true, PRG_TIP_QTY = true,   -- Progress (M19.5): names and numbers only
	PTN_TIP_CHAR = true,   -- Played with (M19.9): "name: hours", no words
	SPEC_SHOCKADIN = true, SPEC_SMITER = true,   -- the Builds' class menu (fix of 2026-12-01): players' names of specs, the same in Italian
	ADDON_TITLE = true, WINDOW_TITLE = true, VIEW_ROSTER = true, COL_ADDON = true, ONLINE = true, FILTER_ONLINE = true, CARD_MAIN = true, CARD_ALT = true,
	CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, CARD_BATTLETAG = true, CARD_DISCORD = true, SET_DATA_PART = true,
	RV_TITLE = true, REP_LIKE = true, CARD_ACT_LIKE = true, SET_LOOK_SCALE_VALUE = true, SET_TOAST_SECONDS_VALUE = true, GRP_KIND_RAID = true, SEASON_FIELD_HEALER = true, SET_PAGE_COMMUNITY = true, SOC_HOURS = true, SOC_TOP_LINE = true, NEW_MINUTES = true, BANK_TAB_COUNT = true,
	THEME_NEBULA = true, THEME_AURORA = true, THEME_ACCORD = true,
	ABOUT_TAB = true, ABOUT_LINK_REPO = true, DEMO_STATUS = true, SET_BACKUP_TITLE = true,
	COL_OPS_ACCOUNT = true, OPS_GROUP = true,
	GRP_ROLE_T = true, GRP_ROLE_H = true, GRP_FIELD_TANKS = true, GRP_FIELD_HEALERS = true,
	GRP_KIND_PVP = true, GRP_KIND_FARM = true, GRP_ACT_CHOICE = true, GRP_MINUTES = true, GRP_HOURS = true, GRP_AUTO = true,
	EVENTS_NAME_ROLE = true, SHARE_EVENTS_LINE = true, -- M10.5
	RH_PREVIEW_EVENT = true, -- M10.6
	VIEW_SEASON = true, SEASON_FIELD_TANK = true, SEASON_COUNT = true, SEASON_ROLE_TANK = true, SEASON_ROLE_HEALER = true, SEASON_PICK = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true, SHARE_SEASON_LINE = true,   -- M10.3
	VIEW_RAID = true, SOURCE_LOOT = true, SOURCE_ACCORD = true, SOURCE_FDCP = true, FDCP_STATUS = true, RAID_SEASON_LINE = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, ROLE_TANK = true, ROLE_HEALER = true, ROLE_DAMAGER = true, RAID_LOOT = true, RULES_PRESET = true, RULES_COST = true, FDCP_PRESET_PATTO = true, CARD_FDCP = true,
	INTEG_ADDON = true, INTEG_KIND_LOOT = true, INTEG_VERSION_N = true,
	RALLY_KIND_PVP = true,   -- M10.9
	BK_CTX_QUESTING = true,   -- M18.8: "Questing" is the owner's word in Italian too (SPEC-24 §2.3)
	LOOT_SYSTEM_SOFTRES = true, LOOT_SYSTEM_COUNCIL = true, LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true,   -- M11.6
	ORD_ITEM = true, ORD_NOTE_OF = true, ORD_CHOICE_ONLINE = true,   -- M13.2: "2 × name", "name: text", "online"
	BRD_KIND_WTS = true, BRD_KIND_WTB = true, BRD_DAYS_LEFT = true, BRD_HOURS_LEFT = true, BRD_BAR_INFO = true,   -- M13.5
	AUC_MINUTES_LEFT = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_HOURS_HINT = true,   -- M13.10: numbers only
	GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOAL_BAR_INFO = true,   -- M13.9: numbers and names only
	POLL_TOTAL = true,   -- M14.4: numbers only
	VIEW_KUDOS = true, KUDOS_LIKE = true,   -- M14.5: the same word in both
	VIEW_BINGO = true, BINGO_COUNT = true, BINGO_RESULT_ONE = true, SHARE_BINGO = true,   -- M15.4: the same words
	VIEW_QUIZ = true, QUIZ_COL_QUIZ = true, QUIZ_WINNER = true, QUIZ_RANK = true,   -- M15.5: the same word, numbers and names
	VIEW_SANTA = true, NOTICE_MODULE_SANTA = true, SET_COMMUNITY_SANTA = true, SHARE_SANTA = true,   -- M15.5: the name, as in the other Secret Santa keys
	BUILDS_COL_BUILD = true, BUILDS_COL_SPEC = true, BUILDS_CTX_PVP = true, BUILDS_CTX_RAID = true, BUILDS_FIELD_SPEC = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true,   -- M15.7
	QUESTS_ONLINE = true,   -- M16.4: the game's word in both
	QUESTS_HOLDER_OFFLINE = true, QUESTS_HOLDER_ONLINE = true, QUESTS_HOLDER_ONLINE_IN = true,   -- M16.5: the same
	-- M17.4: names, numbers and punctuation only
	LVL_CHOICE_OWN = true, LVL_LEVEL = true, LVL_ALT = true, LVL_RANGE = true, LVL_CRAFTS = true,
	-- M17.6: names, numbers and punctuation only ("in" is the same word)
	LVL_LEVEL_PLAIN = true, LVL_SRC_AT = true, GATH_AT_MOST = true, GATH_PERCENT = true, GATH_MORE = true, GATH_IN = true,
	GATH_ENTRY = true, GATH_BAND_PART = true, GATH_RISE = true,
	GRPF_SLOT = true, GRPF_COUNT = true, GRPF_MEMBER = true,   -- M18.3: names and numbers only
	BANKRANK_TITLE = true,   -- a name and a rank
	GRPC_FLEX = true, GRPC_N_T = true, GRPC_N_H = true, ADDONS_ONLINE = true, ADDONS_OFFLINE = true,   -- M18.4: "Flex", "tank", "healer" in Italian too
	REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, LVL_MENU_LEVEL = true,   -- the services' names; numbers only
	GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_ES = true,   -- M20.2:
	GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_PL = true,   -- codes,
	GPROF_ROLE_TANK = true, GPROF_ROLE_HEALER = true,   -- and "Tank", "Healer" in Italian too
	PLAYED_AXIS = true, PLAYED_HM = true, PLAYED_M = true,   -- M19.12: units that are the same
	DIARY_BOSS_UNKNOWN = true, DIARY_TIP_WHEN = true,   -- M19.13: "boss 672" (the word is the same), "date (age)": placeholders only
	TODO_ACCOUNT = true,   -- M19.14: "Account" in Italian too
	SEC_COL_MAIN = true, SEC_ROW_MINUTES = true,   -- M21.5: "Account", "35 min" in Italian too
	SEC_FACT_HEAD = true, SEC_DURATION = true,   -- M21.4: "<word> · 74/100", "2m 30s": placeholders and units only
	GOLDT_DATE = true, GOLDT_TIP_LINE = true, GOLDT_TIP_CHANGE = true,   -- M19.11: "1 dic", "name: gold": placeholders only
},
frFR = {
	COLL_CHIP = true, VIEW_COLLECTIONS = true,   -- #526: "%s (%d)" (a name and a count); the same word in this language
	SEC_SIG_ZONES = true,   -- M21.8: "Zones" in French too
	RPT_COL_ACTIONS = true,   -- M32.10: "Actions" in French too
	EVTF_TIME_FORMAT = true,   -- M32.5: the format of a date or a time, as in English
	EVTF_TYPE = true, EVTF_DESC = true, EVTF_MIN = true, EVTF_H = true, EVTF_HMIN = true,   -- M32.5: the same word or unit in this language
	EVT_PLACES = true,   -- M32.4: "%d places" in French too
	GBL_COL_NOTES = true, GBL_COL_NOTE = true, GBL_ONE_NOTE = true, GBL_NOTES = true,   -- M33.2: "Notes", "Note", "1 note", "%d notes" in French too
	PRG_COL_RAID = true, PRG_MODE_RAIDS = true,   -- #517: "Raid", "Raids" in French too
	MYCH_COL_IL = true,   -- #504: "iLvl" in this language too
	ADDON_TIP_VERSION = true,   -- "Version %s": the same word
	REVF_NOTE = true, REVF_RAID = true, REVF_CODE = true,   -- the new sync engine (M30.4): "%s: %s" and words that are the same
	GSK_PAGES = true,   -- #486: "Pages" is the French word too
	SENTENCE_SEP = true, SENTENCE_STOP = true,   -- #485: a space and "%s." in this language too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	GPED_ROLE_DAMAGE = true, GPED_ROLE_TANK = true, GPROF_LANG_FIL = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	DISC_SEG_CATALOGUE = true,   -- M24.5: "Catalogue" is the French word too
	RALLY_HOURS = true,   -- "%d h", the rallies' whole hours (issue #384): numbers only
	-- identical to English on purpose: names, loanwords, cognates and bare numbers (M23.3)
	ABOUT_VERSION = true, ABS_TITLE = true, ADDONS_COL_NAME = true, ADDONS_COL_VERSION = true, ADDONS_COL_VERSIONS = true,
	ADDON_TITLE = true, APPDESK_COL_DATE = true, APPDESK_COL_MESSAGE = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true,
	AUC_HOURS_HINT = true, AUC_MINUTES_LEFT = true, BANK_COL_TOTAL = true, BANK_TAB_COUNT = true, BINGO_COUNT = true,
	BK_GEAR_ALT_HINT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true, BRD_COL_KIND = true,
	BRD_HOURS_LEFT = true, BRD_KIND_WTB = true, BRD_KIND_WTS = true, BUILDS_COL_BUILD = true, BUILDS_COL_NOTE = true,
	BUILDS_COL_POINTS = true, BUILDS_CTX_RAID = true, CARD_ACT_LIKE = true, CARD_CONTACTS = true, CARD_LIKES = true,
	COL_ADDON = true, COL_INA_AWAY = true, COL_OPS_ACTION = true,
	COL_TL_WHEN = true, COL_TRI_NOTES = true, COL_ZONE = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true,
	DIARY_BOSS_UNKNOWN = true, DIARY_FACTION_UNKNOWN = true, DIARY_TIP_WHEN = true, DIGEST_CHAT_LIKES = true,
	DIGEST_CHAT_LIKES_ONE = true, DISC_COL_FACTION = true, EMB_BORDER_DOUBLE = true,
	EVENTS_NAME_ROLE = true, EXPORT_COL_DATE = true,
	EXPORT_COL_NOTE = true, EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true,
	GATH_AT_MOST = true, GATH_BAND_PART = true, GATH_COL_AREA = true, GATH_ENTRY = true, GATH_MORE = true,
	GATH_PERCENT = true, GATH_RISE = true, GATH_WINDOW_GOSSIP = true, GEAR_SLOT_19 = true, GOAL_BAR_INFO = true,
	GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_DATE = true, GOLDT_TOTAL = true, GPED_COUNT = true, GPED_DESC = true,
	GPED_FACTION_ALLIANCE = true, GPED_FACTION_HORDE = true, GPED_NOTE = true, GPED_STEP_CONTACT = true,
	GPROF_ACT_1 = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true,
	GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true,
	GPROF_LANG_SHORT_RU = true, GPROF_PACE_1 = true, GPROF_PACE_2 = true, GPROF_PACE_3 = true, GPROF_PART_CONTACT = true,
	GPROF_ROLE_TANK = true, GRPC_FLEX = true, GRPC_N_T = true, GRPC_ZONE = true, GRPF_COL_SLOTS = true, GRPF_COUNT = true,
	GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_AUTO = true, GRP_COL_KIND = true,
	GRP_FIELD_KIND = true, GRP_FIELD_NOTE = true, GRP_FIELD_TANKS = true, GRP_HOURS = true, GRP_KIND_RAID = true,
	GRP_MINUTES = true, GRP_ROLE_T = true, HANDBOOK_COL_DATE = true, HANDBOOK_TPL_CHAT = true,
	HANDBOOK_TPL_COMMUNICATION = true, HANDBOOK_TPL_FAQ = true, HANDBOOK_TPL_QUESTIONS = true,
	HANDBOOK_TPL_SANCTIONS = true, INTEG_ADDON = true, INTEG_VERSIONS = true, INTEG_VERSION_N = true,
	ISRCH_COL_TOTAL = true, ISRCH_MORE_SHORT = true, ISRCH_TOTAL = true, ISRCH_WHERE = true, KUDOS_COL_DATE = true,
	KUDOS_COL_NOTE = true, KUDOS_LIKE = true, LEGACY_FILTER_BOSS = true,
	LOOT_SYSTEM_DKP = true, LOOT_SYSTEM_SOFTRES = true,
	LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true, LVL_COLOUR_ORANGE = true, LVL_COL_SOURCE = true,
	LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_OPTIONS = true,
	LVL_RANGE = true, LVL_RANK_ARTISAN = true, LVL_RANK_EXPERT = true, LVL_SRC_AT = true, MEN_COL_NAME = true,
	MEN_COL_NOTE = true, MEN_NEW_LINE = true, MEN_TOPIC_ADDONS = true, MEN_TOPIC_RAIDS = true, MOTD_COL_DATE = true,
	MOTD_COL_MESSAGE = true, MYCH_ALLIANCE = true, MYCH_BAGS = true, MYCH_COL_FACTION = true, MYCH_HORDE = true,
	MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, NAV_BUILD = true, NAV_RAID = true,
	NEW_MINUTES = true, NOTICE_MODULE_LIKES = true, NOTICE_MODULE_MENTORS = true, OPS_GROUP = true, ORD_ITEM = true,
	ORD_ITEM_OWNED = true, ORD_NOTE = true, PLAYED_AXIS = true, PLAYED_HM = true, PLAYED_M = true,
	POLL_COL_QUESTION = true, POLL_COL_VOTES = true, POLL_FIELD_QUESTION = true, POLL_TOTAL = true,
	PRG_COL_FACTION = true, PRG_COL_TOTAL = true, PRG_COL_ZONE = true, PRG_STANDING_2 = true, PRG_TIP_MAX = true,
	PROV_NOTE = true, QUESTS_COL_ZONE = true, QUIZ_COL_DATE = true, QUIZ_COL_QUIZ = true, QUIZ_RANK = true,
	QUIZ_WINNER = true, RAID_COL_ORANGE = true, RAID_COL_VERSION = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true,
	RARES_CLASS_RARE = true, RARES_COL_RARE = true, RARES_COL_ZONE = true, RECRUIT_ALLIANCE = true,
	RECRUIT_CONTACT = true, RECRUIT_DISCORD = true, RECRUIT_HORDE = true, RECRUIT_TANK_MANY = true,
	RECRUIT_TANK_ONE = true, REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, REP_COL_LIKES = true, REP_LIKE = true,
	REP_MODE_LIKES = true, REP_MODE_MENTORS = true, REP_MODE_SOCIAL = true,
	RH_PREVIEW_EVENT = true, RH_STATE_ABSENCE = true, ROLE_DAMAGER = true, ROLE_TANK = true, RV_TITLE = true,
	SEASON_COL_NOTE = true, SEASON_FIELD_TANK = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true,
	SEASON_PICK = true, SEASON_ROLE_TANK = true, SEC_FACT_HEAD = true, SEC_ROW_MINUTES = true, SET_LOOK_ANIMATIONS = true,
	SET_LOOK_SCALE_VALUE = true, SET_TOAST_SECONDS_VALUE = true, SET_LOOK_VISION_NORMAL = true, SET_NOTIFY_TITLE = true, SHARE_ABSENCE = true,
	SHARE_BINGO = true, SHARE_CONTACTS = true, SHARE_LIKES = true, SHOP_GUILD_ITEM = true, SHOP_PART = true,
	SHOP_PART_AGE = true, SHOP_TIMES = true, SOC_HOURS = true, SOURCE_ACCORD = true, SOURCE_FDCP = true,
	SPEC_AFFLICTION = true, SPEC_COMBAT = true, SPEC_DESTRUCTION = true, SPEC_DISCIPLINE = true, SPEC_PROTECTION = true,
	SPEC_SHOCKADIN = true, SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true,
	THEME_AURORA = true, THEME_NEBULA = true, TL_LINE = true, TMR_HOURS = true, TMR_MINUTES = true, TODO_COL_DUE = true,
	VIEW_BINGO = true, VIEW_BK_BUILDS = true, VIEW_BK_GUIDES = true, VIEW_BK_STATS = true, VIEW_BUILDS = true,
	VIEW_KUDOS = true, VIEW_QUIZ = true, VIEW_RAID = true, WINDOW_TITLE = true,
},
deDE = {
	COLL_CHIP = true, COLL_COL_NAME = true,   -- #526: "%s (%d)" (a name and a count); the same word in this language
	WRN_COL_EVENT = true,   -- M32.9: "Event" is the German word of the events too
	EVTF_TIME_FORMAT = true,   -- M32.5: the format of a date or a time, as in English
	EVT_RESERVE = true, EVT_RESERVE_N = true,   -- M32.4: "Reserve" in German too
	MYCH_COL_IL = true,   -- #504: "iLvl" in this language too
	MYCH_COL_BANK = true,   -- #514: "Bank" in German too
	ADDON_TIP_VERSION = true,   -- "Version %s": the same word
	STATE_COUNT = true, REV_TITLE = true, REV_FIELD = true, REVF_CODE = true,   -- the new sync engine (M30.4): "%s: %s" and words that are the same
	REVF_RESERVE = true,   -- the guild events (M32.2): "Reserve" in German too
	SENTENCE_SEP = true, SENTENCE_STOP = true,   -- #485: a space and "%s." in this language too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	BK_WHY_TALENT = true, BK_WHY_TITLE = true,   -- "Build: %s", "Talent: %s", "Item: %s": the same word (#421)
	GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPED_ROLE_DAMAGE = true, GPED_ROLE_TANK = true, GPROF_LANG_FIL = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	RALLY_AHEAD_IN = true,   -- "In %s": the same words in German (issue #384)
	-- identical to English on purpose: names, loanwords, cognates and bare numbers (M23.3)
	ABOUT_LINKS = true, ABOUT_LINK_REPO = true, ABOUT_TAB = true, ABOUT_VERSION = true, ACT_COL_DETAIL = true,
	ACT_PROVIDER_BANK = true, ADDONS_COL_NAME = true, ADDONS_COL_VERSION = true,
	ADDONS_OFFLINE = true, ADDONS_ONLINE = true, ADDON_TITLE = true, APPDESK_COL_STATUS = true, APP_COL_STATUS = true,
	AUC_AMOUNT = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_GOLD = true, AUC_HOURS_HINT = true,
	BANKLOG_COL_GOLD = true, BANKRANK_TITLE = true, BANKREQ_AMOUNT_GOLD = true, BANKREQ_COL_DETAIL = true,
	BANKREQ_COL_STATUS = true, BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true,
	BINGO_FIELD_TEXT = true, BK_CLASS_COUNT = true, BK_GEAR_ALT_HINT = true, BK_OV_BUILD = true, BK_OV_MORE = true,
	BRD_BAR_INFO = true, BRD_KIND_WTB = true, BRD_KIND_WTS = true, BUILDS_COL_BUILD = true, BUILDS_CTX_DUNGEON = true,
	BUILDS_CTX_PVP = true, BUILDS_CTX_RAID = true, CARD_ACT_LIKE = true, CARD_BATTLETAG = true, CARD_DETAILS = true,
	CARD_DISCORD = true, CARD_FDCP_CREDITS = true, CARD_LIKES = true, CARD_ZONE = true, COL_ADDON = true,
	COL_INA_CHARS = true, COL_INA_MAIN = true, COL_NAME = true, COL_OPS_ACCOUNT = true, COL_OPS_STATUS = true,
	COL_TL_NAME = true, COL_TRI_NAME = true, COL_ZONE = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true,
	DEMO_STATUS = true, DIARY_TIP_WHEN = true, DIGEST_BANK = true, EMB_EMBLEM = true,
	EVENTS_COL_TITLE = true, EVENTS_NAME_ROLE = true,
	EXPORT_CSV = true, EXPORT_DISCORD = true, EXPORT_TITLE = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true,
	FILTER_ONLINE = true, GATH_AT_MOST = true, GATH_BAND_PART = true, GATH_COL_AREA = true, GATH_ENTRY = true,
	GATH_IN = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GATH_WINDOW_BANKER = true,
	GEAR_ITEM_LINE = true, GEAR_SLOT_11 = true, GEAR_SLOT_12 = true, GOAL_BAR_INFO = true, GOAL_KIND_GOLD = true,
	GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_AXIS = true, GOLDT_MODE_GOLD = true, GOLDT_TIP_CHANGE = true,
	GOLDT_TIP_LINE = true, GPED_BANNER = true, GPED_BANNER_N = true, GPED_COUNT = true, GPED_EMBLEM = true,
	GPED_FACTION_HORDE = true, GPED_ITEM_OPTIONAL = true, GPROF_ACT_1 = true, GPROF_ACT_12 = true, GPROF_ACT_13 = true,
	GPROF_ACT_2 = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true,
	GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true,
	GPROF_LANG_SHORT_RU = true, GPROF_PACE_1 = true, GPROF_PACE_2 = true, GPROF_PACE_3 = true, GPROF_ROLE_TANK = true,
	GRPC_FLEX = true, GRPC_ZONE = true, GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true,
	GRP_AUTO = true, GRP_COL_NAME = true, GRP_COL_STATE = true, GRP_FIELD_TANKS = true, GRP_KIND_DUNGEON = true,
	GRP_KIND_ELITE = true, GRP_KIND_PVP = true, GRP_KIND_QUEST = true, GRP_KIND_RAID = true, GRP_ROLE_T = true,
	HANDBOOK_COL_REV = true, HANDBOOK_COL_SIZE = true, HANDBOOK_TPL_CHAT = true, HANDBOOK_TPL_FAQ = true,
	INTEG_ADDON = true, INTEG_VERSION_N = true, ISRCH_BANK = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true,
	KUDOS_LIKE = true, LEGACY_FIELD_TEXT = true, LEGACY_FILTER_BOSS = true,
	LOOT_SYSTEM_CREDITS = true, LOOT_SYSTEM_DKP = true,
	LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true, LVL_COLOUR_ORANGE = true, LVL_CRAFTS = true,
	LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true, LVL_SRC_AT = true,
	LVL_SRC_QUEST = true, MAP_PARTNER = true, MEN_COL_NAME = true, MEN_COL_STATUS = true, MEN_NEW_LINE = true,
	MEN_OFFLINE = true, MEN_ONLINE = true, MEN_TOPIC_ADDONS = true, MEN_TOPIC_DUNGEONS = true, MEN_TOPIC_PVP = true,
	MEN_TOPIC_RAIDS = true, MOTD_COL_STATUS = true, MYCH_BAGS = true, MYCH_COL_GOLD = true, MYCH_COL_REALM = true,
	MYCH_HORDE = true, MYCH_PART_BANK = true, MYCH_PART_MONEY = true, MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true,
	MYCH_REST_PCT = true, NAV_BUILD = true, NAV_COMMUNITY = true, NAV_RAID = true, NEWS_FIELD_BODY = true,
	NOTICE_MODULE_LIKES = true, ONLINE = true, ONT_OTHER = true, OPS_ENTRY_NAME = true, OPS_GROUP = true,
	ORD_CHOICE_ONLINE = true, ORD_ITEM = true, ORD_ITEM_OWNED = true, ORD_NOTE_OF = true, POLL_RESULTS_LIVE = true,
	POLL_TOTAL = true, PRG_COL_QUEST = true, PRG_COL_ZONE = true, PRG_MODE_QUESTS = true, PRG_QUEST_ID = true,
	PRG_STANDING_4 = true, PRG_STATE_ELITE = true, PRG_TIP_QTY = true, PRG_TIP_REP_TOP = true, PTN_MODE_GRAPH = true,
	PTN_TIP_CHAR = true, QUESTS_COL_QUEST = true, QUESTS_COL_ZONE = true, QUESTS_HOLDER_OFFLINE = true,
	QUESTS_HOLDER_ONLINE = true, QUESTS_HOLDER_ONLINE_IN = true, QUESTS_ONLINE = true, QUESTS_TIP_ELITE = true,
	QUIZ_COL_QUIZ = true, QUIZ_RANK = true, QUIZ_WINNER = true, RAID_COL_ORANGE = true, RAID_COL_STATUS = true,
	RAID_COL_VERSION = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RALLY_KIND_PVP = true,
	RARES_CLASS_ELITE = true, RARES_COL_ZONE = true, RECRUIT_DISCORD = true, RECRUIT_HORDE = true,
	REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, REP_COL_LIKES = true, REP_LIKE = true, REP_MODE_LIKES = true,
	RH_PREVIEW_EVENT = true, RULES_COST = true, RV_COL_DETAILS = true, RV_COL_STATUS = true,
	RV_TITLE = true, SEASON_COUNT = true, SEASON_FIELD_TANK = true, SEASON_MS1 = true, SEASON_MS2 = true,
	SEASON_OS = true, SEASON_PICK = true, SEC_COL_MAIN = true, SEC_FACT_HEAD = true, SET_DATA_PART = true,
	SET_LOOK_SCALE_VALUE = true, SET_TOAST_SECONDS_VALUE = true, SET_LOOK_VISION_NORMAL = true, SET_PAGE_COMMUNITY = true, SHARE_BATTLETAG = true,
	SHARE_BINGO = true, SHARE_DISCORD = true, SHARE_EVENTS_LINE = true, SHARE_LIKES = true,
	SHARE_QUESTS_ID = true, SHARE_SEASON_LINE = true, SHOP_BANK = true, SHOP_BANK_N = true, SHOP_GUILD_ITEM = true,
	SHOP_PART = true, SHOP_PART_AGE = true, SHOP_TIMES = true, SOC_COL_INDEX = true, SOC_TOP_LINE = true,
	SOURCE_ACCORD = true, SOURCE_FDCP = true, SPEC_FROST = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true,
	TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true, THEME_AURORA = true, THEME_NEBULA = true,
	TL_LINE = true, TMR_COL_DETAIL = true, TODO_ACCOUNT = true, TRI_NOTE_LINE = true, VIEW_BANK = true, VIEW_BINGO = true,
	VIEW_BK_BUILDS = true, VIEW_BUILDS = true, NAV_GROUPS = true, VIEW_KUDOS = true, VIEW_QUESTS = true,
	VIEW_QUIZ = true, VIEW_RAID = true, WINDOW_TITLE = true,
},
esES = {
	COLL_CHIP = true,   -- #526: "%s (%d)" (a name and a count)
	EVL_ROLES = true,   -- M32.6: "Roles" in Spanish too
	EVTF_TIME_FORMAT = true,   -- M32.5: the format of a date or a time, as in English
	EVTF_MIN = true, EVTF_H = true, EVTF_HMIN = true,   -- M32.5: the same word or unit in this language
	MYCH_COL_IL = true,   -- #504: "iLvl" in this language too
	STATE_COUNT = true, REV_TITLE = true, REV_FIELD = true, REVF_NO = true,   -- the new sync engine (M30.4): "%s: %s" and words that are the same
	SENTENCE_SEP = true, SENTENCE_STOP = true,   -- #485: a space and "%s." in this language too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	BK_WHY_TITLE = true,   -- "Build: %s", "Talent: %s", "Item: %s": the same word (#421)
	GPED_ROLE_DAMAGE = true, GPROF_LANG_FIL = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	RALLY_HOURS = true,   -- "%d h", the rallies' whole hours (issue #384): numbers only
	ONLINE = true,   -- the filter pill is narrow: "Online", as in many Spanish clients
	-- M23.4: names, loanwords (Addon, Discord, Social, Normal, Flex), counters and bare placeholders, the same in Spanish
	ABOUT_TAB = true, ADDONS_COL_NAME = true, ADDON_TITLE = true, APPDESK_COL_ROLES = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true,
	AUC_GOLD = true, AUC_HOURS_HINT = true, AUC_MINUTES_LEFT = true, BANKRANK_TITLE = true, BANK_COL_TOTAL = true, BANK_COPPER = true,
	BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true, BINGO_RESULT_MANY = true, BINGO_RESULT_ONE = true,
	BK_CLASS_COUNT = true, BK_GUIDE_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true, BRD_DAYS_LEFT = true,
	BRD_HOURS_LEFT = true, BUILDS_COL_BUILD = true, CARD_ACT_LIKE = true, CARD_BATTLETAG = true, CARD_DISCORD = true, CARD_LIKES = true,
	COL_ADDON = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true, DIARY_TIP_WHEN = true,
	DIGEST_CHAT_LIKES = true, DIGEST_CHAT_LIKES_ONE = true, EVENTS_NAME_ROLE = true,
	EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true, GATH_AT_MOST = true,
	GATH_BAND_PART = true, GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GEAR_ITEM_LINE = true,
	GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO = true, GOAL_WHO_ONE = true, GOLDT_AXIS = true, GOLDT_DATE = true,
	GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true, GOLDT_TOTAL = true, GPED_COUNT = true, GPROF_LANG_SHORT_DE = true,
	GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true,
	GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true, GPROF_PACE_1 = true, GRPC_FLEX = true,
	GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_AUTO = true, GRP_HOURS = true, GRP_MINUTES = true,
	HANDBOOK_COL_SIZE = true, HANDBOOK_COUNT = true, HANDBOOK_TPL_CHAT = true, HANDBOOK_TPL_GENERAL = true, INTEG_ADDON = true,
	INTEG_VERSION_N = true, ISRCH_COL_TOTAL = true, ISRCH_MORE_SHORT = true, ISRCH_TOTAL = true, ISRCH_WHERE = true, KUDOS_LIKE = true,
	LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true,
	LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true, LVL_SRC_AT = true,
	MAP_PARTNER = true, MEN_COL_NAME = true, MEN_NEW_LINE = true, MEN_NOTE_COUNT = true, MEN_TOPIC_ADDONS = true, MYCH_BAGS = true,
	MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, NAV_BUILD = true, NAV_PERSONAL = true, NEW_MINUTES = true,
	NOTICE_MODULE_LIKES = true, NOTICE_MODULE_PERSONAL = true, ONT_OTHER = true, OPS_GROUP = true, ORD_ITEM = true, ORD_ITEM_OWNED = true,
	ORD_NOTE_OF = true, PLAYED_AXIS = true, PLAYED_DH = true, PLAYED_HM = true, PLAYED_M = true, POLL_TOTAL = true, PRG_COL_TOTAL = true,
	PRG_STANDING_4 = true, PRG_TIP_QTY = true, PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUIZ_RANK = true, QUIZ_WINNER = true,
	RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RECRUIT_COUNT_BYTES = true, RECRUIT_DISCORD = true, REP_COL_BATTLETAG = true,
	REP_COL_DISCORD = true, REP_COL_LIKES = true, REP_LIKE = true, REP_MODE_LIKES = true, REP_MODE_SOCIAL = true,
	RH_PREVIEW_EVENT = true, ROLE_DAMAGER = true, RULES_COST = true, RV_TITLE = true, SEASON_COUNT = true, SEASON_MS1 = true,
	SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true, SEC_DURATION = true, SEC_FACT_HEAD = true, SEC_ROW_MINUTES = true,
	SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true, SET_TOAST_SECONDS_VALUE = true, SET_LOOK_VISION_NORMAL = true, SET_PAGE_GENERAL = true, SHARE_BATTLETAG = true,
	SHARE_BINGO = true, SHARE_DISCORD = true, SHARE_EVENTS_LINE = true, SHARE_LIKES = true, SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true,
	SHOP_PART = true, SHOP_PART_AGE = true, SHOP_TIMES = true, SOC_HOURS = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true,
	SOURCE_FDCP = true, SPEC_ELEMENTAL = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true,
	THEME_ACCORD = true, THEME_AURORA = true, TL_LINE = true, TMR_DAYS = true, TMR_HOURS = true, TMR_MINUTES = true, TRI_NOTE_LINE = true,
	VIEW_BINGO = true, VIEW_BK_BUILDS = true, VIEW_BUILDS = true, VIEW_KUDOS = true, WINDOW_TITLE = true,
},
ptBR = {
	COLL_CHIP = true,   -- #526: "%s (%d)" (a name and a count)
	EVTF_TIME_FORMAT = true,   -- M32.5: the format of a date or a time, as in English
	EVTF_MIN = true, EVTF_H = true, EVTF_HMIN = true,   -- M32.5: the same word or unit in this language
	MYCH_COL_IL = true,   -- #504: "iLvl" in this language too
	STATE_COUNT = true, REV_TITLE = true, REV_FIELD = true, REVF_ITEM = true,   -- the new sync engine (M30.4): "%s: %s" and words that are the same
	SENTENCE_SEP = true, SENTENCE_STOP = true,   -- #485: a space and "%s." in this language too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	BK_WHY_ITEM = true, BK_WHY_TITLE = true,   -- "Build: %s", "Talent: %s", "Item: %s": the same word (#421)
	GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPED_ROLE_DAMAGE = true, GPROF_LANG_FIL = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	RALLY_HOURS = true,   -- "%d h", the rallies' whole hours (issue #384): numbers only
	-- M23.4: names, loanwords (Addon, Online, Item, Elite, Backup), counters and bare placeholders, the same in Portuguese
	ABOUT_LINKS = true, ABOUT_TAB = true, ADDONS_COL_NAME = true, ADDONS_OFFLINE = true, ADDONS_ONLINE = true, ADDON_TITLE = true,
	AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_GOLD = true, AUC_HOURS_HINT = true, AUC_MINUTES_LEFT = true, BANKRANK_REGULAR = true,
	BANKRANK_TITLE = true, BANKREQ_COL_ITEM = true, BANKREQ_ITEM = true, BANK_COL_ITEM = true, BANK_COL_TOTAL = true, BANK_COPPER = true,
	BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true, BINGO_RESULT_MANY = true, BINGO_RESULT_ONE = true,
	BK_CLASS_COUNT = true, BK_GUIDE_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true, BRD_DAYS_LEFT = true,
	BRD_HOURS_LEFT = true, BUILDS_COL_BUILD = true, CARD_ACT_LIKE = true, CARD_ALT = true, CARD_BATTLETAG = true, CARD_DISCORD = true,
	CARD_LIKES = true, COL_ADDON = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true,
	DIARY_ITEM = true, DIARY_TIP_WHEN = true, DIGEST_CHAT_LIKES = true, DIGEST_CHAT_LIKES_ONE = true,
	EVENTS_NAME_ROLE = true, EXPORT_CSV = true, EXPORT_DISCORD = true,
	FDCP_PRESET_PATTO = true, FDCP_STATUS = true, FILTER_ONLINE = true, GATH_AT_MOST = true, GATH_BAND_PART = true, GATH_ENTRY = true,
	GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GEAR_ITEM_LINE = true, GEAR_ITEM_UNKNOWN = true, GOAL_BAR_INFO = true,
	GOAL_PROGRESS = true, GOAL_WHO = true, GOAL_WHO_ONE = true, GOLDT_AXIS = true, GOLDT_DATE = true, GOLDT_TIP_CHANGE = true,
	GOLDT_TIP_LINE = true, GOLDT_TOTAL = true, GPED_COUNT = true, GPROF_ACT_10 = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true,
	GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true,
	GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true, GPROF_PACE_1 = true, GRPC_FLEX = true, GRPF_COUNT = true, GRPF_MEMBER = true,
	GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_AUTO = true, GRP_HOURS = true, GRP_KIND_ELITE = true, GRP_MINUTES = true,
	HANDBOOK_COL_SIZE = true, HANDBOOK_COUNT = true, HANDBOOK_TPL_ALTS = true, HANDBOOK_TPL_CHAT = true, INTEG_ADDON = true,
	INTEG_VERSION_N = true, ISRCH_COL_ITEM = true, ISRCH_COL_TOTAL = true, ISRCH_MORE_SHORT = true, ISRCH_TOTAL = true, ISRCH_WHERE = true,
	KUDOS_LIKE = true, LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true, LVL_ALT = true,
	LVL_CHOICE_OWN = true, LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true,
	LVL_SRC_AT = true, LVL_SRC_DROP = true, MAP_PARTNER = true, MEN_COL_NAME = true, MEN_NEW_LINE = true, MEN_NOTE_COUNT = true,
	MEN_OFFLINE = true, MEN_ONLINE = true, MEN_TOPIC_ADDONS = true, MYCH_BAGS = true, MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true,
	MYCH_REST_PCT = true, NAV_BUILD = true, NEW_MINUTES = true, NOTICE_MODULE_LIKES = true, NOTICE_MODULE_QUIZ = true, ONLINE = true,
	ONT_OTHER = true, OPS_GROUP = true, ORD_CHOICE_ONLINE = true, ORD_COL_ITEM = true, ORD_ITEM = true, ORD_ITEM_OWNED = true,
	ORD_NOTE_OF = true, PLAYED_AXIS = true, PLAYED_DH = true, PLAYED_HM = true, PLAYED_M = true, POLL_ACT_VOTE = true, POLL_TOTAL = true,
	PRG_COL_TOTAL = true, PRG_STATE_ELITE = true, PRG_TIP_QTY = true, PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true,
	QUESTS_HOLDER_OFFLINE = true, QUESTS_HOLDER_ONLINE = true, QUESTS_HOLDER_ONLINE_IN = true, QUESTS_ONLINE = true, QUESTS_TIP_ELITE = true,
	QUIZ_COL_QUIZ = true, QUIZ_RANK = true, QUIZ_WINNER = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RARES_CLASS_ELITE = true,
	RECRUIT_COUNT_BYTES = true, RECRUIT_DISCORD = true, REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, REP_COL_LIKES = true,
	REP_LIKE = true, REP_MODE_LIKES = true, REP_MODE_SOCIAL = true, RH_PREVIEW_EVENT = true, ROLE_DAMAGER = true,
	RULES_COST = true, RV_TITLE = true, SEASON_COUNT = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true,
	SEC_DURATION = true, SEC_FACT_HEAD = true, SEC_ROW_MINUTES = true, SET_BACKUP_TITLE = true, SET_COMMUNITY_QUIZ = true,
	SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true, SET_TOAST_SECONDS_VALUE = true, SET_LOOK_VISION_NORMAL = true, SHARE_BATTLETAG = true, SHARE_BINGO = true,
	SHARE_DISCORD = true, SHARE_EVENTS_LINE = true, SHARE_LIKES = true, SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true,
	SHOP_PART_AGE = true, SHOP_TIMES = true, SHOP_TIP_ALTS = true, SOC_HOURS = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true,
	SOURCE_FDCP = true, SPEC_ELEMENTAL = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true,
	THEME_ACCORD = true, THEME_AURORA = true, TL_LINE = true, TMR_DAYS = true, TMR_HOURS = true, TMR_MINUTES = true, TRI_NOTE_LINE = true,
	VIEW_BINGO = true, VIEW_BK_BUILDS = true, VIEW_BUILDS = true, VIEW_KUDOS = true, VIEW_QUIZ = true, WINDOW_TITLE = true,
},
ruRU = {
	COLL_CHIP = true,   -- #526: "%s (%d)" (a name and a count)
	MYCH_COL_IL = true,   -- #504: "iLvl" in this language too
	STATE_COUNT = true, REV_TITLE = true, REV_FIELD = true,   -- the new sync engine (M30.4): "%s: %s" and words that are the same
	SENTENCE_SEP = true, SENTENCE_STOP = true,   -- #485: a space and "%s." in this language too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	-- names, loanwords, abbreviations (EN, DS, MS1, PvP) and strings made only of placeholders and numbers, the same in Russian
	ADDON_TITLE = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_HOURS_HINT = true, BANKRANK_TITLE = true,
	BANK_TAB_COUNT = true, BINGO_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true,
	BUILDS_CTX_PVP = true, CARD_BATTLETAG = true, CARD_DISCORD = true, CONTACT_BT_SHORT = true,
	CONTACT_DISCORD_SHORT = true, DIARY_TIP_WHEN = true,
	EVENTS_NAME_ROLE = true, EXPORT_CSV = true, EXPORT_DISCORD = true,
	FDCP_PRESET_PATTO = true, FDCP_STATUS = true, GATH_AT_MOST = true, GATH_BAND_PART = true, GATH_ENTRY = true,
	GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GEAR_ITEM_LINE = true, GOAL_BAR_INFO = true,
	GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_DATE = true, GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true,
	GPED_COUNT = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true,
	GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true,
	GPROF_LANG_SHORT_RU = true, GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true,
	GRP_KIND_PVP = true, INTEG_ADDON = true, INTEG_VERSION_N = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true,
	LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true, LVL_ALT = true,
	LVL_CHOICE_OWN = true, LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true,
	LVL_RANGE = true, LVL_SRC_AT = true, MAP_PARTNER = true, MEN_NEW_LINE = true, MEN_TOPIC_PVP = true,
	MYCH_BAGS = true, MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, ONT_OTHER = true,
	OPS_GROUP = true, ORD_ITEM = true, ORD_ITEM_OWNED = true, ORD_NOTE_OF = true, POLL_TOTAL = true, PRG_TIP_QTY = true,
	PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUIZ_RANK = true, QUIZ_WINNER = true, RAID_MS1 = true, RAID_MS2 = true,
	RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true, REP_COL_BATTLETAG = true, REP_COL_DISCORD = true,
	RH_PREVIEW_EVENT = true, RULES_COST = true, RV_TITLE = true, SEASON_COUNT = true,
	SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true, SEC_FACT_HEAD = true,
	SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true, SHARE_BATTLETAG = true, SHARE_DISCORD = true,
	SHARE_EVENTS_LINE = true, SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true, SHOP_PART_AGE = true,
	SHOP_TIMES = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true, SOURCE_FDCP = true, SPEC_SHOCKADIN = true,
	SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true, THEME_AURORA = true,
	THEME_NEBULA = true, TL_LINE = true, TRI_NOTE_LINE = true, WINDOW_TITLE = true,
},
koKR = {
	COLL_CHIP = true,   -- #526: "%s (%d)" (a name and a count)
	EVTF_DAY_FORMAT = true, EVTF_TIME_FORMAT = true,   -- M32.5: the format of a date or a time, as in English
	STATE_COUNT = true, REV_TITLE = true, REV_FIELD = true,   -- the new sync engine (M30.4): "%s: %s" and words that are the same
	SENTENCE_SEP = true, SENTENCE_STOP = true,   -- #485: a space and "%s." in this language too
	DATE_FORMAT = true,   -- #489: year-month-day, the order of the language too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	-- M23.6: names (Accord, the themes, FDCP, Discord, Battle.net, PvP, DKP, CSV), codes (MS1, OS, EN) and strings of
	-- placeholders, numbers and punctuation only, the same in Korean
	ABS_DATE_HINT = true, ADDON_TITLE = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_HOURS_HINT = true,
	BANKRANK_TITLE = true, BANK_TAB_COUNT = true, BINGO_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true,
	BRD_BAR_INFO = true, BUILDS_CTX_PVP = true, CARD_BATTLETAG = true, CARD_DISCORD = true, CONTACT_BT_SHORT = true,
	CONTACT_DISCORD_SHORT = true, DIARY_TIP_WHEN = true,
	EVENTS_NAME_ROLE = true, EVENTS_WHEN_HINT = true, EXPORT_CSV = true,
	EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true, GATH_AT_MOST = true, GATH_BAND_PART = true,
	GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GEAR_ITEM_LINE = true,
	GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_DATE = true, GOLDT_TIP_CHANGE = true,
	GOLDT_TIP_LINE = true, GPED_COUNT = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true,
	GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true,
	GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true, GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true,
	GRP_ACT_CHOICE = true, GRP_KIND_PVP = true, INTEG_ADDON = true, INTEG_VERSION_N = true, ISRCH_MORE_SHORT = true,
	ISRCH_WHERE = true, LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true,
	LVL_ALT = true, LVL_CHOICE_OWN = true, LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true,
	LVL_MENU_LEVEL = true, LVL_RANGE = true, LVL_SRC_AT = true, MAP_PARTNER = true, MEN_NEW_LINE = true,
	MEN_TOPIC_PVP = true, MYCH_BAGS = true, MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true,
	ONT_OTHER = true, OPS_GROUP = true, ORD_BY_HINT = true, ORD_ITEM = true, ORD_ITEM_OWNED = true, ORD_NOTE_OF = true,
	POLL_TOTAL = true, PRG_TIP_QTY = true, PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUIZ_RANK = true,
	QUIZ_WINNER = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true,
	REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, RH_PREVIEW_EVENT = true, RULES_COST = true,
	RV_TITLE = true, SEASON_COUNT = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true,
	SEC_FACT_HEAD = true, SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true, SHARE_BATTLETAG = true,
	SHARE_DISCORD = true, SHARE_EVENTS_LINE = true, SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true,
	SHOP_PART_AGE = true, SHOP_TIMES = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true, SOURCE_FDCP = true,
	SPEC_SHOCKADIN = true, SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true,
	THEME_AURORA = true, THEME_NEBULA = true, TL_LINE = true, TRI_NOTE_LINE = true, WINDOW_TITLE = true,
},
zhCN = {
	COLL_CHIP = true,   -- #526: "%s (%d)" (a name and a count)
	EVTF_DAY_FORMAT = true, EVTF_TIME_FORMAT = true,   -- M32.5: the format of a date or a time, as in English
	DATE_FORMAT = true,   -- #489: year-month-day, the order of the language too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	-- M23.6: names (Accord, the themes, FDCP, Discord, PvP, DKP, CSV), codes (MS1, OS, EN) and strings of placeholders,
	-- numbers and punctuation only, the same in Chinese
	ABS_DATE_HINT = true, ADDON_TITLE = true, AUC_BAR_INFO = true, AUC_HOURS_HINT = true, BANK_TAB_COUNT = true,
	BINGO_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true, BUILDS_CTX_PVP = true,
	CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, EVENTS_WHEN_HINT = true,
	EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true,
	GATH_AT_MOST = true, GATH_BAND_PART = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true,
	GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_DATE = true, GPED_COUNT = true,
	GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FR = true,
	GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true,
	GRPF_COUNT = true, GRPF_SLOT = true, GRP_KIND_PVP = true, INTEG_ADDON = true, ISRCH_MORE_SHORT = true,
	LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true, LVL_ALT = true,
	LVL_CHOICE_OWN = true, LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true,
	LVL_RANGE = true, MEN_TOPIC_PVP = true, MYCH_BAGS = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true,
	ORD_BY_HINT = true, ORD_ITEM = true, POLL_TOTAL = true, QUIZ_RANK = true, RAID_MS1 = true, RAID_MS2 = true,
	RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true, REP_COL_DISCORD = true,
	RV_TITLE = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true, SEC_FACT_HEAD = true,
	SET_LOOK_SCALE_VALUE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true, SHOP_TIMES = true, SOURCE_ACCORD = true,
	SOURCE_FDCP = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, TALENT_RANK_SHORT = true, THEME_ACCORD = true,
	THEME_AURORA = true, THEME_NEBULA = true, TL_LINE = true, WINDOW_TITLE = true,
},
zhTW = {
	COLL_CHIP = true,   -- #526: "%s (%d)" (a name and a count)
	EVTF_DAY_FORMAT = true, EVTF_TIME_FORMAT = true,   -- M32.5: the format of a date or a time, as in English
	DATE_FORMAT = true,   -- #489: year-month-day, the order of the language too
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,   -- the floating icon (#529): "%s · %s" and the name Guild Finder
	GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,   -- #395 #397 #400 #406: language codes, names, PvE/PvP, roles the same as English
	-- M23.6: names (Accord, the themes, FDCP, Discord, PvP, DKP, CSV), codes (MS1, OS, EN) and strings of placeholders,
	-- numbers and punctuation only, the same in Chinese
	ABS_DATE_HINT = true, ADDON_TITLE = true, AUC_BAR_INFO = true, AUC_HOURS_HINT = true, BANK_TAB_COUNT = true,
	BINGO_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true, BUILDS_CTX_PVP = true,
	CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, EVENTS_WHEN_HINT = true,
	EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true,
	GATH_AT_MOST = true, GATH_BAND_PART = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true,
	GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_DATE = true, GPED_COUNT = true,
	GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FR = true,
	GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true,
	GRPF_COUNT = true, GRPF_SLOT = true, GRP_KIND_PVP = true, INTEG_ADDON = true, ISRCH_MORE_SHORT = true,
	LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true, LVL_ALT = true,
	LVL_CHOICE_OWN = true, LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true,
	LVL_RANGE = true, MEN_TOPIC_PVP = true, MYCH_BAGS = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true,
	ORD_BY_HINT = true, ORD_ITEM = true, POLL_TOTAL = true, QUIZ_RANK = true, RAID_MS1 = true, RAID_MS2 = true,
	RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true, REP_COL_DISCORD = true,
	RV_TITLE = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true, SEC_FACT_HEAD = true,
	SET_LOOK_SCALE_VALUE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true, SHOP_TIMES = true, SOURCE_ACCORD = true,
	SOURCE_FDCP = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, TALENT_RANK_SHORT = true, THEME_ACCORD = true,
	THEME_AURORA = true, THEME_NEBULA = true, TL_LINE = true, WINDOW_TITLE = true,
},
ukUA = {
	-- M34.3: names (Accord, the themes, FDCP, Discord, BattleTag, PvP, DKP, CSV, WTB, WTS, Flex), codes (MS1, OS, the language
	-- codes of GPROF_LANG_SHORT_*) and strings of placeholders, numbers and punctuation only, the same as English
	ABS_DATE_HINT = true, ADDON_TITLE = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_HOURS_HINT = true,
	BANKRANK_TITLE = true, BANK_TAB_COUNT = true, BINGO_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true,
	BRD_BAR_INFO = true, BRD_KIND_WTB = true, BRD_KIND_WTS = true, BUILDS_CTX_PVP = true, CARD_BATTLETAG = true,
	CARD_DISCORD = true, COLL_CHIP = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true,
	DIARY_TIP_WHEN = true, EVENTS_NAME_ROLE = true, EVENTS_WHEN_HINT = true, EVTF_DAY_FORMAT = true,
	EVTF_TIME_FORMAT = true, EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true,
	FDCP_STATUS = true, FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true, GATH_AT_MOST = true,
	GATH_BAND_PART = true, GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true,
	GEAR_ITEM_LINE = true, GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_DATE = true,
	GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true, GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true,
	GPED_COUNT = true, GPED_DISCORD_PLACEHOLDER = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true,
	GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EL = true,
	GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FI = true,
	GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_HR = true,
	GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_JA = true,
	GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true,
	GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RO = true,
	GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true,
	GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true,
	GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true, GRPC_FLEX = true, GRPF_COUNT = true,
	GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_KIND_PVP = true, INTEG_ADDON = true,
	INTEG_VERSION_N = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true, LOOT_SYSTEM_DKP = true,
	LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true, LVL_CRAFTS = true, LVL_LEVEL = true,
	LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true, LVL_SRC_AT = true, MAP_PARTNER = true,
	MEN_NEW_LINE = true, MEN_TOPIC_PVP = true, MYCH_BAGS = true, MYCH_RECIPES_SHORT = true,
	MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, ONT_OTHER = true, OPS_GROUP = true, ORD_BY_HINT = true,
	ORD_ITEM = true, ORD_ITEM_OWNED = true, ORD_NOTE_OF = true, POLL_TOTAL = true, PRG_TIP_QTY = true,
	PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUIZ_RANK = true, QUIZ_WINNER = true, RAID_MS1 = true,
	RAID_MS2 = true, RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true, REP_COL_BATTLETAG = true,
	REP_COL_DISCORD = true, REV_FIELD = true, REV_TITLE = true, RH_PREVIEW_EVENT = true, RULES_COST = true,
	RV_TITLE = true, SEASON_COUNT = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true,
	SEASON_PICK = true, SEC_FACT_HEAD = true, SENTENCE_SEP = true, SENTENCE_STOP = true, SET_DATA_PART = true,
	SET_LOOK_SCALE_VALUE = true, SHARE_BATTLETAG = true, SHARE_DISCORD = true, SHARE_EVENTS_LINE = true,
	SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true, SHOP_PART_AGE = true, SHOP_TIMES = true,
	SOC_TOP_LINE = true, SOURCE_ACCORD = true, SOURCE_FDCP = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true,
	STATE_COUNT = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true,
	THEME_AURORA = true, THEME_NEBULA = true, TL_LINE = true, TRI_NOTE_LINE = true, WINDOW_TITLE = true,
},
elGR = {
	-- M34.4: names (Accord, the themes, FDCP, Discord, BattleTag, PvP, DKP, CSV, WTB, WTS, Flex), codes (MS1, OS, the language
	-- codes of GPROF_LANG_SHORT_*), strings of placeholders, numbers and punctuation only, and the gaming loanwords that Greek
	-- players say in Latin letters and the glossary keeps unchanged (Q375: Raid, Loot, Tank, Healer, DPS, Build, Spec, Online,
	-- Offline, Addon, Guild, Likes, Dungeon, Elite, Cooldown, Main, alt, Demo)
	ABS_DATE_HINT = true, ADDONS_COL_NAME = true, ADDONS_OFFLINE = true, ADDONS_ONLINE = true, ADDON_TITLE = true,
	AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_HOURS_HINT = true, AVAIL_MODE_GUILD = true, BANKRANK_TITLE = true,
	BANK_COPPER = true, BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true,
	BK_OV_BUILD = true, BK_OV_MORE = true, BK_WHY_TITLE = true, BRD_BAR_INFO = true, BRD_KIND_WTB = true,
	BRD_KIND_WTS = true, BUILDS_COL_BUILD = true, BUILDS_COL_SPEC = true, BUILDS_CTX_DUNGEON = true,
	BUILDS_CTX_PVP = true, BUILDS_FIELD_SPEC = true, CARD_ALT = true, CARD_BATTLETAG = true, CARD_DISCORD = true,
	CARD_FDCP = true, CARD_FDCP_CREDITS = true, CARD_LIKES = true, CARD_MAIN = true, COLL_CHIP = true, COL_ADDON = true,
	COL_INA_MAIN = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true,
	DIARY_TIP_WHEN = true, EVENTS_NAME_ROLE = true, EVENTS_WHEN_HINT = true, EVTF_DAY_FORMAT = true,
	EVTF_TIME_FORMAT = true, EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true,
	FILTER_ONLINE = true, FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true, GATH_AT_MOST = true,
	GATH_BAND_PART = true, GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true,
	GEAR_ITEM_LINE = true, GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_AXIS = true,
	GOLDT_DATE = true, GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true, GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true,
	GPED_COUNT = true, GPED_DISCORD_PLACEHOLDER = true, GPED_ROLE_HEALER = true, GPED_ROLE_TANK = true,
	GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_DE = true,
	GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FI = true,
	GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true,
	GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true,
	GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RO = true,
	GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true,
	GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,
	GPROF_ROLE_HEALER = true, GPROF_ROLE_TANK = true, GRPC_N_H = true, GRPC_N_T = true, GRPF_COUNT = true,
	GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_KIND_DUNGEON = true, GRP_KIND_ELITE = true,
	GRP_KIND_PVP = true, GRP_KIND_RAID = true, GRP_ROLE_H = true, GRP_ROLE_T = true, INTEG_ADDON = true,
	INTEG_KIND_LOOT = true, INTEG_VERSION_N = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true, LOOT_SYSTEM_DKP = true,
	LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true,
	LVL_MENU_LEVEL = true, LVL_RANGE = true, LVL_SRC_AT = true, MAP_PARTNER = true, MEN_NEW_LINE = true,
	MEN_TOPIC_PVP = true, MTIP_CHAT = true, MTIP_MAIN = true, MYCH_BAGS = true, MYCH_COL_GUILD = true,
	MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, NAV_BUILD = true, NAV_GUILD = true,
	NAV_RAID = true, ONLINE = true, ONT_OTHER = true, OPS_GROUP = true, ORD_BY_HINT = true, ORD_ITEM = true,
	ORD_ITEM_OWNED = true, ORD_NOTE_OF = true, POLL_TOTAL = true, PRG_COL_RAID = true, PRG_TIP_QTY = true,
	PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUESTS_HOLDER_OFFLINE = true, QUESTS_HOLDER_ONLINE = true,
	QUESTS_HOLDER_ONLINE_IN = true, QUESTS_ONLINE = true, QUESTS_TIP_ELITE = true, QUIZ_RANK = true, QUIZ_WINNER = true,
	RAID_LOOT = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true,
	REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, REP_COL_LIKES = true, REP_MODE_LIKES = true, REVF_RAID = true,
	REV_FIELD = true, REV_TITLE = true, RH_PREVIEW_EVENT = true, ROLE_HEALER = true, ROLE_TANK = true, RV_TITLE = true,
	SEASON_COUNT = true, SEASON_FIELD_TANK = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true,
	SEASON_PICK = true, SEASON_ROLE_HEALER = true, SEASON_ROLE_TANK = true, SEC_FACT_HEAD = true, SENTENCE_SEP = true,
	SENTENCE_STOP = true, SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true, SHARE_BATTLETAG = true,
	SHARE_DISCORD = true, SHARE_EVENTS_LINE = true, SHARE_LIKES = true, SHARE_SEASON_LINE = true, SHOP_PART = true,
	SHOP_PART_AGE = true, SHOP_TIMES = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true, SOURCE_FDCP = true,
	SOURCE_LOOT = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, STATE_COUNT = true, TALENT_RANK_SHORT = true,
	TALENT_TREE_HEAD = true, THEME_ACCORD = true, THEME_AURORA = true, THEME_NEBULA = true, TL_LINE = true,
	TMR_KIND_COOLDOWN = true, TRI_NOTE_LINE = true, VIEW_BK_BUILDS = true, VIEW_BUILDS = true, VIEW_RAID = true,
	WINDOW_TITLE = true,
	BUILDS_CTX_RAID = true, GPED_ROLE_DAMAGE = true, GRPC_FLEX = true, LVL_CRAFTS = true, RULES_COST = true, SHOP_GUILD_ITEM = true,
},
viVN = {
	-- M34.5: names (Accord, the themes, FDCP, Discord, BattleTag, PvP, DKP, CSV, WTB, WTS, Flex), codes (MS1, OS, the language
	-- codes of GPROF_LANG_SHORT_*), strings of placeholders, numbers and punctuation only, the names of the specs and of the
	-- item and creature classes that the game gives (Q377: Affliction, Arms, Elite, Rare, Trinket, Tabard, Trainer, Haste), and
	-- the gaming loanwords that Vietnamese-speaking players say in Latin letters and the glossary keeps unchanged (Raid, Loot,
	-- Tank, Healer, DPS, Build, Spec, Online, Offline, Addon, Guild, Dungeon, Quest, Bank, Tab, Main, alt, Officer, Mentor,
	-- Cooldown, Demo, Quiz, Bingo, Preset, Soft reserve, Hardcore, Game, Info)
	ABOUT_LINK_REPO = true, ABOUT_TAB = true, ABS_DATE_HINT = true, ADDONS_COL_NAME = true, ADDONS_OFFLINE = true,
	ADDONS_ONLINE = true, ADDON_TITLE = true, APP_COL_GUILD = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true,
	AUC_GOLD = true, AUC_HOURS_HINT = true, AVAIL_MODE_GUILD = true, BANKLOG_COL_TAB = true, BANKRANK_TITLE = true,
	BANKREQ_COL_GIFT = true, BANK_COPPER = true, BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true,
	BANK_TAB_N = true, BINGO_COUNT = true, BINGO_RESULT_ONE = true, BK_OV_BUILD = true, BK_OV_MORE = true,
	BK_STAT_HASTE = true, BK_WHY_TALENT = true, BK_WHY_TITLE = true, BRD_BAR_INFO = true, BRD_KIND_WTB = true,
	BRD_KIND_WTS = true, BUILDS_COL_BUILD = true, BUILDS_COL_SPEC = true, BUILDS_CTX_DUNGEON = true,
	BUILDS_CTX_PVP = true, BUILDS_CTX_RAID = true, BUILDS_FIELD_SPEC = true, CARD_ALT = true, CARD_BATTLETAG = true,
	CARD_DISCORD = true, CARD_FDCP = true, CARD_MAIN = true, CDSHARE_COOLDOWN = true, COLL_CHIP = true,
	COL_ADDON = true, COL_INA_MAIN = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true,
	DIARY_BOSS_UNKNOWN = true, DIARY_TIP_WHEN = true, DISC_COL_NAME = true, EVENTS_NAME_ROLE = true,
	EVENTS_WHEN_HINT = true, EVI_N_AWAY = true, EVTF_DAY_FORMAT = true, EVTF_TIME_FORMAT = true, EXPORT_CSV = true,
	EXPORT_DISCORD = true, FDCP_CAT_TRINKET = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true, FILTER_ONLINE = true,
	FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true, GATH_AT_MOST = true, GATH_BAND_PART = true,
	GATH_COL_NODE = true, GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true,
	GATH_WINDOW_TRAINER = true, GBL_COL_OFFICER = true, GEAR_ITEM_LINE = true, GEAR_SLOT_19 = true,
	GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_AXIS = true, GOLDT_DATE = true,
	GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true, GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPED_COUNT = true,
	GPED_DISCORD_PLACEHOLDER = true, GPED_ROLE_DAMAGE = true, GPED_ROLE_HEALER = true, GPED_ROLE_TANK = true,
	GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_DE = true,
	GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FI = true,
	GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true,
	GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true,
	GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RO = true,
	GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true,
	GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,
	GPROF_PACE_3 = true, GPROF_ROLE_HEALER = true, GPROF_ROLE_TANK = true, GRPC_FLEX = true, GRPC_N_H = true,
	GRPC_N_T = true, GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_AUTO = true,
	GRP_KIND_DUNGEON = true, GRP_KIND_ELITE = true, GRP_KIND_PVP = true, GRP_KIND_QUEST = true, GRP_KIND_RAID = true,
	GRP_ROLE_H = true, GRP_ROLE_T = true, HANDBOOK_TPL_CHAT = true, HANDBOOK_TPL_FAQ = true,
	HANDBOOK_WRITERS_OFFICER = true, INA_MARK_OFFICER = true, INTEG_ADDON = true, INTEG_KIND_LOOT = true,
	INTEG_VERSION_N = true, ISRCH_COL_ITEM = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true, LOOT_SYSTEM_DKP = true,
	LOOT_SYSTEM_SOFTRES = true, LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true, LVL_CRAFTS = true,
	LVL_FROM_TRAINER = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true,
	LVL_SRC_AT = true, MAP_PARTNER = true, MEN_COL_NAME = true, MEN_MAIN = true, MEN_NEW_LINE = true,
	MEN_NOTE_COUNT = true, MEN_OFFLINE = true, MEN_ONLINE = true, MEN_TOPIC_PVP = true, MTIP_CHAT = true,
	MTIP_MAIN = true, MYCH_BAGS = true, MYCH_COL_GUILD = true, MYCH_COL_IL = true, MYCH_COL_REALM = true,
	MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, NAV_GUILD = true, NAV_RAID = true,
	ONLINE = true, ONT_OTHER = true, OPS_GROUP = true, ORD_BY_HINT = true, ORD_CHOICE_ONLINE = true, ORD_ITEM = true,
	ORD_ITEM_OWNED = true, ORD_NOTE_OF = true, POLL_TOTAL = true, PRG_COL_QUEST = true, PRG_COL_RAID = true,
	PRG_TIP_QTY = true, PRG_TIP_REP_TOP = true, PROV_GAME = true, PTN_GUILD = true, PTN_TIP_CHAR = true,
	QUESTS_HOLDER_OFFLINE = true, QUESTS_HOLDER_ONLINE = true, QUESTS_HOLDER_ONLINE_IN = true, QUESTS_ONLINE = true,
	QUESTS_TIP_ELITE = true, QUIZ_COL_QUIZ = true, QUIZ_RANK = true, QUIZ_WINNER = true, RAID_LOOT = true,
	RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RALLY_KIND_PVP = true, RARES_CLASS_ELITE = true,
	RARES_CLASS_RARE = true, RARES_CLASS_RAREELITE = true, RARES_CLASS_WORLDBOSS = true, RARES_COL_RARE = true,
	RECRUIT_DISCORD = true, RECRUIT_HEALER_ONE = true, RECRUIT_TANK_ONE = true, REP_COL_BATTLETAG = true,
	REP_COL_DISCORD = true, REVF_RAID = true, REV_FIELD = true, REV_TITLE = true, RH_PREVIEW_EVENT = true,
	ROLE_DAMAGER = true, ROLE_HEALER = true, ROLE_TANK = true, RULES_COST = true, RULES_PRESET = true, RV_TITLE = true,
	SEASON_COUNT = true, SEASON_FIELD_TANK = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true,
	SEASON_PICK = true, SEASON_ROLE_HEALER = true, SEASON_ROLE_TANK = true, SEC_DURATION = true, SEC_FACT_HEAD = true,
	SENTENCE_SEP = true, SENTENCE_STOP = true, SET_DATA_PART = true, SET_LANG_NOW = true, SET_LOOK_SCALE_VALUE = true,
	SET_TOAST_SECONDS_VALUE = true, SHARE_BATTLETAG = true, SHARE_BINGO = true, SHARE_DISCORD = true,
	SHARE_EVENTS_LINE = true, SHARE_SEASON_LINE = true, SHOP_BANK_N = true, SHOP_GUILD_ITEM = true, SHOP_PART = true,
	SHOP_PART_AGE = true, SHOP_TIMES = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true, SOURCE_FDCP = true,
	SOURCE_LOOT = true, SPEC_AFFLICTION = true, SPEC_ARCANE = true, SPEC_ARMS = true, SPEC_ASSASSINATION = true,
	SPEC_BALANCE = true, SPEC_BEAST_MASTERY = true, SPEC_COMBAT = true, SPEC_DEMONOLOGY = true, SPEC_DESTRUCTION = true,
	SPEC_DISCIPLINE = true, SPEC_ELEMENTAL = true, SPEC_ENHANCEMENT = true, SPEC_FERAL = true, SPEC_FIRE = true,
	SPEC_FROST = true, SPEC_FURY = true, SPEC_GUARDIAN = true, SPEC_HOLY = true, SPEC_MARKSMANSHIP = true,
	SPEC_PROTECTION = true, SPEC_RESTORATION = true, SPEC_RETRIBUTION = true, SPEC_SHADOW = true, SPEC_SHOCKADIN = true,
	SPEC_SMITER = true, SPEC_SUBTLETY = true, SPEC_SURVIVAL = true, STATE_COUNT = true, TALENT_RANK_SHORT = true,
	TALENT_TREE_HEAD = true, THEME_ACCORD = true, THEME_AURORA = true, THEME_NEBULA = true, TL_LINE = true,
	TMR_KIND_COOLDOWN = true, TRI_NOTE_LINE = true, VIEW_BANK = true, VIEW_BINGO = true, VIEW_RAID = true,
	WINDOW_TITLE = true, WRN_COL_OFFICER = true,
},
idID = {
	-- M34.6: names (Accord, the themes, FDCP, Discord, BattleTag, PvP, DKP, CSV, WTB, WTS, Flex), codes (MS1, OS, the language
	-- codes of GPROF_LANG_SHORT_*), strings of placeholders, numbers and punctuation only, the names of the specs and of the
	-- item and creature classes that the game gives (Q379: Arms, Elite, Rare, Trinket, Tabard, Trainer, Haste), and the gaming
	-- loanwords that Indonesian-speaking players say unchanged and the glossary keeps (Raid, Loot, Tank, Healer, DPS, Build,
	-- Spec, Online, Offline, Addon, Guild, Dungeon, Quest, Bank, Tab, Main, alt, Officer, Mentor, Cooldown, Demo, Bingo,
	-- Preset, Soft reserve, Hardcore, Level, Status, Total, Item, Detail, Info, Font, Log, Gold, Whisper)
	ABOUT_TAB = true, ABS_DATE_HINT = true, ACT_COL_DETAIL = true, ACT_PROVIDER_BANK = true, ACT_PROVIDER_CRAFT = true,
	ADDONS_COL_NAME = true, ADDONS_FOLDER = true, ADDONS_OFFLINE = true, ADDONS_ONLINE = true, ADDONS_WHISPER_BUTTON = true,
	ADDON_TITLE = true, APPDESK_CLASS_LEVEL = true, APPDESK_COL_LEVEL = true, APPDESK_COL_STATUS = true, APPDESK_ILVL = true,
	APPDESK_LEVEL = true, APP_COL_GUILD = true, APP_COL_STATUS = true, APP_FORM_ILVL = true, AUC_AMOUNT = true,
	AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_GOLD = true, AUC_HOURS_HINT = true, AVAIL_MODE_GUILD = true,
	BANKLOG_COL_GOLD = true, BANKLOG_COL_TAB = true, BANKRANK_TITLE = true, BANKREQ_AMOUNT_GOLD = true,
	BANKREQ_COL_GIFT = true, BANKREQ_COL_ITEM = true, BANKREQ_COL_STATUS = true, BANKREQ_GIFT = true, BANKREQ_ITEM = true,
	BANK_COL_ITEM = true, BANK_COL_TOTAL = true, BANK_COPPER = true, BANK_GOLD = true, BANK_MODE_LOG = true,
	BANK_SILVER = true, BANK_TAB_COUNT = true, BANK_TAB_N = true, BINGO_COUNT = true, BINGO_RESULT_ONE = true,
	BK_CTX_QUESTING = true, BK_LEVEL = true, BK_OV_BUILD = true, BK_OV_MORE = true, BK_STAT_AGI = true, BK_STAT_AP = true,
	BK_STAT_ARMOR = true, BK_STAT_BLOCK = true, BK_STAT_BLOCKV = true, BK_STAT_CRIT = true, BK_STAT_DEF = true,
	BK_STAT_DODGE = true, BK_STAT_HASTE = true, BK_STAT_HEAL = true, BK_STAT_HIT = true, BK_STAT_INT = true,
	BK_STAT_PARRY = true, BK_STAT_RAP = true, BK_STAT_SCRIT = true, BK_STAT_SHIT = true, BK_STAT_SP = true,
	BK_STAT_SPI = true, BK_STAT_STA = true, BK_STAT_STR = true, BK_STAT_WSKILL = true, BK_WHY_ITEM = true, BK_WHY_STAT = true,
	BK_WHY_TALENT = true, BK_WHY_TITLE = true, BRD_BAR_INFO = true, BRD_KIND_WTB = true, BRD_KIND_WTS = true,
	BUILDS_COL_BUILD = true, BUILDS_COL_LEVEL = true, BUILDS_COL_SPEC = true, BUILDS_CTX_DUNGEON = true,
	BUILDS_CTX_PVP = true, BUILDS_CTX_RAID = true, BUILDS_FIELD_SPEC = true, CARD_ALT = true, CARD_BATTLETAG = true,
	CARD_DISCORD = true, CARD_FDCP = true, CARD_ITEM_LEVEL = true, CARD_LEVEL = true, CARD_MAIN = true, CAT_LEVEL = true,
	CDSHARE_COOLDOWN = true, COLL_CHIP = true, COL_ADDON = true, COL_INA_MAIN = true, COL_LEVEL = true, COL_OPS_LEVEL = true,
	COL_OPS_STATUS = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true,
	DIARY_BOSS_UNKNOWN = true, DIARY_ITEM = true, DIARY_TIP_WHEN = true, DIGEST_BANK = true, DIGEST_CHAT_BANK = true,
	DISC_COL_NAME = true, DISC_F_ROLE = true, EMB_EMBLEM = true, EVENTS_NAME_ROLE = true, EVENTS_WHEN_HINT = true,
	EVI_N_AWAY = true, EVTF_DAY_FORMAT = true, EVTF_TIME_FORMAT = true, EXPORT_COL_LEVEL = true, EXPORT_CSV = true,
	EXPORT_DISCORD = true, FDCP_CAT_ARMOR = true, FDCP_CAT_OFFHAND = true, FDCP_CAT_TRINKET = true, FDCP_PRESET_PATTO = true,
	FDCP_STATUS = true, FILTER_ONLINE = true, FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true, GATH_AT_MOST = true,
	GATH_BAND_PART = true, GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GATH_SKIN_WHERE = true,
	GATH_SPELL_ID = true, GATH_WINDOW_BANKER = true, GATH_WINDOW_BINDER = true, GATH_WINDOW_TAXINODE = true,
	GATH_WINDOW_TRAINER = true, GBL_COL_OFFICER = true, GEAR_ITEM_LINE = true, GEAR_ITEM_UNKNOWN = true, GEAR_SLOT_13 = true,
	GEAR_SLOT_14 = true, GEAR_SLOT_19 = true, GOAL_BAR_INFO = true, GOAL_KIND_GOLD = true, GOAL_PROGRESS = true,
	GOAL_WHO_ONE = true, GOLDT_AXIS = true, GOLDT_DATE = true, GOLDT_MODE_GOLD = true, GOLDT_TIP_CHANGE = true,
	GOLDT_TIP_LINE = true, GOLDT_TOTAL = true, GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPED_BANNER = true,
	GPED_BANNER_N = true, GPED_COUNT = true, GPED_DISCORD_PLACEHOLDER = true, GPED_EMBLEM = true, GPED_FACTION_HORDE = true,
	GPED_ROLE_DAMAGE = true, GPED_ROLE_HEALER = true, GPED_ROLE_TANK = true, GPROF_ACT_10 = true, GPROF_ACT_13 = true,
	GPROF_ACT_3 = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true,
	GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true,
	GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_HR = true,
	GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true,
	GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true,
	GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true,
	GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true,
	GPROF_LANG_SHORT_VI = true, GPROF_PACE_2 = true, GPROF_PACE_3 = true, GPROF_ROLE_HEALER = true, GPROF_ROLE_TANK = true,
	GRPC_FLEX = true, GRPC_N_H = true, GRPC_N_T = true, GRPC_WHO = true, GRPC_WHO_IL = true, GRPF_COUNT = true,
	GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_COL_LEADER = true, GRP_COL_LEVEL = true,
	GRP_COL_STATE = true, GRP_KIND_DUNGEON = true, GRP_KIND_ELITE = true, GRP_KIND_FARM = true, GRP_KIND_PVP = true,
	GRP_KIND_QUEST = true, GRP_KIND_RAID = true, GRP_ROLE_H = true, GRP_ROLE_T = true, GRP_STATUS_OFFLINE = true,
	HANDBOOK_TPL_CHAT = true, HANDBOOK_TPL_FAQ = true, HANDBOOK_WRITERS_OFFICER = true, INA_MARK_OFFICER = true,
	INTEG_ADDON = true, INTEG_KIND_LOOT = true, INTEG_VERSION_N = true, ISRCH_BANK = true, ISRCH_COL_ITEM = true,
	ISRCH_COL_TOTAL = true, ISRCH_MORE_SHORT = true, ISRCH_TOTAL = true, ISRCH_WHERE = true, KUDOS_LIKE = true,
	LEGACY_T_ACH = true, LEGACY_T_MAX = true, LOOT_SYSTEM_DKP = true, LOOT_SYSTEM_SOFTRES = true, LOOT_URL_HINT = true,
	LVL_ALT = true, LVL_CHAR_LEVEL = true, LVL_CHOICE_OWN = true, LVL_COL_SKILL = true, LVL_CRAFTS = true, LVL_FISHING = true,
	LVL_FROM_TRAINER = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true,
	LVL_RANK_APPRENTICE = true, LVL_RANK_ARTISAN = true, LVL_RANK_EXPERT = true, LVL_RANK_JOURNEYMAN = true,
	LVL_SRC_AT = true, LVL_SRC_DROP = true, LVL_SRC_QUEST = true, LVL_SRC_VENDOR = true, LVL_SRC_WORLD = true,
	MAIN_PROMPT_CHOICE = true, MAP_PARTNER = true, MEN_CARD_WHISPER = true, MEN_COL_NAME = true, MEN_COL_STATUS = true,
	MEN_MAIN = true, MEN_NEW_LINE = true, MEN_OFFLINE = true, MEN_ONLINE = true, MEN_TOPIC_PVP = true, MOTD_COL_STATUS = true,
	MTIP_CHAT = true, MTIP_MAIN = true, MYCH_BAGS = true, MYCH_COL_BANK = true, MYCH_COL_GOLD = true, MYCH_COL_GUILD = true,
	MYCH_COL_IL = true, MYCH_COL_LEVEL = true, MYCH_COL_REALM = true, MYCH_COL_REST = true, MYCH_HORDE = true,
	MYCH_PART_BANK = true, MYCH_PART_IL = true, MYCH_PART_MONEY = true, MYCH_PART_REST = true, MYCH_RECIPES_SHORT = true,
	MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, NAV_GUILD = true, NAV_RAID = true, NOTICE_MODULE_SANTA = true,
	ONLINE = true, ONT_OTHER = true, OPS_GROUP = true, ORD_BY_HINT = true, ORD_CHOICE_ONLINE = true, ORD_COL_CRAFTER = true,
	ORD_COL_ITEM = true, ORD_ITEM = true, ORD_ITEM_OWNED = true, ORD_MATS_CRAFTER = true, ORD_NOTE_OF = true,
	POLL_TOTAL = true, PRG_COL_LEVEL = true, PRG_COL_QUEST = true, PRG_COL_RAID = true, PRG_COL_TOTAL = true,
	PRG_QUEST_ID = true, PRG_STATE_ELITE = true, PRG_TIP_QTY = true, PRG_TIP_REP_TOP = true, PROF_UNKNOWN = true,
	PROV_GAME = true, PTN_GUILD = true, PTN_TIP_CHAR = true, QUESTS_COL_LEVEL = true, QUESTS_COL_QUEST = true,
	QUESTS_HOLDER_OFFLINE = true, QUESTS_HOLDER_ONLINE = true, QUESTS_HOLDER_ONLINE_IN = true, QUESTS_LEVEL = true,
	QUESTS_ONLINE = true, QUESTS_TIP_ELITE = true, QUEST_UNTITLED = true, QUIZ_RANK = true, QUIZ_WINNER = true,
	RAID_COL_STATUS = true, RAID_LOOT = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RALLY_KIND_PVP = true,
	RARES_CLASS_ELITE = true, RARES_CLASS_RARE = true, RARES_CLASS_RAREELITE = true, RARES_CLASS_WORLDBOSS = true,
	RARES_COL_RARE = true, RECRUIT_DISCORD = true, RECRUIT_HEALER_ONE = true, RECRUIT_HORDE = true, RECRUIT_TANK_ONE = true,
	RECRUIT_WHISPER = true, REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, REVF_ITEM = true, REVF_RAID = true,
	REVF_TARGET = true, REV_FIELD = true, REV_TITLE = true, RH_PREVIEW_EVENT = true, ROLE_DAMAGER = true, ROLE_HEALER = true,
	ROLE_TANK = true, RULES_COST = true, RULES_PRESET = true, RV_COL_STATUS = true, RV_TITLE = true, SEASON_COL_TARGET = true,
	SEASON_COUNT = true, SEASON_COUNT_TARGET = true, SEASON_FIELD_TANK = true, SEASON_MS1 = true, SEASON_MS2 = true,
	SEASON_OS = true, SEASON_PICK = true, SEASON_ROLE_HEALER = true, SEASON_ROLE_TANK = true, SEASON_TARGET = true,
	SEC_COL_LABEL = true, SEC_DURATION = true, SEC_FACT_HEAD = true, SEC_FACT_NA = true, SEC_ROW_NA = true,
	SENTENCE_SEP = true, SENTENCE_STOP = true, SET_COMMUNITY_SANTA = true, SET_DATA_PART = true, SET_LANG_NOW = true,
	SET_LOOK_FONT = true, SET_LOOK_SCALE_VALUE = true, SET_LOOK_VISION_NORMAL = true, SET_MAIN_CURRENT = true,
	SHARE_BATTLETAG = true, SHARE_BINGO = true, SHARE_DISCORD = true, SHARE_EVENTS_LINE = true, SHARE_INPUT_PAD = true,
	SHARE_QUESTS = true, SHARE_QUESTS_ID = true, SHARE_QUESTS_ONE = true, SHARE_SANTA = true, SHARE_SEASON_LINE = true,
	SHOP_BANK = true, SHOP_BANK_N = true, SHOP_GUILD_ITEM = true, SHOP_PART = true, SHOP_PART_AGE = true, SHOP_TIMES = true,
	SOC_TOP_LINE = true, SOURCE_ACCORD = true, SOURCE_FDCP = true, SOURCE_LOOT = true, SPEC_AFFLICTION = true,
	SPEC_ARCANE = true, SPEC_ARMS = true, SPEC_ASSASSINATION = true, SPEC_BALANCE = true, SPEC_BEAST_MASTERY = true,
	SPEC_COMBAT = true, SPEC_DEMONOLOGY = true, SPEC_DESTRUCTION = true, SPEC_DISCIPLINE = true, SPEC_ELEMENTAL = true,
	SPEC_ENHANCEMENT = true, SPEC_FERAL = true, SPEC_FIRE = true, SPEC_FROST = true, SPEC_FURY = true, SPEC_GUARDIAN = true,
	SPEC_HOLY = true, SPEC_MARKSMANSHIP = true, SPEC_PROTECTION = true, SPEC_RESTORATION = true, SPEC_RETRIBUTION = true,
	SPEC_SHADOW = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, SPEC_SUBTLETY = true, SPEC_SURVIVAL = true,
	STATE_COUNT = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true, THEME_AURORA = true,
	THEME_NEBULA = true, TLP_KIND_LEVEL = true, TL_LEVEL = true, TL_LINE = true, TMR_COL_DETAIL = true,
	TMR_KIND_COOLDOWN = true, TMR_KIND_LOCKOUT = true, TRI_NOTE_LINE = true, VIEW_BANK = true, VIEW_BINGO = true,
	VIEW_RAID = true, VIEW_SANTA = true, VIEW_TODO = true, WINDOW_TITLE = true, WRN_COL_OFFICER = true,
},
jaJP = {
	-- M34.7: names (Accord, the themes, FDCP, Discord, BattleTag, PvP, PvE, DKP, CSV, FAQ, WTB, WTS, Guild Finder, Patto, the
	-- spec names Smiter and Shockadin), codes and formats (MS1, MS2, OS, iLvl, the language codes of GPROF_LANG_SHORT_*,
	-- YYYY-MM-DD, HH:MM), and strings of placeholders, numbers and punctuation only; the gaming terms are katakana, so none
	-- of them is the same as English
	ABS_DATE_HINT = true, ADDON_TITLE = true, AUC_BAR_INFO = true, AUC_GOLD = true, AUC_HOURS_HINT = true,
	BANK_COPPER = true, BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true,
	BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true, BRD_KIND_WTB = true, BRD_KIND_WTS = true,
	BUILDS_CTX_PVP = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, EVENTS_WHEN_HINT = true,
	EVTF_DAY_FORMAT = true, EVTF_TIME_FORMAT = true, EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true,
	FDCP_STATUS = true, FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true, GATH_AT_MOST = true, GATH_BAND_PART = true,
	GATH_PERCENT = true, GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GPAGE_KIND_PVE = true,
	GPAGE_KIND_PVP = true, GPED_COUNT = true, GPED_DISCORD_PLACEHOLDER = true, GPED_ROLE_DAMAGE = true,
	GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_DE = true,
	GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FI = true,
	GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true,
	GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true,
	GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RO = true,
	GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true,
	GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true,
	GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_KIND_PVP = true,
	HANDBOOK_TPL_FAQ = true, INTEG_ADDON = true, INTEG_VERSION_N = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true,
	LOOT_SYSTEM_DKP = true, LVL_ALT = true, LVL_CHOICE_OWN = true, LVL_CRAFTS = true, LVL_LEVEL = true,
	LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, MEN_TOPIC_PVP = true, MYCH_BAGS = true, MYCH_COL_IL = true,
	MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, OPS_GROUP = true, ORD_BY_HINT = true,
	ORD_ITEM = true, ORD_ITEM_OWNED = true, POLL_TOTAL = true, QUIZ_RANK = true, QUIZ_WINNER = true, RAID_MS1 = true,
	RAID_MS2 = true, RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true, REP_COL_BATTLETAG = true,
	REP_COL_DISCORD = true, RV_TITLE = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true,
	SEC_FACT_HEAD = true, SET_LOOK_SCALE_VALUE = true, SHARE_EVENTS_LINE = true, SHOP_GUILD_ITEM = true,
	SHOP_PART = true, SHOP_TIMES = true, SOURCE_ACCORD = true, SOURCE_FDCP = true, SPEC_SHOCKADIN = true,
	SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true, THEME_AURORA = true,
	THEME_NEBULA = true, TL_LINE = true, WINDOW_TITLE = true,
},
plPL = {
	-- M34.8: names (Accord, the themes, FDCP, Discord, BattleTag, PvP, DKP, CSV, MS1, OS, the language codes of GPROF_LANG_SHORT_*),
	-- strings of placeholders, numbers and punctuation only, the names of the specs and item classes that the game gives, and
	-- the gaming loanwords that Polish-speaking players say unchanged and the glossary keeps (Q383: Raid terms Loot, Tank,
	-- Healer, DPS, Build, Main, alt, Online, Offline, Bank, Status, Cooldown, Level, Demo, Bingo, Quiz, Preset, Item, Boss)
	ABOUT_TAB = true, ACT_PROVIDER_BANK = true, ADDONS_FOLDER = true, ADDONS_OFFLINE = true, ADDONS_ONLINE = true,
	ADDON_TITLE = true, APPDESK_COL_STATUS = true, APP_COL_STATUS = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true,
	AUC_HOURS_HINT = true, AUC_MINUTES_LEFT = true, BACKUP_APPLY = true, BANKRANK_TITLE = true,
	BANKREQ_COL_STATUS = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true, BINGO_RESULT_ONE = true,
	BK_OV_BUILD = true, BK_OV_MORE = true, BK_WHY_TALENT = true, BK_WHY_TITLE = true, BRD_BAR_INFO = true,
	BRD_KIND_WTB = true, BRD_KIND_WTS = true, BUILDS_COL_BUILD = true, BUILDS_CTX_PVP = true, CARD_ALT = true,
	CARD_BATTLETAG = true, CARD_DISCORD = true, CARD_FDCP = true, CARD_MAIN = true, CDSHARE_COOLDOWN = true,
	COLL_CHIP = true, COL_INA_MAIN = true, COL_OPS_STATUS = true, COL_TRI_START = true, CONTACT_BT_SHORT = true,
	CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true, DIARY_BOSS_UNKNOWN = true, DIARY_TIP_WHEN = true,
	DIGEST_BANK = true, DIGEST_CHAT_BANK = true, EMB_RESET = true, EVENTS_NAME_ROLE = true, EVI_N_AWAY = true,
	EVTF_MIN = true, EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true,
	FILTER_ONLINE = true, FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true, GATH_AT_MOST = true,
	GATH_BAND_PART = true, GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true,
	GATH_WINDOW_BANKER = true, GEAR_ITEM_LINE = true, GEAR_SLOT_19 = true, GOAL_BAR_INFO = true, GOAL_PROGRESS = true,
	GOAL_WHO_ONE = true, GOLDT_DATE = true, GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true, GPAGE_KIND_PVE = true,
	GPAGE_KIND_PVP = true, GPED_COUNT = true, GPED_ROLE_DAMAGE = true, GPED_ROLE_HEALER = true, GPED_ROLE_TANK = true,
	GPROF_ACT_10 = true, GPROF_ACT_13 = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true,
	GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_EN = true,
	GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_FR = true,
	GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_JA = true,
	GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_PL = true,
	GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_SK = true,
	GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true,
	GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_VI = true, GPROF_PACE_3 = true, GPROF_ROLE_HEALER = true,
	GPROF_ROLE_TANK = true, GRPC_FLEX = true, GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true,
	GRP_ACT_CHOICE = true, GRP_AUTO = true, GRP_COL_STATE = true, GRP_KIND_PVP = true, GRP_MINUTES = true,
	GRP_ROLE_H = true, GRP_ROLE_T = true, HANDBOOK_TPL_FAQ = true, INTEG_ADDON = true, INTEG_KIND_LOOT = true,
	INTEG_VERSION_N = true, ISRCH_BANK = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true, LOOT_SYSTEM_DKP = true,
	LOOT_SYSTEM_SOFTRES = true, LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true, LVL_CRAFTS = true,
	LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true, LVL_SRC_AT = true,
	LVL_SRC_DROP = true, MAP_PARTNER = true, MEN_COL_NAME = true, MEN_COL_STATUS = true, MEN_MAIN = true,
	MEN_NEW_LINE = true, MEN_OFFLINE = true, MEN_ONLINE = true, MEN_TOPIC_PVP = true, MTIP_CHAT = true,
	MTIP_MAIN = true, MYCH_BAGS = true, MYCH_COL_BANK = true, MYCH_COL_IL = true, MYCH_PART_BANK = true,
	MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, NEW_MINUTES = true, ONLINE = true,
	ONT_OTHER = true, OPS_GROUP = true, ORD_BY_HINT = true, ORD_CHOICE_ONLINE = true, ORD_ITEM = true,
	ORD_ITEM_OWNED = true, ORD_NOTE_OF = true, PLAYED_M = true, POLL_TOTAL = true, PRG_TIP_QTY = true,
	PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUESTS_HOLDER_OFFLINE = true, QUESTS_HOLDER_ONLINE = true,
	QUESTS_HOLDER_ONLINE_IN = true, QUESTS_ONLINE = true, QUIZ_COL_QUIZ = true, QUIZ_RANK = true, QUIZ_WINNER = true,
	RAID_COL_STATUS = true, RAID_LOOT = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RALLY_COL_WHEN = true,
	RALLY_KIND_PVP = true, RECRUIT_DISCORD = true, RECRUIT_HEALER_ONE = true, RECRUIT_TANK_ONE = true,
	REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, REV_FIELD = true, REV_TITLE = true, RH_PREVIEW_EVENT = true,
	ROLE_DAMAGER = true, ROLE_HEALER = true, ROLE_TANK = true, RULES_COST = true, RULES_PRESET = true,
	RV_COL_STATUS = true, RV_TITLE = true, SEASON_COUNT = true, SEASON_FIELD_TANK = true, SEASON_MS1 = true,
	SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true, SEASON_ROLE_HEALER = true, SEASON_ROLE_TANK = true,
	SEC_DURATION = true, SEC_FACT_HEAD = true, SEC_ROW_MINUTES = true, SEC_SIG_PRIME = true, SENTENCE_SEP = true,
	SENTENCE_STOP = true, SET_BACKUP_IMPORT = true, SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true,
	SET_TOAST_SECONDS_VALUE = true, SHARE_BATTLETAG = true, SHARE_BINGO = true, SHARE_DISCORD = true,
	SHARE_EVENTS_LINE = true, SHARE_SEASON_LINE = true, SHOP_BANK = true, SHOP_BANK_N = true, SHOP_GUILD_ITEM = true,
	SHOP_PART = true, SHOP_PART_AGE = true, SHOP_TIMES = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true,
	SOURCE_FDCP = true, SOURCE_LOOT = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, STATE_COUNT = true,
	TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true, THEME_AURORA = true, THEME_NEBULA = true,
	TL_LINE = true, TMR_KIND_COOLDOWN = true, TMR_MINUTES = true, TRI_FROM = true, TRI_NOTE_LINE = true,
	VIEW_BANK = true, VIEW_BINGO = true, VIEW_QUIZ = true, WINDOW_TITLE = true,
},
csCZ = {
	-- M34.9: names (Accord, the themes, FDCP, Discord, BattleTag, PvP, DKP, CSV, MS1, OS, the language codes of GPROF_LANG_SHORT_*),
	-- strings of placeholders, numbers and punctuation only, the names of the specs and item classes that the game gives, and
	-- the gaming loanwords that Czech-speaking players say unchanged and the glossary keeps (Q384: Raid, Loot, Tank, Healer,
	-- DPS, Build, Main, alt, Online, Offline, Status, Cooldown, Demo, Bingo, Quest, Dungeon, Role, Detail, Export, Import)
	ABOUT_TAB = true, ABS_DATE_HINT = true, ACT_COL_DETAIL = true, ADDONS_COL_NAME = true, ADDONS_OFFLINE = true,
	ADDONS_ONLINE = true, ADDON_TITLE = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_GOLD = true, AUC_HOURS_HINT = true,
	AUC_MINUTES_LEFT = true, BANKRANK_TITLE = true, BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true,
	BINGO_RESULT_ONE = true, BK_OV_BUILD = true, BK_OV_MORE = true, BK_WHY_TALENT = true, BK_WHY_TITLE = true, BRD_BAR_INFO = true,
	BRD_DAYS_LEFT = true, BRD_KIND_WTB = true, BRD_KIND_WTS = true, BUILDS_COL_BUILD = true, BUILDS_CTX_DUNGEON = true,
	BUILDS_CTX_PVP = true, BUILDS_CTX_RAID = true, CARD_ALT = true, CARD_BATTLETAG = true, CARD_DISCORD = true, CARD_FDCP = true,
	CARD_MAIN = true, CDSHARE_COOLDOWN = true, COLL_CHIP = true, COL_ADDON = true, COL_INA_MAIN = true, CONTACT_BT_SHORT = true,
	CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true, DIARY_BOSS_UNKNOWN = true, DIARY_TIP_WHEN = true, DISC_F_ROLE = true,
	EVENTS_NAME_ROLE = true, EVENTS_WHEN_HINT = true, EVI_N_AWAY = true, EVTF_MIN = true, EVTF_TIME_FORMAT = true,
	EXPORT_BUTTON = true, EXPORT_CSV = true, EXPORT_DISCORD = true, EXPORT_TITLE = true, FDCP_PRESET_PATTO = true,
	FDCP_STATUS = true, FILTER_ONLINE = true, FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true, GATH_AT_MOST = true,
	GATH_BAND_PART = true, GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GEAR_ITEM_LINE = true,
	GEAR_SLOT_19 = true, GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_AXIS = true,
	GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true, GPAGE_KIND_PVE = true, GPAGE_KIND_PVP = true, GPED_BANNER = true,
	GPED_BANNER_N = true, GPED_COUNT = true, GPED_DISCORD_PLACEHOLDER = true, GPED_ROLE_DAMAGE = true, GPED_ROLE_HEALER = true,
	GPED_ROLE_TANK = true, GPROF_ACT_10 = true, GPROF_LANG_SHORT_BG = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_DA = true,
	GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true,
	GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_HR = true,
	GPROF_LANG_SHORT_ID = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_MS = true,
	GPROF_LANG_SHORT_NL = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true,
	GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_SK = true, GPROF_LANG_SHORT_SL = true,
	GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_SV = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_UK = true,
	GPROF_LANG_SHORT_VI = true, GPROF_PACE_3 = true, GPROF_ROLE_HEALER = true, GPROF_ROLE_TANK = true, GRPC_FLEX = true,
	GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_AUTO = true, GRP_COL_ROLE = true,
	GRP_KIND_DUNGEON = true, GRP_KIND_PVP = true, GRP_KIND_QUEST = true, GRP_KIND_RAID = true, GRP_MINUTES = true,
	GRP_ROLE_H = true, GRP_ROLE_T = true, HANDBOOK_TPL_CHAT = true, HANDBOOK_TPL_FAQ = true, INTEG_ADDON = true,
	INTEG_KIND_LOOT = true, INTEG_VERSION_N = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true, LOOT_SYSTEM_COUNCIL = true,
	LOOT_SYSTEM_DKP = true, LOOT_SYSTEM_SOFTRES = true, LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true,
	LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true, LVL_RANK_EXPERT = true,
	LVL_SRC_AT = true, LVL_SRC_DROP = true, LVL_SRC_QUEST = true, LVL_SRC_WORLD = true, MAP_PARTNER = true, MEN_COL_NAME = true,
	MEN_MAIN = true, MEN_NEW_LINE = true, MEN_OFFLINE = true, MEN_ONLINE = true, MEN_TOPIC_PVP = true, MTIP_CHAT = true,
	MTIP_MAIN = true, MYCH_BAGS = true, MYCH_COL_IL = true, MYCH_COL_REALM = true, MYCH_RECIPES_SHORT = true,
	MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, NAV_RAID = true, NEWS_FIELD_BODY = true, NEW_MINUTES = true, ONLINE = true,
	ONT_OTHER = true, OPS_GROUP = true, ORD_CHOICE_ONLINE = true, ORD_ITEM = true, ORD_ITEM_OWNED = true, ORD_NOTE_OF = true,
	PLAYED_M = true, POLL_TOTAL = true, PRG_COL_QUEST = true, PRG_COL_RAID = true, PRG_QUEST_ID = true, PRG_TIP_MAX = true,
	PRG_TIP_QTY = true, PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUESTS_COL_QUEST = true, QUESTS_HOLDER_OFFLINE = true,
	QUESTS_HOLDER_ONLINE = true, QUESTS_HOLDER_ONLINE_IN = true, QUESTS_ONLINE = true, QUIZ_RANK = true, QUIZ_WINNER = true,
	RAID_LOOT = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true,
	RECRUIT_HEALER_ONE = true, RECRUIT_TANK_ONE = true, REP_COL_BATTLETAG = true, REP_COL_DISCORD = true, REVF_RAID = true,
	REV_FIELD = true, REV_TITLE = true, RH_PREVIEW_EVENT = true, ROLE_DAMAGER = true, ROLE_HEALER = true, ROLE_TANK = true,
	RULES_COST = true, RV_TITLE = true, SEASON_COL_ROLE = true, SEASON_COUNT = true, SEASON_FIELD_TANK = true, SEASON_MS1 = true,
	SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true, SEASON_ROLE_HEALER = true, SEASON_ROLE_TANK = true,
	SEC_DURATION = true, SEC_FACT_HEAD = true, SEC_FACT_NA = true, SEC_ROW_MINUTES = true, SEC_ROW_NA = true, SENTENCE_SEP = true,
	SENTENCE_STOP = true, SET_BACKUP_EXPORT = true, SET_BACKUP_IMPORT = true, SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true,
	SET_TOAST_SECONDS_VALUE = true, SHARE_BATTLETAG = true, SHARE_BINGO = true, SHARE_DISCORD = true, SHARE_EVENTS_LINE = true,
	SHARE_QUESTS_ID = true, SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true, SHOP_PART_AGE = true,
	SHOP_TIMES = true, SOC_COL_INDEX = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true, SOURCE_FDCP = true, SOURCE_LOOT = true,
	SPEC_SHOCKADIN = true, SPEC_SMITER = true, STATE_COUNT = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true,
	THEME_ACCORD = true, THEME_AURORA = true, THEME_NEBULA = true, TL_LINE = true, TMR_COL_DETAIL = true, TMR_KIND_COOLDOWN = true,
	TMR_MINUTES = true, TRI_NOTE_LINE = true, VIEW_BINGO = true, VIEW_RAID = true, WINDOW_TITLE = true,
},
roRO = {
	-- M34.10: names (Accord, the themes, FDCP, Discord, BattleTag, PvP, DKP, CSV, MS1, OS, the language codes of GPROF_LANG_SHORT_*),
	-- strings of placeholders, numbers and punctuation only, the names of the specs that the game gives, the words that are the
	-- same in Romanian (Total, General, Social, Normal, Contact, Cost, Expert, Personal, Text, Start, Context) and the gaming
	-- loanwords that Romanian-speaking players say unchanged and the glossary keeps (Q386: Raid, Loot, Tank, Healer, DPS, Build,
	-- Main, alt, Online, Offline, Cooldown, Demo, Bingo, Quest, Dungeon, Quiz, Kudos, Questing, Levelling, Softcore, Hardcore)
	ADDON_TITLE = true, NAV_RAID = true, SET_PAGE_GENERAL = true, WINDOW_TITLE = true, COL_ADDON = true, ONLINE = true,
	FILTER_ONLINE = true, CARD_MAIN = true, CARD_ALT = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true,
	CARD_BATTLETAG = true, CARD_DISCORD = true, THEME_NEBULA = true, THEME_AURORA = true, THEME_ACCORD = true,
	SET_LOOK_VISION_NORMAL = true, ABOUT_TAB = true, ABOUT_LINK_REPO = true, SET_LOOK_SCALE_VALUE = true,
	SET_LOOK_FONT = true, SET_DATA_PART = true, RV_TITLE = true, REP_COL_BATTLETAG = true, REP_COL_DISCORD = true,
	REP_MODE_SOCIAL = true, SOC_HOURS = true, SOC_TOP_LINE = true, MAP_PARTNER = true, NEW_MINUTES = true,
	BANK_COL_TOTAL = true, BANK_GOLD = true, BANK_SILVER = true, BANK_COPPER = true, BANK_TAB_COUNT = true,
	BANKRANK_TITLE = true, BANK_MODE_INBOX = true, VIEW_RAID = true, SOURCE_LOOT = true, SOURCE_ACCORD = true,
	SOURCE_FDCP = true, FDCP_STATUS = true, RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, ROLE_TANK = true,
	ROLE_HEALER = true, RAID_LOOT = true, RULES_COST = true, FDCP_PRESET_PATTO = true, FDCP_CAT_COSMETIC = true,
	CARD_FDCP = true, INTEG_ADDON = true, INTEG_KIND_LOOT = true, INTEG_VERSION_N = true, DEMO_STATUS = true,
	SHARE_BATTLETAG = true, SHARE_DISCORD = true, SHARE_INPUT_PAD = true, TL_LINE = true, OPS_GROUP = true,
	COL_INA_MAIN = true, ABS_DATE_HINT = true, ONT_OTHER = true, EXPORT_TITLE = true, EXPORT_CSV = true,
	EXPORT_DISCORD = true, SET_TOAST_SECONDS_VALUE = true, GRP_KIND_DUNGEON = true, GRP_KIND_RAID = true,
	GRP_KIND_QUEST = true, GRP_KIND_PVP = true, GRP_ROLE_T = true, GRP_ROLE_H = true, GRP_ACT_CHOICE = true,
	GRP_MINUTES = true, GRP_HOURS = true, GRP_AUTO = true, GRPF_COUNT = true, GRPF_SLOT = true, GRPF_MEMBER = true,
	GRPC_FLEX = true, GRPC_N_T = true, GRPC_N_H = true, QUEST_UNTITLED = true, SHARE_QUESTS_ID = true,
	QUESTS_COL_QUEST = true, QUESTS_ONLINE = true, QUESTS_HOLDER_OFFLINE = true, QUESTS_HOLDER_ONLINE = true,
	QUESTS_HOLDER_ONLINE_IN = true, ADDONS_COL_NAME = true, ADDONS_FOLDER = true, ADDONS_ONLINE = true,
	ADDONS_OFFLINE = true, SEASON_ROLE_TANK = true, SEASON_ROLE_HEALER = true, SEASON_PICK = true, SEASON_MS1 = true,
	SEASON_MS2 = true, SEASON_OS = true, SEASON_FIELD_TANK = true, SEASON_FIELD_MELEE = true,
	SEASON_FIELD_RANGED = true, SEASON_COUNT = true, SHARE_SEASON_LINE = true, SPEC_ARMS = true, SPEC_FURY = true,
	SPEC_PROTECTION = true, SPEC_HOLY = true, SPEC_RETRIBUTION = true, SPEC_BEAST_MASTERY = true,
	SPEC_MARKSMANSHIP = true, SPEC_SURVIVAL = true, SPEC_ASSASSINATION = true, SPEC_COMBAT = true, SPEC_SUBTLETY = true,
	SPEC_DISCIPLINE = true, SPEC_SHADOW = true, SPEC_ELEMENTAL = true, SPEC_ENHANCEMENT = true, SPEC_RESTORATION = true,
	SPEC_ARCANE = true, SPEC_FIRE = true, SPEC_FROST = true, SPEC_AFFLICTION = true, SPEC_DEMONOLOGY = true,
	SPEC_DESTRUCTION = true, SPEC_BALANCE = true, SPEC_FERAL = true, SPEC_GUARDIAN = true, SPEC_SMITER = true,
	SPEC_SHOCKADIN = true, EVENTS_NAME_ROLE = true, EVENTS_WHEN_HINT = true, SHARE_EVENTS_LINE = true,
	RH_PREVIEW_EVENT = true, RALLY_KIND_PVP = true, RALLY_COL_WHEN = true, RALLY_HOURS = true, HANDBOOK_TPL_FAQ = true,
	HANDBOOK_TPL_GENERAL = true, HANDBOOK_TPL_CHAT = true, LOOT_SYSTEM_SOFTRES = true, LOOT_SYSTEM_DKP = true,
	LOOT_URL_HINT = true, RECRUIT_DISCORD = true, RECRUIT_CONTACT = true, RECRUIT_TANK_ONE = true,
	RECRUIT_HEALER_ONE = true, RECRUIT_MELEE_ONE = true, RECRUIT_MELEE_MANY = true, RECRUIT_RANGED_ONE = true,
	RECRUIT_RANGED_MANY = true, COL_TRI_START = true, TRI_NOTE_LINE = true, MEN_TOPIC_PVP = true, MEN_MAIN = true,
	MEN_ONLINE = true, MEN_OFFLINE = true, MEN_COL_NAME = true, MEN_NEW_LINE = true, ORD_ITEM = true,
	ORD_NOTE_OF = true, ORD_CHOICE_ONLINE = true, SHOP_TIMES = true, SHOP_PART = true, SHOP_PART_AGE = true,
	SHOP_GUILD_ITEM = true, ORD_ITEM_OWNED = true, LVL_MENU_LEVEL = true, LVL_CHOICE_OWN = true, LVL_RANK_EXPERT = true,
	LVL_LEVEL = true, LVL_ALT = true, LVL_COL_COST = true, LVL_RANGE = true, LVL_CRAFTS = true, LVL_SRC_DROP = true,
	LVL_SRC_QUEST = true, LVL_LEVEL_PLAIN = true, LVL_SRC_AT = true, GATH_AT_MOST = true, GATH_PERCENT = true,
	GATH_MORE = true, GATH_ENTRY = true, GATH_BAND_PART = true, GATH_RISE = true, BRD_KIND_WTS = true,
	BRD_KIND_WTB = true, BRD_HOURS_LEFT = true, BRD_BAR_INFO = true, AUC_GOLD = true, AUC_MINUTES_LEFT = true,
	AUC_BAR_INFO = true, AUC_BAG_LINE = true, AUC_HOURS_HINT = true, GOAL_PROGRESS = true, GOAL_WHO = true,
	GOAL_WHO_ONE = true, GOAL_BAR_INFO = true, NEWS_FIELD_BODY = true, POLL_TOTAL = true, POLL_RESULTS_LIVE = true,
	VIEW_KUDOS = true, VIEW_BINGO = true, BINGO_COUNT = true, BINGO_RESULT_ONE = true, SHARE_BINGO = true,
	VIEW_QUIZ = true, QUIZ_COL_QUIZ = true, QUIZ_WINNER = true, QUIZ_RANK = true, TALENT_RANK_SHORT = true,
	TALENT_TREE_HEAD = true, BUILDS_CTX_RAID = true, BUILDS_CTX_DUNGEON = true, BUILDS_CTX_LEVEL = true,
	BUILDS_CTX_PVP = true, BUILDS_COL_BUILD = true, BUILDS_COL_SPEC = true, BUILDS_FIELD_SPEC = true,
	BUILDS_FIELD_CONTEXT = true, BK_CTX_QUESTING = true, BK_STAT_SPI = true, BK_OV_BUILD = true, BK_OV_MORE = true,
	NAV_PERSONAL = true, MYCH_COL_IL = true, MYCH_BAGS = true, MYCH_RECIPES_SHORT = true, MYCH_REST_PCT = true,
	MYCH_REST_ABOUT = true, ISRCH_COL_TOTAL = true, ISRCH_WHERE = true, ISRCH_TOTAL = true, ISRCH_MORE_SHORT = true,
	TMR_KIND_COOLDOWN = true, TMR_HOURS = true, TMR_MINUTES = true, CDSHARE_COOLDOWN = true,
	NOTICE_MODULE_PERSONAL = true, PRG_COL_TOTAL = true, PRG_COL_QUEST = true, PRG_COL_RAID = true,
	PRG_TIP_REP_TOP = true, PRG_TIP_QTY = true, PRG_TIP_MAX = true, PRG_QUEST_ID = true, PLAYED_AXIS = true,
	PLAYED_HM = true, PLAYED_M = true, DIARY_BOSS_UNKNOWN = true, DIARY_TIP_WHEN = true, GOLDT_TOTAL = true,
	GOLDT_AXIS = true, GOLDT_DATE = true, GOLDT_TIP_LINE = true, GOLDT_TIP_CHANGE = true, PTN_TIP_CHAR = true,
	GEAR_ITEM_LINE = true, GEAR_SLOT_19 = true, GPROF_PART_CONTACT = true, GPROF_LANG_SHORT_EN = true,
	GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_IT = true,
	GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_SV = true,
	GPROF_LANG_SHORT_DA = true, GPROF_LANG_SHORT_NO = true, GPROF_LANG_SHORT_FI = true, GPROF_LANG_SHORT_NL = true,
	GPROF_LANG_SHORT_UK = true, GPROF_LANG_SHORT_TR = true, GPROF_LANG_SHORT_CS = true, GPROF_LANG_SHORT_SK = true,
	GPROF_LANG_SHORT_RO = true, GPROF_LANG_SHORT_EL = true, GPROF_LANG_SHORT_FIL = true, GPROF_LANG_SHORT_BG = true,
	GPROF_LANG_SHORT_SR = true, GPROF_LANG_SHORT_HR = true, GPROF_LANG_SHORT_MS = true, GPROF_LANG_SHORT_ID = true,
	GPROF_LANG_SHORT_JA = true, GPROF_LANG_SHORT_SL = true, GPROF_LANG_SHORT_VI = true, GPROF_ACT_3 = true,
	GPROF_ACT_10 = true, GPROF_PACE_2 = true, GPROF_PACE_3 = true, GPROF_ROLE_TANK = true, GPROF_ROLE_HEALER = true,
	GPED_STEP_CONTACT = true, GPED_COUNT = true, GPED_BANNER = true, GPED_BANNER_N = true, SEC_FACT_HEAD = true,
	SEC_DURATION = true, SEC_ROW_MINUTES = true, SEC_FACT_NA = true, SEC_ROW_NA = true, BK_WHY_TALENT = true,
	BK_WHY_TITLE = true, GPED_ROLE_TANK = true, GPED_ROLE_HEALER = true, GPED_ROLE_DAMAGE = true, GPAGE_KIND_PVE = true,
	GPAGE_KIND_PVP = true, GPAGE_KIND_SOCIAL = true, FLOAT_LINE = true, FLOAT_TIP_TITLE_GUILDLESS = true,
	SENTENCE_SEP = true, SENTENCE_STOP = true, STATE_COUNT = true, REV_TITLE = true, REV_FIELD = true, REVF_RAID = true,
	MTIP_MAIN = true, MTIP_CHAT = true, EVTF_MIN = true, EVTF_H = true, EVTF_HMIN = true, EVTF_DAY_FORMAT = true,
	EVTF_TIME_FORMAT = true, EVI_N_AWAY = true, COLL_CHIP = true,
},
}

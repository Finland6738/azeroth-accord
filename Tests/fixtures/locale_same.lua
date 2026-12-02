-- Strings that are the same as English on purpose, one list per language (SPEC-27 LANG-91): names, loanwords and bare
-- numbers. Tests/test_locales.lua fails on any other string identical to English; tools/locale_status.py counts them as
-- unchanged. One block per table, KEY = true, in the order of SPEC-27 §2.
return {
itIT = {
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
	RV_TITLE = true, REP_LIKE = true, CARD_ACT_LIKE = true, SET_LOOK_SCALE_VALUE = true, GRP_KIND_RAID = true, SEASON_FIELD_HEALER = true, SET_PAGE_COMMUNITY = true, SOC_HOURS = true, SOC_TOP_LINE = true, NEW_MINUTES = true, BANK_TAB_COUNT = true,
	THEME_NEBULA = true, THEME_AURORA = true, THEME_ACCORD = true,
	ABOUT_TAB = true, ABOUT_LINK_REPO = true, DEMO_STATUS = true, SET_BACKUP_TITLE = true,
	COL_OPS_ACCOUNT = true, OPS_GROUP = true,
	GRP_ROLE_T = true, GRP_ROLE_H = true, GRP_FIELD_TANKS = true, GRP_FIELD_HEALERS = true,
	GRP_KIND_PVP = true, GRP_KIND_FARM = true, GRP_ACT_CHOICE = true, GRP_MINUTES = true, GRP_HOURS = true, GRP_AUTO = true,
	EVENTS_CHOSEN = true, EVENTS_EVENT = true, EVENTS_NAME_ROLE = true, SHARE_EVENTS_LINE = true,   -- M10.5
	RH_PREVIEW_EVENT = true, RH_LIST_LINKED = true, EXPORT_COL_DISCORD = true,   -- M10.6
	LINEUP_CHOICE = true, LINEUP_PLACE_RAID = true, LINEUP_MARK_MS2 = true,   -- M10.7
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
	BANKRANK_TITLE = true, BANKRANK_GREEDER = true,   -- a name and a rank; the owner's word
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
},
deDE = {
},
esES = {
	ONLINE = true,   -- the filter pill is narrow: "Online", as in many Spanish clients
	-- M23.4: names, loanwords (Addon, Discord, Social, Normal, Flex), counters and bare placeholders, the same in Spanish
	ABOUT_TAB = true, ADDONS_COL_NAME = true, ADDON_TITLE = true, APPDESK_COL_ROLES = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true,
	AUC_GOLD = true, AUC_HOURS_HINT = true, AUC_MINUTES_LEFT = true, BANKRANK_TITLE = true, BANK_COL_TOTAL = true, BANK_COPPER = true,
	BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true, BINGO_RESULT_MANY = true, BINGO_RESULT_ONE = true,
	BK_CLASS_COUNT = true, BK_GUIDE_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true, BRD_DAYS_LEFT = true,
	BRD_HOURS_LEFT = true, BUILDS_COL_BUILD = true, CARD_ACT_LIKE = true, CARD_BATTLETAG = true, CARD_DISCORD = true, CARD_LIKES = true,
	COL_ADDON = true, COL_SOCIAL = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true, DIARY_TIP_WHEN = true,
	DIGEST_CHAT_LIKES = true, DIGEST_CHAT_LIKES_ONE = true, EVENTS_CHOSEN = true, EVENTS_EVENT = true, EVENTS_NAME_ROLE = true,
	EXPORT_COL_DISCORD = true, EXPORT_CSV = true, EXPORT_DISCORD = true, FDCP_PRESET_PATTO = true, FDCP_STATUS = true, GATH_AT_MOST = true,
	GATH_BAND_PART = true, GATH_ENTRY = true, GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GEAR_ITEM_LINE = true,
	GOAL_BAR_INFO = true, GOAL_PROGRESS = true, GOAL_WHO = true, GOAL_WHO_ONE = true, GOLDT_AXIS = true, GOLDT_DATE = true,
	GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true, GOLDT_TOTAL = true, GPED_COUNT = true, GPROF_LANG_SHORT_DE = true,
	GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true,
	GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true, GPROF_PACE_1 = true, GRPC_FLEX = true,
	GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_AUTO = true, GRP_HOURS = true, GRP_MINUTES = true,
	HANDBOOK_COL_SIZE = true, HANDBOOK_COUNT = true, HANDBOOK_TPL_CHAT = true, HANDBOOK_TPL_GENERAL = true, INTEG_ADDON = true,
	INTEG_VERSION_N = true, ISRCH_COL_TOTAL = true, ISRCH_MORE_SHORT = true, ISRCH_TOTAL = true, ISRCH_WHERE = true, KUDOS_LIKE = true,
	LINEUP_CHOICE = true, LINEUP_MARK_MS2 = true, LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true, LVL_ALT = true, LVL_CHOICE_OWN = true,
	LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true, LVL_RANGE = true, LVL_SRC_AT = true,
	MAP_PARTNER = true, MEN_COL_NAME = true, MEN_NEW_LINE = true, MEN_NOTE_COUNT = true, MEN_TOPIC_ADDONS = true, MYCH_BAGS = true,
	MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, NAV_BUILD = true, NAV_PERSONAL = true, NEW_MINUTES = true,
	NOTICE_MODULE_LIKES = true, NOTICE_MODULE_PERSONAL = true, ONT_OTHER = true, OPS_GROUP = true, ORD_ITEM = true, ORD_ITEM_OWNED = true,
	ORD_NOTE_OF = true, PLAYED_AXIS = true, PLAYED_DH = true, PLAYED_HM = true, PLAYED_M = true, POLL_TOTAL = true, PRG_COL_TOTAL = true,
	PRG_STANDING_4 = true, PRG_TIP_QTY = true, PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUIZ_RANK = true, QUIZ_WINNER = true,
	RAID_MS1 = true, RAID_MS2 = true, RAID_OS = true, RECRUIT_COUNT_BYTES = true, RECRUIT_DISCORD = true, REP_COL_BATTLETAG = true,
	REP_COL_DISCORD = true, REP_COL_LIKES = true, REP_LIKE = true, REP_MODE_LIKES = true, REP_MODE_SOCIAL = true, RH_LIST_LINKED = true,
	RH_PREVIEW_EVENT = true, ROLE_DAMAGER = true, RULES_COST = true, RV_TITLE = true, SEASON_COUNT = true, SEASON_MS1 = true,
	SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true, SEC_DURATION = true, SEC_FACT_HEAD = true, SEC_ROW_MINUTES = true,
	SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true, SET_LOOK_VISION_NORMAL = true, SET_PAGE_GENERAL = true, SHARE_BATTLETAG = true,
	SHARE_BINGO = true, SHARE_DISCORD = true, SHARE_EVENTS_LINE = true, SHARE_LIKES = true, SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true,
	SHOP_PART = true, SHOP_PART_AGE = true, SHOP_TIMES = true, SOC_HOURS = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true,
	SOURCE_FDCP = true, SPEC_ELEMENTAL = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true,
	THEME_ACCORD = true, THEME_AURORA = true, TL_LINE = true, TMR_DAYS = true, TMR_HOURS = true, TMR_MINUTES = true, TRI_NOTE_LINE = true,
	VIEW_BINGO = true, VIEW_BK_BUILDS = true, VIEW_BUILDS = true, VIEW_KUDOS = true, WINDOW_TITLE = true,
},
ptBR = {
	-- M23.4: names, loanwords (Addon, Online, Item, Elite, Backup), counters and bare placeholders, the same in Portuguese
	ABOUT_LINKS = true, ABOUT_TAB = true, ADDONS_COL_NAME = true, ADDONS_OFFLINE = true, ADDONS_ONLINE = true, ADDON_TITLE = true,
	AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_GOLD = true, AUC_HOURS_HINT = true, AUC_MINUTES_LEFT = true, BANKRANK_REGULAR = true,
	BANKRANK_TITLE = true, BANKREQ_COL_ITEM = true, BANKREQ_ITEM = true, BANK_COL_ITEM = true, BANK_COL_TOTAL = true, BANK_COPPER = true,
	BANK_GOLD = true, BANK_SILVER = true, BANK_TAB_COUNT = true, BINGO_COUNT = true, BINGO_RESULT_MANY = true, BINGO_RESULT_ONE = true,
	BK_CLASS_COUNT = true, BK_GUIDE_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true, BRD_DAYS_LEFT = true,
	BRD_HOURS_LEFT = true, BUILDS_COL_BUILD = true, CARD_ACT_LIKE = true, CARD_ALT = true, CARD_BATTLETAG = true, CARD_DISCORD = true,
	CARD_LIKES = true, COL_ADDON = true, COL_SOCIAL = true, CONTACT_BT_SHORT = true, CONTACT_DISCORD_SHORT = true, DEMO_STATUS = true,
	DIARY_ITEM = true, DIARY_TIP_WHEN = true, DIGEST_CHAT_LIKES = true, DIGEST_CHAT_LIKES_ONE = true, EVENTS_CHOSEN = true,
	EVENTS_EVENT = true, EVENTS_NAME_ROLE = true, EXPORT_COL_DISCORD = true, EXPORT_CSV = true, EXPORT_DISCORD = true,
	FDCP_PRESET_PATTO = true, FDCP_STATUS = true, FILTER_ONLINE = true, GATH_AT_MOST = true, GATH_BAND_PART = true, GATH_ENTRY = true,
	GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GEAR_ITEM_LINE = true, GEAR_ITEM_UNKNOWN = true, GOAL_BAR_INFO = true,
	GOAL_PROGRESS = true, GOAL_WHO = true, GOAL_WHO_ONE = true, GOLDT_AXIS = true, GOLDT_DATE = true, GOLDT_TIP_CHANGE = true,
	GOLDT_TIP_LINE = true, GOLDT_TOTAL = true, GPED_COUNT = true, GPROF_ACT_10 = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true,
	GPROF_LANG_SHORT_ES = true, GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true,
	GPROF_LANG_SHORT_PT = true, GPROF_LANG_SHORT_RU = true, GPROF_PACE_1 = true, GRPC_FLEX = true, GRPF_COUNT = true, GRPF_MEMBER = true,
	GRPF_SLOT = true, GRP_ACT_CHOICE = true, GRP_AUTO = true, GRP_HOURS = true, GRP_KIND_ELITE = true, GRP_MINUTES = true,
	HANDBOOK_COL_SIZE = true, HANDBOOK_COUNT = true, HANDBOOK_TPL_ALTS = true, HANDBOOK_TPL_CHAT = true, INTEG_ADDON = true,
	INTEG_VERSION_N = true, ISRCH_COL_ITEM = true, ISRCH_COL_TOTAL = true, ISRCH_MORE_SHORT = true, ISRCH_TOTAL = true, ISRCH_WHERE = true,
	KUDOS_LIKE = true, LINEUP_CHOICE = true, LINEUP_MARK_MS2 = true, LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true, LVL_ALT = true,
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
	REP_LIKE = true, REP_MODE_LIKES = true, REP_MODE_SOCIAL = true, RH_LIST_LINKED = true, RH_PREVIEW_EVENT = true, ROLE_DAMAGER = true,
	RULES_COST = true, RV_TITLE = true, SEASON_COUNT = true, SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true,
	SEC_DURATION = true, SEC_FACT_HEAD = true, SEC_ROW_MINUTES = true, SET_BACKUP_TITLE = true, SET_COMMUNITY_QUIZ = true,
	SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true, SET_LOOK_VISION_NORMAL = true, SHARE_BATTLETAG = true, SHARE_BINGO = true,
	SHARE_DISCORD = true, SHARE_EVENTS_LINE = true, SHARE_LIKES = true, SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true,
	SHOP_PART_AGE = true, SHOP_TIMES = true, SHOP_TIP_ALTS = true, SOC_HOURS = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true,
	SOURCE_FDCP = true, SPEC_ELEMENTAL = true, SPEC_SHOCKADIN = true, SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true,
	THEME_ACCORD = true, THEME_AURORA = true, TL_LINE = true, TMR_DAYS = true, TMR_HOURS = true, TMR_MINUTES = true, TRI_NOTE_LINE = true,
	VIEW_BINGO = true, VIEW_BK_BUILDS = true, VIEW_BUILDS = true, VIEW_KUDOS = true, VIEW_QUIZ = true, WINDOW_TITLE = true,
},
ruRU = {
	-- names, loanwords, abbreviations (EN, DS, MS1, PvP) and strings made only of placeholders and numbers, the same in Russian
	ADDON_TITLE = true, AUC_BAG_LINE = true, AUC_BAR_INFO = true, AUC_HOURS_HINT = true, BANKRANK_TITLE = true,
	BANK_TAB_COUNT = true, BINGO_COUNT = true, BK_OV_BUILD = true, BK_OV_MORE = true, BRD_BAR_INFO = true,
	BUILDS_CTX_PVP = true, CARD_BATTLETAG = true, CARD_DISCORD = true, CONTACT_BT_SHORT = true,
	CONTACT_DISCORD_SHORT = true, DIARY_TIP_WHEN = true, EVENTS_CHOSEN = true, EVENTS_EVENT = true,
	EVENTS_NAME_ROLE = true, EXPORT_COL_DISCORD = true, EXPORT_CSV = true, EXPORT_DISCORD = true,
	FDCP_PRESET_PATTO = true, FDCP_STATUS = true, GATH_AT_MOST = true, GATH_BAND_PART = true, GATH_ENTRY = true,
	GATH_MORE = true, GATH_PERCENT = true, GATH_RISE = true, GEAR_ITEM_LINE = true, GOAL_BAR_INFO = true,
	GOAL_PROGRESS = true, GOAL_WHO_ONE = true, GOLDT_DATE = true, GOLDT_TIP_CHANGE = true, GOLDT_TIP_LINE = true,
	GPED_COUNT = true, GPROF_LANG_SHORT_DE = true, GPROF_LANG_SHORT_EN = true, GPROF_LANG_SHORT_ES = true,
	GPROF_LANG_SHORT_FR = true, GPROF_LANG_SHORT_IT = true, GPROF_LANG_SHORT_PL = true, GPROF_LANG_SHORT_PT = true,
	GPROF_LANG_SHORT_RU = true, GRPF_COUNT = true, GRPF_MEMBER = true, GRPF_SLOT = true, GRP_ACT_CHOICE = true,
	GRP_KIND_PVP = true, INTEG_ADDON = true, INTEG_VERSION_N = true, ISRCH_MORE_SHORT = true, ISRCH_WHERE = true,
	LINEUP_CHOICE = true, LINEUP_MARK_MS2 = true, LOOT_SYSTEM_DKP = true, LOOT_URL_HINT = true, LVL_ALT = true,
	LVL_CHOICE_OWN = true, LVL_CRAFTS = true, LVL_LEVEL = true, LVL_LEVEL_PLAIN = true, LVL_MENU_LEVEL = true,
	LVL_RANGE = true, LVL_SRC_AT = true, MAP_PARTNER = true, MEN_NEW_LINE = true, MEN_TOPIC_PVP = true,
	MYCH_BAGS = true, MYCH_RECIPES_SHORT = true, MYCH_REST_ABOUT = true, MYCH_REST_PCT = true, ONT_OTHER = true,
	OPS_GROUP = true, ORD_ITEM = true, ORD_ITEM_OWNED = true, ORD_NOTE_OF = true, POLL_TOTAL = true, PRG_TIP_QTY = true,
	PRG_TIP_REP_TOP = true, PTN_TIP_CHAR = true, QUIZ_RANK = true, QUIZ_WINNER = true, RAID_MS1 = true, RAID_MS2 = true,
	RAID_OS = true, RALLY_KIND_PVP = true, RECRUIT_DISCORD = true, REP_COL_BATTLETAG = true, REP_COL_DISCORD = true,
	RH_LIST_LINKED = true, RH_PREVIEW_EVENT = true, RULES_COST = true, RV_TITLE = true, SEASON_COUNT = true,
	SEASON_MS1 = true, SEASON_MS2 = true, SEASON_OS = true, SEASON_PICK = true, SEC_FACT_HEAD = true,
	SET_DATA_PART = true, SET_LOOK_SCALE_VALUE = true, SHARE_BATTLETAG = true, SHARE_DISCORD = true,
	SHARE_EVENTS_LINE = true, SHARE_SEASON_LINE = true, SHOP_GUILD_ITEM = true, SHOP_PART = true, SHOP_PART_AGE = true,
	SHOP_TIMES = true, SOC_TOP_LINE = true, SOURCE_ACCORD = true, SOURCE_FDCP = true, SPEC_SHOCKADIN = true,
	SPEC_SMITER = true, TALENT_RANK_SHORT = true, TALENT_TREE_HEAD = true, THEME_ACCORD = true, THEME_AURORA = true,
	THEME_NEBULA = true, TL_LINE = true, TRI_NOTE_LINE = true, WINDOW_TITLE = true,
},
koKR = {
},
zhCN = {
},
}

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
},
ptBR = {
},
ruRU = {
},
koKR = {
},
zhCN = {
},
}

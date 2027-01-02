-- The members of the client's tables that our code asks for first and does without (`Enum.Foo and ...`, `if C_Timer.Bar`), and those of
-- `bit` that our tests look not to be there. The kit's mock client raises an error for a member that is not there; for these it answers
-- nil, as the game does (Tests/mock/00_kit.lua).
return [[
Enum.AddOnRestrictionType
Enum.CalendarStatus
Enum.CraftingReagentType
Enum.FontAlphabet
Enum.PlayerInteractionType
bit.rol
bit.ror
bit.tobit
bit.tohex
math.randomseed
]]

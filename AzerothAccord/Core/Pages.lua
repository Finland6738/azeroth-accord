-- Pages: how the interface is opened or asked from the layers below it, by name (ADR 0058 point 4, M36.2). Lua 5.1.
-- A file of UI/ registers a function under a name; a module of Data/ or Net/ asks for the name with arguments and gets
-- the function's answers back, or nothing when nobody registered it. The function runs at once, in the caller's stack
-- (so still in the player's click), and it looks its view up when it is asked, not when its file loads.
--   Pages.Register(name, fn)   the same name again replaces the function
--   Pages.Ask(name, ...)
--   Pages.Has(name)
-- To tell a view that something changed there is the Bus (Core/Bus.lua): no answer is wanted then.
local ADDON_NAME, ns = ...
ns = ns or {}
local Pages = {}
ns.Pages, ns.modules = Pages, ns.modules or {}
ns.modules.Pages = Pages

local type = type
local openers = {}   -- name -> function

function Pages.Register(name, fn)
	if type(name) ~= "string" or type(fn) ~= "function" then return false end
	openers[name] = fn
	return true
end

function Pages.Has(name) return openers[name] ~= nil end

function Pages.Ask(name, ...)
	local fn = openers[name]
	if fn then return fn(...) end
end

if ns.addon then ns.addon.Pages = Pages end

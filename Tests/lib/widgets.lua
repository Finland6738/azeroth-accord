-- What a test asks about the widgets that are there, with the methods of the client alone (M43.4): no list of the mock's.
local W = {}

-- `root` and every frame inside it, the parents first and the children in the order they came to their parent: fn(frame, place).
-- `place` says where the frame is in the tree ("2.14.1"), the same in two runs that make the same frames.
function W.frames(root, fn, place)
	place = place or ""
	fn(root, place)
	local children = { root:GetChildren() }
	for i, child in ipairs(children) do W.frames(child, fn, place .. (place == "" and "" or ".") .. i) end
end

-- Every text and texture of `root` and of the frames inside it: fn(region, frame, place).
function W.regions(root, fn)
	W.frames(root, function(frame, place)
		for i, region in ipairs({ frame:GetRegions() }) do fn(region, frame, place .. "/" .. i) end
	end)
end

-- The animations. The client gives the groups of a region with GetAnimationGroups and the animations of a group with GetAnimations;
-- the kit's mock has neither (M43, "Missing in the kit"), so a test that asks for them records what is made, from before it is made:
--   before_boot(function() W.record() end)   at the top of the file: every frame of the client that boots next, its textures, its
--                                            texts and UIParent keep their groups.
local groupsOf, animsOf, every = {}, {}, {}
local function watch(region)
	local create = region.CreateAnimationGroup
	region.CreateAnimationGroup = function(self, ...)
		local group = create(self, ...)
		local add = group.CreateAnimation
		animsOf[group] = {}
		group.CreateAnimation = function(g, ...)
			local anim = add(g, ...)
			table.insert(animsOf[g], anim)
			return anim
		end
		groupsOf[self] = groupsOf[self] or {}
		table.insert(groupsOf[self], group)
		table.insert(every, group)
		return group
	end
	for _, method in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture", "CreateLine" }) do
		local make = region[method]
		if make then region[method] = function(self, ...) return watch(make(self, ...)) end end
	end
	return region
end
function W.record()
	-- new tables: a group holds its region, and Lua 5.1 would keep the client of each test alive through a weak key
	groupsOf, animsOf, every = {}, {}, {}
	local createFrame = CreateFrame
	CreateFrame = function(...) return watch(createFrame(...)) end
	watch(UIParent)
end
function W.every() return every end   -- every group made since, in the order they were made
function W.groups(region) return groupsOf[region] or {} end
function W.group(region) local list = W.groups(region); return list[#list] end   -- the one made last
function W.anims(group) return animsOf[group] or {} end
function W.first(group) return W.anims(group)[1] end
function W.groupKind(region, kind)   -- the first group of `region` whose first animation is of `kind`
	for _, group in ipairs(W.groups(region)) do
		local anim = W.first(group)
		if anim and anim:GetObjectType() == kind then return group end
	end
end
-- `anim`, just played, lasts `seconds`: half of them later it is half done (the mock has no GetDuration, M43).
function W.lasts(anim, seconds, what)
	Mock.Advance(seconds / 2)
	near(anim:GetProgress(), 0.5, 1e-6, what or ("lasts " .. seconds .. " s"))
end

return W

function isPlayerAllowedToDoEditorAction(player,action)
	if isElement(player) and getElementType(player)=="player" and action and type(action)=="string" then
		return hasObjectPermissionTo(player,"resource.editor."..action, true)
	end

	return false
end

function stripHexCode(text)
	return text:gsub("#%x%x%x%x%x%x","")
end

-- Keep map attributes deterministic without modifying the table being saved.
function orderedPairs(items)
	local keys = {}
	for key in pairs(items) do table.insert(keys, key) end
	table.sort(keys)
	local index = 0
	return function()
		index = index + 1
		local key = keys[index]
		if key ~= nil then return key, items[key] end
	end
end

-- Euler conversion
-- See mtasa-blue/Shared/mods/deathmatch/logic/Utils.cpp
--------------------------------------------------------------------------------
local rad = math.rad
local deg = math.deg
local cos = math.cos
local sin = math.sin
local asin = math.asin
local atan2 = math.atan2
function euler_ZYX_to_ZXY(r)
	r[1] = rad(r[1])
	r[2] = rad(r[2])
	r[3] = rad(r[3])

	local cx = cos(r[1])
	local sx = sin(r[1])
	local cy = cos(r[2])
	local sy = sin(r[2])
	local cz = cos(r[3])
	local sz = sin(r[3])

	r[3] = deg(atan2(-(sx * sy * cz - cx * sz), sx * sy * sz + cx * cz))
	r[2] = deg(atan2(sy, cx * cy))
	r[1] = deg(asin(sx * cy))

	return r
end

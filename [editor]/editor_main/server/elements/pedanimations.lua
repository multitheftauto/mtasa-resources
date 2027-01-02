-- Also embedded in the generated map server script.
PedAnimations = {}
local defaults = {
	animBlock = "", animName = "", animDuration = -1, animLoop = "true",
	animUpdatePosition = "false", animInterruptible = "false", animFreezeLastFrame = "true",
	animBlend = 250, animSpeed = 1, animPose = -1,
}
PedAnimations.defaults = defaults

function PedAnimations.read(ped, patch)
	local values = {}
	for key, default in pairs(defaults) do
		local value = patch and patch[key]
		if value == nil and ped then value = getElementData(ped, key, false) end
		if value == nil or value == false then value = default end
		if type(default) == "number" then
			value = tonumber(value)
			if not value or value ~= value or math.abs(value) >= math.huge then return false end
		elseif default == "" then
			if type(value) ~= "string" or #value > 63 or value:find("%c") then return false end
		elseif value ~= "true" and value ~= "false" then
			return false
		end
		values[key] = value
	end
	local duration, blend, speed, pose = values.animDuration, values.animBlend, values.animSpeed, values.animPose
	if (values.animBlock == "") ~= (values.animName == "") then return false end
	if duration % 1 ~= 0 or duration < -1 or duration > 2147483647 then return false end
	if blend % 1 ~= 0 or blend < 0 or blend > 2147483647 then return false end
	if speed <= 0 or speed > 100 or (pose ~= -1 and (pose < 0 or pose > 1)) then return false end
	return values
end

function PedAnimations.apply(ped, clear)
	if not getElementData(ped, "animBlock", false) and not clear then return end
	local v = PedAnimations.read(ped)
	if not v or v.animName == "" then
		if clear then setPedAnimation(ped, false) end
		return
	end
	local posed = v.animPose >= 0
	setPedAnimation(ped, v.animBlock, v.animName, posed and -1 or v.animDuration,
		posed or v.animLoop == "true", not posed and v.animUpdatePosition == "true",
		not posed and v.animInterruptible == "true", posed or v.animFreezeLastFrame == "true", v.animBlend)
	if posed then
		setPedAnimationSpeed(ped, v.animName, 0)
		setPedAnimationProgress(ped, v.animName, v.animPose)
		return {name = v.animName, speed = 0, progress = v.animPose}
	elseif v.animSpeed ~= 1 then
		setPedAnimationSpeed(ped, v.animName, v.animSpeed)
		return {name = v.animName, speed = v.animSpeed}
	end
end

local keyboard = Movement.keyboard

local speeds = {slow = 0.01, medium = 0.1, fast = 1}

function keyboard.setScalingSpeeds(slow, medium, fast)
	speeds.slow, speeds.medium, speeds.fast = slow, medium, fast
end

function keyboard.scale(state, kind)
	if kind ~= "object" and kind ~= "marker" then return end
	local direction
	if getCommandState("element_scale_up") then
		direction = 1
	elseif getCommandState("element_scale_down") then
		direction = -1
	else
		state.scale = nil
		return
	end

	local element = state.element
	if kind == "object" and getElementData(element, "edf:dummy", false) then return end
	local current = kind == "object" and getObjectScale(element) or getMarkerSize(element)
	local step = tonumber(exports.editor_gui:sx_getOptionData("elemScalingSnap"))
	state.scale = (state.scale or current) + direction * Movement.getSpeed(speeds)
	local value = Movement.snap(state.scale, step)
	if value == current then return end
	if kind == "object" then
		setObjectScale(element, value)
	else
		setMarkerSize(element, value)
	end
end

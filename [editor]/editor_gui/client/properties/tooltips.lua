local ui = GUIState.properties
local descriptions = {}
local tip, lastOver, timer
local visible = false

function ui.describeControl(control, label, text)
	if type(text) ~= "string" then return end
	descriptions[label] = text
	for _, element in pairs(control.GUI) do descriptions[element] = text end
end

local function hide()
	if timer then killTimer(timer) end
	if visible then tooltip.FadeOut(tip) end
	timer, lastOver, visible = nil, nil, false
end

local function mouseMove()
	if lastOver == source then return end
	hide()
	lastOver = source
	local text = descriptions[source]
	if not text then return end
	timer = setTimer(function()
		timer = nil
		local x, y = getCursorPosition()
		if not x then return end
		tip = tip or tooltip.Create(0, 0, text)
		tooltip.SetText(tip, text)
		tooltip.SetPosition(tip, math.floor(x * GUIState.screenX) + 10, math.floor(y * GUIState.screenY) + 10)
		tooltip.FadeIn(tip, 5)
		visible = true
	end, 750, 1)
end

function ui.startTooltips()
	descriptions[ui.id] = "Unique identifier for this element.  Blank the text to allow the editor to auto-assign an ID."
	descriptions[ui.idLabel] = descriptions[ui.id]
	addEventHandler("onClientMouseMove", root, mouseMove)
end

function ui.stopTooltips()
	removeEventHandler("onClientMouseMove", root, mouseMove)
	hide()
	descriptions = {}
end

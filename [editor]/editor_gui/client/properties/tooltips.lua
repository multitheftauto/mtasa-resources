local ui = GUIState.properties

local defaultParentText = "This element's parent for the map tree structure"
local idTip, parentTip
local descriptions, created = {}, {}
local lastOver, visible, timer

function ui.createTooltips()
	idTip = tooltip.Create(0, 0, "Unique identifier for this element.  Blank the text to allow the editor to auto-assign an ID.")
	parentTip = tooltip.Create(0, 0, defaultParentText)
end

function ui.describeParent(text)
	tooltip.SetText(parentTip, text or defaultParentText)
end

function ui.describeControl(control, label, text)
	if type(text) ~= "string" then return end
	local tip = tooltip.Create(0, 0, text)
	table.insert(created, tip)
	descriptions[label] = tip
	for _, element in pairs(control.GUI) do
		descriptions[element] = tip
	end
end

local function hide()
	if timer then killTimer(timer) end
	if visible then tooltip.FadeOut(visible) end
	timer, visible, lastOver = nil, nil, nil
end

local function mouseMove()
	if lastOver == source then return end
	hide()
	lastOver = source
	local tip = descriptions[source]
	if source == ui.idLabel or source == ui.id then
		tip = idTip
	elseif source == ui.parentLabel or GUIState.findKey(ui.parent.GUI, source) then
		tip = parentTip
	end
	if not tip then return end

	timer = setTimer(function()
		timer = nil
		local x, y = getCursorPosition()
		if not x then return end
		local w, h = guiGetScreenSize()
		visible = tip
		tooltip.SetPosition(tip, math.floor(x * w) + 10, math.floor(y * h) + 10)
		tooltip.FadeIn(tip, 5)
	end, 750, 1)
end

function ui.startTooltips()
	addEventHandler("onClientMouseMove", root, mouseMove)
end

function ui.stopTooltips()
	removeEventHandler("onClientMouseMove", root, mouseMove)
	hide()
	for _, tip in ipairs(created) do destroyElement(tip) end
	created, descriptions = {}, {}
end

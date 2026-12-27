local focused
local heldKey, repeatTimer

local function stopRepeat()
	if repeatTimer and isTimer(repeatTimer) then killTimer(repeatTimer) end
	heldKey, repeatTimer = nil, nil
end

local function moveSelection(delay)
	repeatTimer = nil
	local list = focused
	if not list or not heldKey or list.rowCount == 0 then return end
	local row = list.selected
	if heldKey == list.keyUp then
		row = row <= 1 and list.rowCount or row - 1
	else
		row = row >= list.rowCount and 1 or row + 1
	end
	list:setSelected(row)
	if focused ~= list or not heldKey then return end
	list:centre(row)
	repeatTimer = setTimer(moveSelection, delay, 1, math.max(50, delay - 100))
end

local function handleKey(key, state)
	if state == "up" then
		if key == heldKey then stopRepeat() end
		return
	end
	stopRepeat()
	heldKey = key
	moveSelection(500)
end

function browserList.focusKeyboard(list)
	if focused == list then return end
	stopRepeat()
	if focused then
		unbindKey(focused.keyUp, "both", handleKey)
		unbindKey(focused.keyDown, "both", handleKey)
	end
	focused = list
	if focused then
		bindKey(focused.keyUp, "both", handleKey)
		bindKey(focused.keyDown, "both", handleKey)
	end
end

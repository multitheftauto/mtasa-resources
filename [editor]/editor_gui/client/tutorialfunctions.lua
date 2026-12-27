local tutorial = GUIState.tutorial
local toolbar = GUIState.toolbar
local screenX, screenY = GUIState.screenX, GUIState.screenY
local index, timer, buttons
local message, previous, started, highlights
local FADE = 300

addEvent("onClientElementDrop")
addEvent("onClientElementSelect")

local function drawMessage(line, elapsed, opacity)
	local x = 5
	if line.width + x > screenX then
		local distance = math.max(0, elapsed - 1700) * 0.05
		if distance < line.width then
			x = x - distance
		else
			x = screenX - (distance - line.width) % (line.width + screenX)
		end
	end
	local color = tocolor(255, 255, 255, math.ceil(255 * opacity))
	dxDrawText(line.text, x, screenY - dxGetFontHeight(1, "default"), screenX, screenY,
		color, 1, "default", "left", "center", false, false, true)
end

local function render()
	local now = getTickCount()
	local elapsed = now - started
	if not index and elapsed >= 25000 then
		removeEventHandler("onClientRender", root, render)
		message, previous = nil, nil
		return
	end
	dxDrawRectangle(0, screenY - 19, screenX, 19, -1358954496, true)
	if previous and elapsed < FADE then
		drawMessage(previous, now - previous.start, 1 - elapsed / FADE)
	elseif now >= message.start then
		local age = now - message.start
		drawMessage(message, age, math.min(1, age / FADE))
	end
	local color = tocolor(255, 0, 0, 120 * math.abs(elapsed % 1000 - 500) / 500)
	for _, icon in ipairs(highlights) do
		if isElement(icon) and guiGetVisible(icon) then
			local x, y = guiGetPosition(icon, false)
			local w, h = guiGetSize(icon, false)
			dxDrawRectangle(x + 1, y + 1, w - 1, h - 1, color, true)
		end
	end
end

local function highlight(step)
	highlights = {}
	tutorial.block = ""
	if step.element then
		for icon, item in pairs(toolbar.elementIcons) do
			if item.resource == "editor_main" and item.elementName == step.element then
				tutorial.block, highlights[1] = icon, icon
				return
			end
		end
	elseif step.button or step.highlight then
		local names = step.highlight or {step.button}
		for icon, item in pairs(toolbar.icons) do
			for _, name in ipairs(names) do
				if item.name == name then
					highlights[#highlights + 1] = icon
					if step.button then tutorial.block = icon end
				end
			end
		end
	end
end

local function dismissTutorial()
	GUIState.options.tutorialOnStart:setValue(false)
	Options.saveControl("tutorialOnStart")
	tutorial.block = nil
end

local showStep
local function nextStep()
	showStep(index + 1)
end

local function onSelect(mode)
	if mode == tutorial.step.selectMode then nextStep() end
end

local function setStepActive(step, active)
	local handler = active and addEventHandler or removeEventHandler
	if step.cursor then
		local bind = active and bindControl or unbindControl
		bind("toggle_cursor", "down", nextStep)
	end
	if step.drop then handler("onClientElementDrop", root, nextStep) end
	if step.selectMode then handler("onClientElementSelect", root, onSelect) end
	if step.lockKeys then editor_main.toggleEditorKeys(not active) end
	if step.disable then
		for _, button in ipairs(buttons[step.disable]) do guiSetEnabled(button, not active) end
	end
	if step.click then
		for _, button in ipairs(buttons[step.click]) do
			if active then
				addEventHandler("onClientGUIClick", button, nextStep, false)
			else
				removeEventHandler("onClientGUIClick", button, nextStep)
			end
		end
	end
end

function showStep(position)
	if timer and isTimer(timer) then killTimer(timer) end
	setStepActive(tutorial.step, false)
	index = position
	local step = tutorial.steps[index]
	tutorial.step = step
	started = getTickCount()
	previous = message
	message = {text = step.message, width = dxGetTextWidth(step.message, 1, "default"),
		start = started + (previous and FADE + 200 or 0)}
	highlight(step)
	setStepActive(step, true)
	if step.delay then
		timer = setTimer(function()
			timer = nil
			showStep(position + (step.timeoutAdvance or 1))
		end, step.delay * 1000, 1)
	elseif step.finish then
		index, tutorial.step = nil, {}
		guiSetEnabled(GUIState.properties.btnPullout, true)
		dismissTutorial()
	end
end

function tutorial.advance(action)
	if action and tutorial.step.wait == action then showStep(index + (tutorial.step.advance or 1)) end
end

local function startTutorial()
	local browser, properties = GUIState.browser.gui, GUIState.properties
	buttons = {
		browser = {browser.ok, browser.cancel},
		cancel = {browser.cancel},
		properties = {properties.btnApply, properties.btnCancel, properties.btnOK},
		current = {GUIState.currentElements.gui.close},
	}
	guiSetEnabled(properties.btnPullout, false)
	showStep(1)
	addEventHandler("onClientRender", root, render)
end

local welcomeText = [[Welcome to the MTA:SA Map Editor.  This is your first time using the editor, so you are able to enter tutorial mode which will teach you the basics of using the editor.

If you want to skip the tutorial, press the 'Skip Tutorial' button.  Otherwise, press the 'Proceed' button.]]

function welcomeUser()
	if not GUIState.options.tutorialOnStart:getValue() then return end
	editor_main.setMode(2)
	guiSetInputEnabled(true)
	tutorial.block = ""
	local window = guiCreateWindow(screenX / 2 - 300, screenY / 2 - 150, 600, 300, "Welcome to the Map Editor!", false)
	local label = guiCreateLabel(13, 25, 585, 200, welcomeText, false, window)
	guiLabelSetVerticalAlign(label, "center")
	guiLabelSetHorizontalAlign(label, "center", true)
	local function button(x, text, action)
		local control = guiCreateButton(x, 215, 180, 46, text, false, window)
		addEventHandler("onClientGUIClick", control, function()
			editor_main.setMode(1)
			destroyElement(window)
			guiSetInputEnabled(false)
			action()
		end, false)
	end
	button(83, "Proceed", startTutorial)
	button(318, "Skip Tutorial", dismissTutorial)
end

local useTeams = get("*use_team_colors") == "true"
local useNametags = get("*use_nametag_colors") == "true"
local blipSize = get("*blip_size")
local blipAlpha = get("*blip_alpha")
local color = get("*blip_color")
local blipRange = get("*blip_range")
local colors = {}
local blips = {}
local playerHasDefaultNametagColor
local outputDebugStringTypePlayerColors = "playerColors"
local outputDebugStringTypeUseTeamsAndNametagIsFalse = "useTeamsAndNametagsIsFalse"

local function resourceStart()
	for i, player in ipairs(Element.getAllByType("player")) do
		createPlayerBlip(player)
	end

	if playerHasDefaultNametagColor and not useTeams then
		local playercolorsResource = getResourceFromName("playercolors")
		if not playercolorsResource then
			giveOutputDebugStringOut("Install", outputDebugStringTypePlayerColors)
		--elseif playercolorsResource and getResourceState(playercolorsResource) ~= "running" then
			--giveOutputDebugStringOut("Start", outputDebugStringTypePlayerColors) -- Disabled this debug because every time you run a test in map editor you get this.
		end
	end

	if not useTeams and not useNametags then
		giveOutputDebugStringOut(_, outputDebugStringTypeUseTeamsAndNametagIsFalse)
	end
	if not (useTeams or useNametags) then
		addCommandHandler("setblipcolor", setBlipColor)
	end
end
addEventHandler("onResourceStart", resourceRoot, resourceStart)

function giveOutputDebugStringOut(instruction, outputDebugStringType)
	if outputDebugStringType then
		local outputDebugStringText
		if instruction and outputDebugStringType == outputDebugStringTypePlayerColors then
			outputDebugStringText = instruction .. " the playercolors resource if you want random nametag and blip colors."
		elseif outputDebugStringType == outputDebugStringTypeUseTeamsAndNametagIsFalse then
			outputDebugStringText = "use_team_colors and use_nametag_colors is false therefore the default blip_color is used. You can change it manually in the admin panel playerblips settings or in the meta.xml file."
		end
		outputDebugString("playerblips: " .. outputDebugStringText, 4, 255, 125, 0)
	end
end

function createPlayerBlip(player)
	if (not player or not isElement(player) or player.type ~= "player") then return false end
	local r, g, b
	if (useTeams and player.team) then
		r, g, b = player.team:getColor()
	elseif useNametags then
		r, g, b = getPlayerNametagColor(player)
		if not playerHasDefaultNametagColor then
			if r == 255 and g == 255 and b == 255 then
				playerHasDefaultNametagColor = true
			end
		end
	elseif (colors[player]) then
		r, g, b = colors[player][1], colors[player][2], colors[player][3]
	else
		r, g, b = color[1], color[2], color[3]
	end
	if isElement(blips[player]) then
		blips[player]:setColor(r, g, b, blipAlpha)
	else
		blips[player] = Blip.createAttachedTo(player, 0, blipSize, r, g, b, blipAlpha, 0, blipRange)
		clearElementVisibleTo(blips[player])

		for _, v in pairs(getElementsByType("player")) do
			if v ~= player then
				setElementVisibleTo(blips[player], v, true)
			end
		end
	end
end

function setBlipColor(player, _, r, g, b)
	r, g, b = tonumber(r), tonumber(g), tonumber(b)
	if (r and g and b) then
		if (r >= 0 and r <= 255 and g >= 0 and g <= 255 and b >= 0 and b <= 255) then
			colors[player] = {r, g, b}
			createPlayerBlip(player)
		else
			outputChatBox("Couldn't change blip color - numbers must be between 0 and 255", player, 255, 0, 0)
		end
	else
		outputChatBox("Couldn't change blip color - invalid arguments specified", player, 255, 0, 0)
	end
end

function destroyPlayerBlip(player)
	if (not player or not isElement(player) or player.type ~= "player") then return false end
	if isElement(blips[player]) then
		blips[player]:destroy()
	end
	blips[player] = nil
	colors[player] = nil
end

addEventHandler("onPlayerJoin", root, function()
	for k, v in pairs(blips) do
		if k ~= source then
			setElementVisibleTo(v, source, true)
		end
	end
end)
addEventHandler("onPlayerQuit", root, function()
	destroyPlayerBlip(source)
end)
addEventHandler("onPlayerWasted", root, function()
	destroyPlayerBlip(source)
end)
addEventHandler("onPlayerSpawn", root, function()
	createPlayerBlip(source)
end)
addEventHandler("onPlayerTeamChange", root, function()
	createPlayerBlip(source)
end)

local settingPrefix = "*" .. getResourceName(getThisResource()) .. "."

addEventHandler("onSettingChange", root,
	function(settingName, settingValueEx, settingValue)
		if settingName:sub(1, #settingPrefix) ~= settingPrefix then
			return
		end

		local setting = settingName:sub(#settingPrefix + 1)
		local value = fromJSON(settingValue)
		if value == nil then
			value = settingValue
		end

		if setting == "use_team_colors" then
			useTeams = value == true or value == "true"
		elseif setting == "use_nametag_colors" then
			useNametags = value == true or value == "true"
		elseif setting == "blip_size" then
			blipSize = tonumber(value)
		elseif setting == "blip_alpha" then
			blipAlpha = tonumber(value)
		elseif setting == "blip_color" then
			color = value
		elseif setting == "blip_range" then
			blipRange = tonumber(value)
		else
			return
		end

		for _, player in ipairs(getElementsByType("player")) do
			if isElement(blips[player]) then
				blips[player]:destroy()
				blips[player] = nil
				createPlayerBlip(player)
			end
		end
	end
)

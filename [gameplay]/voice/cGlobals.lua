SETTINGS_REFRESH = 2000 -- Interval in which team channels are refreshed, in MS.
bShowChatIcons = true

voicePlayers = {}
globalMuted = {}

local renderingIcons = false

local function updateVoiceRendering()
	local shouldRender = bShowChatIcons and next(voicePlayers) ~= nil
	if shouldRender == renderingIcons then return end

	if shouldRender then
		addEventHandler ( "onClientRender", root, drawVoiceIcons )
	else
		removeEventHandler ( "onClientRender", root, drawVoiceIcons )
	end
	renderingIcons = shouldRender
end

---
addEventHandler ( "onClientPlayerVoiceStart", root,
	function()
		if isPlayerVoiceMuted ( source ) then
			cancelEvent()
			return
		end
		voicePlayers[source] = true
		updateVoiceRendering()
	end
)

addEventHandler ( "onClientPlayerVoiceStop", root,
	function()
		voicePlayers[source] = nil
		updateVoiceRendering()
	end
)

addEventHandler ( "onClientPlayerQuit", root,
	function()
		voicePlayers[source] = nil
		updateVoiceRendering()
	end
)
---

function checkValidPlayer ( player )
	if not isElement(player) or getElementType(player) ~= "player" then
		outputDebugString ( "is/setPlayerVoiceMuted: Bad 'player' argument", 2 )
		return false
	end
	return true
end

---

setTimer (
	function()
		bShowChatIcons = getElementData ( resourceRoot, "show_chat_icon", show_chat_icon )
		updateVoiceRendering()
	end,
SETTINGS_REFRESH, 0 )

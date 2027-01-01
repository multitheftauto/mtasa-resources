-- FILE: mapEditorScriptingExtension_c.lua
-- PURPOSE: Prevent the map editor feature set being limited by what MTA can load from a map file by adding a script file to maps
-- VERSION: RemoveWorldObjects (v1) AutoLOD (v3) BreakableObjects (v1) Particles (v1) Sounds (v2) Textures (v1)

-- Shared by the editor's live previews and the client script copied to saved maps.
local containers = {genrl=true, feet=true, pain_a=true, script=true, spc_ea=true, spc_fa=true,
	spc_ga=true, spc_na=true, spc_pa=true}

local function stopSoundPoint(state)
	if isElement(state.sound) then stopSound(state.sound) end
	state.sound, state.entered = nil, nil
end

local function updateSoundPoint(state, node, cx, cy, cz)
	local settings = state.settings
	local x, y, z = getElementPosition(node)
	local range = math.max(1, math.min(8191, tonumber(settings.maxDistance) or 20))
	if (x-cx)^2 + (y-cy)^2 + (z-cz)^2 > range^2 then
		if state.entered then stopSoundPoint(state) end
		return
	end
	if state.entered then
		if isElement(state.sound) and (state.x ~= x or state.y ~= y or state.z ~= z) then
			setElementPosition(state.sound, x, y, z)
			state.x, state.y, state.z = x, y, z
		end
		return
	end

	-- Completed one-shots and missing audio must not retry every frame.
	state.entered = true
	local looped = settings.looped == "true" or settings.looped == true
	local path = type(settings.url) == "string" and settings.url:match("^%s*(.-)%s*$")
	local sound
	if path and path ~= "" then
		sound = playSound3D(path, x, y, z, looped)
	else
		local container = settings.container or "genrl"
		local bank, id = tonumber(settings.bankId) or 136, tonumber(settings.soundId) or 65
		if not containers[container] or bank < 0 or bank > 65535 or id < 0 or id > 65535
			or bank % 1 ~= 0 or id % 1 ~= 0 then return end
		sound = playSFX3D(container, bank, id, x, y, z, looped)
	end
	if not sound then return end
	state.sound, state.x, state.y, state.z = sound, x, y, z
	setElementDimension(sound, getElementDimension(node))
	setElementInterior(sound, getElementInterior(node))
	setSoundVolume(sound, math.max(0, math.min(1, tonumber(settings.volume) or 1)))
	local speed = tonumber(settings.speed)
	setSoundSpeed(sound, speed and speed > 0 and speed < math.huge and speed or 1)
	setSoundMaxDistance(sound, range)
end

local function stopParticle(state)
	if isElement(state.particle) then destroyElement(state.particle) end
	state.particle, state.retry = nil, nil
end

local function updateParticle(state, options, x, y, z, dimension, interior, now)
	if state.options ~= options or state.dimension ~= dimension or state.interior ~= interior then
		stopParticle(state)
		state.options, state.dimension, state.interior = options, dimension, interior
	end
	if isElement(state.particle) then
		if state.x ~= x or state.y ~= y or state.z ~= z then
			setElementPosition(state.particle, x, y, z)
			state.x, state.y, state.z = x, y, z
		end
		return true
	end
	-- GTA removes finite effects when they finish. Replay them without
	-- repeatedly allocating failed systems or short flashes every frame.
	if state.retry and now < state.retry then return end
	state.retry = now + 1500
	local distance = tonumber(options.drawDistance) or 0
	if distance < 1 or distance > 8191 then distance = 0 end
	local name = options.effect or "fire"
	if type(name) ~= "string" or #name >= 96 then return false end
	local effect = createEffect(name, x, y, z, tonumber(options.rotX) or 0,
		tonumber(options.rotY) or 0, tonumber(options.rotZ) or 0, distance, false)
	if not effect then return false end
	state.particle, state.x, state.y, state.z = effect, x, y, z
	setEffectDensity(effect, math.max(0, math.min(2, tonumber(options.density) or 1)))
	setEffectSpeed(effect, math.max(0, math.min(32, tonumber(options.speed) or 1)))
	return true
end

-- Shared by streamed objects using the same donor texture.
local shaders, active, saved, previews = {}, {}, {}, {}
local effect = [[
texture image;
technique replace {
	pass P0 {
		Texture[0] = <image>;
		ColorOp[0] = Modulate;
		ColorArg1[0] = Texture;
		ColorArg2[0] = Diffuse;
		AlphaOp[0] = Modulate;
		AlphaArg1[0] = Texture;
		AlphaArg2[0] = Diffuse;
	}
}
]]
local function acquire(entry)
	local model, name = entry[1], entry[2]
	if type(model) ~= "number" or model < 0 or model > 19999 or type(name) ~= "string" or name:find("[*?]") then return end
	local key = model .. ":" .. name
	local item = shaders[key]
	if not item then
		local ok, textures = pcall(engineGetModelTextures, model, name)
		if not ok or not textures then return end
		local image = textures[name]
		for other, texture in pairs(textures) do
			if other ~= name then destroyElement(texture) end
		end
		if not image then return end
		local shader = dxCreateShader(effect)
		if not shader or not dxSetShaderValue(shader, "image", image) then
			if shader then destroyElement(shader) end
			destroyElement(image)
			return
		end
		item = {shader = shader, image = image, key = key, count = 0}
		shaders[key] = item
	end
	item.count = item.count + 1
	return item
end

local function release(object)
	if not active[object] then return end
	for name, item in pairs(active[object]) do
		engineRemoveShaderFromWorldTexture(item.shader, name, object)
		item.count = item.count - 1
		if item.count == 0 then
			shaders[item.key] = nil
			destroyElement(item.shader)
			destroyElement(item.image)
		end
	end
	active[object] = nil
end

local editor = getResourceName(getThisResource()) == "editor_main"
local function refresh(object)
	release(object)
	if not isElementStreamedIn(object) then return end
	local data = saved[object]
	if editor then
		local parent = getElementParent(object)
		if not parent or getElementType(parent) ~= "mapContainer" then return end
		data = previews[object] or getElementData(object, "textureReplacements", false)
	end
	-- MTA decodes JSON map attributes into tables. Editor previews still use strings.
	local entries = data
	if type(data) == "string" and data ~= "-" then entries = fromJSON(data) end
	if type(entries) ~= "table" then return end
	local success = true
	for name, entry in pairs(entries) do
		if type(name) == "string" and not name:find("[*?]") and type(entry) == "table" then
			local item = acquire(entry)
			if item then
				active[object] = active[object] or {}
				active[object][name] = item
				if not engineApplyShaderToWorldTexture(item.shader, name, object) then success = false end
			else
				success = false
			end
		end
	end
	return success
end

addEventHandler("onClientElementStreamIn", root, function()
	if getElementType(source) == "object" and (editor or saved[source]) then refresh(source) end
end)
addEventHandler("onClientElementStreamOut", root, function() release(source) end)
addEventHandler("onClientElementDestroy", root, function()
	release(source)
	saved[source], previews[source] = nil, nil
end)

if editor then
	addEvent("editor:previewTextures", false)
	addEventHandler("editor:previewTextures", root, function(data)
		previews[source] = data
		if refresh(source) == false then cancelEvent() end
	end)
	addEventHandler("onClientElementDataChange", root, function(key)
		if key == "textureReplacements" and getElementType(source) == "object" then refresh(source) end
	end)
	addEventHandler("onClientResourceStart", resourceRoot, function()
		for _, object in ipairs(getElementsByType("object", resourceRoot, true)) do refresh(object) end
	end)
	EditorState.stopSoundPoint = stopSoundPoint
	EditorState.updateSoundPoint = updateSoundPoint
	EditorState.updateParticle = updateParticle
	EditorState.stopParticle = stopParticle
	return
end

addEvent("mapEditorTextures", true)
addEventHandler("mapEditorTextures", resourceRoot, function(entries)
	for object, data in pairs(entries) do
		if isElement(object) then
			saved[object] = data
			refresh(object)
		end
	end
end, false)

local sounds = {}
local soundTimer
local function refreshSounds()
	local cx, cy, cz = getCameraMatrix()
	local dimension, interior = getElementDimension(localPlayer), getCameraInterior()
	for node, state in pairs(sounds) do
		if not isElement(node) then
			stopSoundPoint(state)
			sounds[node] = nil
		elseif dimension == getElementDimension(node) and interior == getElementInterior(node) then
			updateSoundPoint(state, node, cx, cy, cz)
		elseif state.entered then
			stopSoundPoint(state)
		end
	end
end

addEvent("mapEditorSounds", true)
addEventHandler("mapEditorSounds", resourceRoot, function(entries)
	for node, settings in pairs(entries) do
		if isElement(node) then
			if sounds[node] then stopSoundPoint(sounds[node]) end
			sounds[node] = {settings = settings}
		end
	end
	refreshSounds()
	if not soundTimer then soundTimer = setTimer(refreshSounds, 250, 0) end
end, false)

-- Effects cannot be assigned to a dimension. Only create them in the
-- viewer's current dimension and interior.
local particles = {}
local refreshTimer
local function refreshParticles()
	local dimension, interior = getElementDimension(localPlayer), getCameraInterior()
	local now = getTickCount()
	for node, state in pairs(particles) do
		if not isElement(node) then
			stopParticle(state)
			particles[node] = nil
		elseif dimension == getElementDimension(node) and interior == getElementInterior(node) then
			local x, y, z = getElementPosition(node)
			updateParticle(state, state.settings, x, y, z, dimension, interior, now)
		elseif state.particle then
			stopParticle(state)
		end
	end
end

addEvent("mapEditorParticles", true)
addEventHandler("mapEditorParticles", resourceRoot, function(entries)
	for node, settings in pairs(entries) do
		if isElement(node) then
			particles[node] = particles[node] or {}
			particles[node].settings = settings
		end
	end
	refreshParticles()
	if not refreshTimer then refreshTimer = setTimer(refreshParticles, 250, 0) end
end, false)

function setLODsClient(lodTbl)
	for model in pairs(lodTbl) do
		engineSetModelLODDistance(model, 300)
	end
end
addEvent("setLODsClient", true)
addEventHandler("setLODsClient", resourceRoot, setLODsClient)

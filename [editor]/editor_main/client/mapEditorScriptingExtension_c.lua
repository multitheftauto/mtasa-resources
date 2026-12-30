-- FILE: mapEditorScriptingExtension_c.lua
-- PURPOSE: Prevent the map editor feature set being limited by what MTA can load from a map file by adding a script file to maps
-- VERSION: RemoveWorldObjects (v1) AutoLOD (v3) BreakableObjects (v1) Particles (v1)

-- Shared by the editor's live previews and the client script copied to saved maps.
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

if getResourceName(getThisResource()) == "editor_main" then
	EditorState.updateParticle = updateParticle
	EditorState.stopParticle = stopParticle
	return
end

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

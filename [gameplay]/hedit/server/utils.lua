--[[
    |> EVENTS
        importHandling [ source = player | args ( element vehicle, table toImport ) ]
        resetHandling [ source = player | args ( element vehicle, int baseVehicleID ) ]

    |> FUNCTIONS
        setHandlingFromTable ( element vehicle, table tab )
]]

addEventHandler ( "onPlayerResourceStart", root, function ( startedResource )
    if startedResource ~= resource then return end

    local pAccount = getPlayerAccount ( source )
    local canAccess = hasObjectPermissionTo(source, "resource.hedit.access", true)
    if isGuestAccount ( pAccount ) then
        triggerClientEvent ( source, "updateClientRights", source, false, false, canAccess )
    else
        local admin = isObjectInACLGroup ( "user."..getAccountName ( pAccount ), aclGetGroup ( "Admin" ) )
        triggerClientEvent ( source, "updateClientRights", source, true, admin, canAccess )
    end
end )


local function isFiniteNumber(value)
    local number = tonumber(value)
    return number and math.abs(number) < math.huge
end

function isValidHandlingArgument(property, value)
    if type(property) ~= "string" or not isHandlingPropertyValid(property) then return false end
    if type(value) == "string" and #value > 128 then return false end
    if property == "identifier" then return type(value) == "string" end
    if property == "ABS" and (type(value) == "boolean" or value == "true" or value == "false") then return true end
    if property == "centerOfMass" then
        if type(value) == "string" then
            local x, y, z = value:match("^([^,]+),([^,]+),([^,]+)$")
            return isFiniteNumber(x) and isFiniteNumber(y) and isFiniteNumber(z)
        end
        if type(value) ~= "table" then return false end
        for key in pairs(value) do
            if key ~= 1 and key ~= 2 and key ~= 3 then return false end
        end
        return isFiniteNumber(value[1]) and isFiniteNumber(value[2]) and isFiniteNumber(value[3])
    end
    if isHandlingPropertyHexadecimal(property) and type(value) == "string" then
        return #value <= 8 and value:match("^%x+$") ~= nil
    end
    if isHandlingPropertyCorrectable(property) and type(value) == "string" then
        return isValueCorrected(value) ~= nil or value == "tall" or isFiniteNumber(value)
    end
    return isFiniteNumber(value)
end

function handlingMod ( handling )
    if not isValidPlayer(client) or not isValidVehicle(source) then return false end
    if eventName == "resetHandling" then
        if type(handling) ~= "number" or handling % 1 ~= 0 or not isValidVehicleModel(handling) then return false end
    else
        if type(handling) ~= "table" or not next(handling) then return false end
        for property, value in pairs(handling) do
            -- The GTA IV importer calls the monetary field monetaryValue.
            if property == "monetaryValue" then
                if not isFiniteNumber(value) then return false end
            elseif not isValidHandlingArgument(property, value) then
                return false
            end
        end
    end

    local executeEvent = {
        resetHandling = function ( )
            setHandlingFromTable ( source, getOriginalHandling ( handling ) )
            setVehicleSaved ( source, true )
            addLogEntry ( source, client, "resetted", nil, nil, 1 )
        end,
        loadClientHandling = function ( )
            setHandlingFromTable ( source, handling )
            setVehicleSaved ( source, true )
            addLogEntry ( source, client, "loaded", nil, nil, 1 )
        end,
        importHandling = function ( )
            setHandlingFromTable ( source, handling )
            setVehicleSaved ( source, false )
            addLogEntry ( source, client, "imported", nil, nil, 1 )
        end
    }

    executeEvent[eventName]()
    triggerClientEvent ( client, "showView", client, "previous" )

    return true
end


addEvent ( "resetHandling", true )
addEvent ( "loadClientHandling", true )
addEvent ( "importHandling", true )
addEventHandler ( "resetHandling", root, handlingMod )
addEventHandler ( "loadClientHandling", root, handlingMod )
addEventHandler ( "importHandling", root, handlingMod )


--


function setHandlingFromTable ( vehicle, tab, exe )
    if not isValidVehicle ( vehicle ) then
        if DEBUGMODE then
            error ( "Invalid vehicle at event 'setHandlingFromTable'!", 2 )
        end
        return false
    end

    for property,value in pairs ( tab ) do
        outputDebugString ( "PROPERTY: "..property.." - VALUE: "..tostring(value).." - TYPE: "..type(value) )

        if property == "maxVelocity" and (tonumber(value) > 13.02 and tonumber(value) < 13.1) then
            value = 13.04
        end

        if (property == "steeringLock") and (getVehicleType(vehicle) == "Bike" or getVehicleType(vehicle) == "BMX") and tonumber(value) < 1 then
            value = 1
        end

        setVehicleHandling ( vehicle, property, value, false )
    end

    return true
end

local function onRemoteLockRequest(vehicle, state)
	if not client or source ~= client or not isValidVehicle(vehicle) or type(state) ~= "boolean" then
		return
	end

	setVehicleLocked(vehicle, state)
end
addEvent("vehicleLockRequest", true)
addEventHandler("vehicleLockRequest", root, onRemoteLockRequest)

--This function parses the meta.xml settings, storing them all as element data of resourceRoot (for use clientside).
function parseMetaSettings()
	local propertySettings = {}
	for handlingProperty,_ in pairs(handlingLimits) do
		local settingExists = get("*enable_"..handlingProperty)
		if settingExists then
			propertySettings[handlingProperty] = tobool(settingExists)
		else
			propertySettings[handlingProperty] = false
			outputDebugString("Missing setting for "..handlingProperty..", defaulting to false.", 2)
		end
	end
	setElementData(resourceRoot, "hedit:propertySettings", propertySettings, true, "deny")
end

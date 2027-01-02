local function isFiniteNumber(value)
    return type(value) == "number" and math.abs(value) < math.huge
end

local function isIntegerInRange(value, minimum, maximum)
    return type(value) == "number" and value % 1 == 0 and value >= minimum and value <= maximum
end

g_RPCFunctionsValidation = {
    addPedClothes = function(thePlayer, clothesTexture, clothesModel, clothesType, ...)
        if client ~= thePlayer then return false end
        if type(clothesTexture) ~= "string" then return false end
        if type(clothesModel) ~= "string" then return false end
        if not isIntegerInRange(clothesType, 0, 17) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    addVehicleUpgrade = function(theVehicle, upgrade, ...)
        if not theVehicle or getPedOccupiedVehicle(client) ~= theVehicle then return false end
        if not isIntegerInRange(tonumber(upgrade), 1000, 1193) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    fadeVehiclePassengersCamera = function(toggle)
        if type(toggle) ~= "boolean" then return false end
        return true
    end,
    fixVehicle = function(theVehicle, ...)
        if not theVehicle or getPedOccupiedVehicle(client) ~= theVehicle then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    giveMeVehicles = function(vehicleId)
        if not isIntegerInRange(vehicleId, 400, 611) then return false end
        return true
    end,
    giveMeWeapon = function(weapon, amount)
        weapon = tonumber(weapon)
        if not isIntegerInRange(weapon, 1, 46) or (weapon >= 19 and weapon <= 21) then return false end
        if not isIntegerInRange(amount, 1, 999999999) then return false end
        return true
    end,
    removePedClothes = function(thePlayer, clothesType, ...)
        if client ~= thePlayer then return false end
        if not isIntegerInRange(clothesType, 0, 17) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    removePedFromVehicle = function(thePlayer, ...)
        if client ~= thePlayer then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    removeVehicleUpgrade = function(theVehicle, upgrade, ...)
        if not theVehicle or getPedOccupiedVehicle(client) ~= theVehicle then return false end
        if not isIntegerInRange(upgrade, 1000, 1193) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setElementAlpha = function(thePlayer, alpha, ...)
        if client ~= thePlayer then return false end
        if not isFiniteNumber(alpha) or alpha < 0 or alpha > 255 then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setElementInterior = function(thePlayerOrVehicle, interior, ...)
        if not thePlayerOrVehicle or (client ~= thePlayerOrVehicle and thePlayerOrVehicle ~= getPedOccupiedVehicle(client)) then return false end
        interior = tonumber(interior)
        if not interior or interior % 1 ~= 0 or interior < 0 or interior > 255 then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setElementPosition = function(element, x, y, z, ...)
        if not element or select("#", ...) > 0 then return false end
        if client ~= element and element ~= getPedOccupiedVehicle(client) then return false end
        if not isFiniteNumber(x) then return false end
        if not isFiniteNumber(y) then return false end
        if not isFiniteNumber(z) then return false end
        return true
    end,
    setCameraInterior = function (thePlayer, interior, ...)
        if client ~= thePlayer then return false end
        interior = tonumber(interior)
        if not interior or interior % 1 ~= 0 or interior < 0 or interior > 255 then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setMySkin = function(skinId)
        if not isFiniteNumber(skinId) then return false end
        return true
    end,
    setPedAnimation = function(thePlayer, block, anim, time, loop, updatePosition, ...)
        if client ~= thePlayer then return false end
        if block == false then return anim == nil and time == nil and loop == nil and updatePosition == nil and select("#", ...) == 0 end
        if block ~= nil and type(block) ~= "string" then return false end
        if anim ~= nil and type(anim) ~= "string" then return false end
        if time ~= nil and not isFiniteNumber(time) then return false end
        if loop ~= nil and type(loop) ~= "boolean" then return false end
        if updatePosition ~= nil and type(updatePosition) ~= "boolean" then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setPedFightingStyle = function(thePlayer, style, ...)
        if client ~= thePlayer then return false end
        if not isFiniteNumber(style) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setPedGravity = function(thePlayer, gravity)
        if client ~= thePlayer then return false end
        if not isFiniteNumber(gravity) then return false end
        return true
    end,
    setPedStat = function(thePlayer, stat, value, ...)
        if client ~= thePlayer then return false end
        if not isFiniteNumber(stat) then return false end
        if not isFiniteNumber(value) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setPedWalkingStyle = function(thePlayer, styleId, ...)
        if client ~= thePlayer then return false end
        if not isFiniteNumber(styleId) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,

    setPedWearingJetpack = function(thePlayer, toggle, ...)
        if client ~= thePlayer then return false end
        if type(toggle) ~= "boolean" then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setVehicleColor = function(theVehicle, ...)
        if not theVehicle or getPedOccupiedVehicle(client) ~= theVehicle then return false end
        local count = select("#", ...)
        if count ~= 3 and count ~= 4 and count ~= 6 and count ~= 9 and count ~= 12 then return false end
        for i = 1, count do
            local color = select(i, ...)
            if not isFiniteNumber(color) or color < 0 or color > 255 then return false end
        end
        return true
    end,
    setVehicleHeadLightColor = function(theVehicle, r, g, b, ...)
        if not theVehicle or getPedOccupiedVehicle(client) ~= theVehicle then return false end
        if not isIntegerInRange(r, 0, 255) or not isIntegerInRange(g, 0, 255) or not isIntegerInRange(b, 0, 255) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setVehicleOverrideLights = function(theVehicle, value, ...)
        if not theVehicle or getPedOccupiedVehicle(client) ~= theVehicle then return false end
        if not isIntegerInRange(value, 0, 2) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    setVehiclePaintjob = function(theVehicle, value, ...)
        if not theVehicle or getPedOccupiedVehicle(client) ~= theVehicle then return false end
        if not isIntegerInRange(value, 0, 3) then return false end
        if (select("#", ...) > 0) then return false end
        return true
    end,
    warpMeIntoVehicle = function(theVehicle)
        if not isElement(theVehicle) then return false end
        if getElementType(theVehicle) ~= "vehicle" then return false end
        return true
    end
}

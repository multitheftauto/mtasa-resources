--[[**********************************
*
*	Multi Theft Auto - Admin Panel
*
*	admin_acl.lua
*
*	Original File by lil_Toady
*
**************************************]]
function aSetupACL()
    outputDebugString("Verifying ACL...")

    local temp = {}
    local node = xmlLoadFile("conf\\ACL.xml")

    if (not node) then
        outputDebugString("Vanilla ACL not found! Please reinstall the admin resource")
        return false
    end
	
	local aclSetRightPermission = hasObjectPermissionTo(getThisResource(), "function.aclSetRight", false)
	if not aclSetRightPermission then
		outputDebugString("WARNING: admin2 needs adding to the Admin group (lacks access to function.aclSetRight) in your ACL, then run '/reloadacl', then restart admin2")
	end

    local acls = 0
    local aclNode = xmlFindChild(node, "acl", acls)
    while (aclNode) do
        local aclName = xmlNodeGetAttribute(aclNode, "name")

        if (aclName) then
            local list = {}
            local rights = 0
            local rightNode = xmlFindChild(aclNode, "right", rights)
            while (rightNode) do
                local rightName = xmlNodeGetAttribute(rightNode, "name")
                local rightAccess = xmlNodeGetAttribute(rightNode, "access") == "true"
                if (rightName) then
                    list[rightName] = rightAccess
                end
                rights = rights + 1
                rightNode = xmlFindChild(aclNode, "right", rights)
            end
            temp[aclName] = list
        end

        acls = acls + 1
        aclNode = xmlFindChild(node, "acl", acls)
    end

    local new = false
    local admins = false
    for i, acl in ipairs(aclList()) do
        local updated = 0

        local list = {}
        for j, right in ipairs(aclListRights(acl)) do
            list[right] = aclGetRight(acl, right)
        end

        local check = temp[aclGetName(acl)] or temp["Default"]
        if string.sub(aclGetName(acl), 1, 8) ~= "autoACL_" then
            for right, access in pairs(check) do
                if (list[right] == nil and aclSetRightPermission) then
                    aclSetRight(acl, right, access)
                    updated = updated + 1
                end
            end
        end

        if (not admins) then
            admins = aclGetRight(acl, "general.adminpanel")
        end

        if (updated > 0) then
            new = true
            outputDebugString("Updated " .. updated .. " entries in ACL '" .. aclGetName(acl) .. "'")
        end
    end

    if (not admins) then
        outputDebugString("No ACL groups are able to use admin panel")
    elseif (not new) then
        outputDebugString("No ACL changes required")
    end

    return true
end

addEventHandler(
    "onDebugMessage",
    root,
    function(message, level, file, line)
        if ((level == 2) and (string.match(message, "Access denied @ '%w+'"))) then
            local func = string.sub(string.match(message, "'%w+'"), 2, -2)
        -- make request here
        end
    end
)

function aclGetAccountGroups(account, ignoreall)
    local acc = getAccountName(account)
    if (not acc) then
        return false
    end
    local res = {}
    acc = "user." .. acc
    local all = "user.*"
    for ig, group in ipairs(aclGroupList()) do
        for io, object in ipairs(aclGroupListObjects(group)) do
            if ((acc == object) or ((not ignoreall) and (all == object))) then
                table.insert(res, aclGroupGetName(group))
                break
            end
        end
    end
    return res
end

function getResourceSettings(resName, bCountOnly)
    local allowedAccess = {["*"] = true, ["#"] = true, ["@"] = true}
    local allowedTypes = {["boolean"] = true, ["number"] = true, ["string"] = true, ["table"] = true}
    local count = 0

    local rawsettings = get(resName .. ".")
    if (not rawsettings) then
        return {}, count
    end
    local settings = {}
    local safeResName = string.gsub(resName, '([^%w])', '%%%1')
    local namePattern = '^' .. safeResName .. '%.(.*)$'

    for rawname, value in pairs(rawsettings) do
        if (allowedTypes[type(value)]) then
            if allowedAccess[string.sub(rawname, 1, 1)] then
                count = count + 1
                local temp = string.gsub(rawname, '^[%*%#%@](.*)', '%1')
                local name = string.gsub(temp, namePattern, '%1')
                local bIsDefault = (temp == name)
                if (not settings[name]) then
                    settings[name] = {}
                end
                if bIsDefault then
                    settings[name].default = value
                else
                    settings[name].current = value
                end
            end
        end
    end

    if (bCountOnly) then
        return {}, count
    end

    local tableOut = {}
    for name, value in pairs(settings) do
        if (value.default ~= nil) then
            tableOut[name] = {}
            tableOut[name].default = value.default
            tableOut[name].current = value.current
            if value.current == nil then
                tableOut[name].current = value.default
            end
            tableOut[name].friendlyname = get(resName .. "." .. name .. ".friendlyname")
            tableOut[name].group = get(resName .. "." .. name .. ".group")
            tableOut[name].accept = get(resName .. "." .. name .. ".accept")
            tableOut[name].examples = get(resName .. "." .. name .. ".examples")
            tableOut[name].desc = get(resName .. "." .. name .. ".desc")
        end
    end
    return tableOut, count
end

local aACLFunctions = {
    [ACL_GROUPS] = function(action, name)
        if (action == ACL_ADD) then
            if (name and type(name) == "string") then
                if (aclCreateGroup(name)) then
                    messageBox(client, "Successfully created group '" .. name .. "'", MB_INFO)
                else
                    messageBox(client, "Failed to create group '" .. name .. "'", MB_INFO)
                end
            end
            messageBox(client, "Invalid group name", MB_INFO)
        elseif (action == ACL_REMOVE) then
            if (name and type(name) == "string") then
                if (aclDestroyGroup(name)) then
                    messageBox(client, "Successfully removed group '" .. name .. "'", MB_INFO)
                else
                    messageBox(client, "Failed to remove group '" .. name .. "'", MB_INFO)
                end
            end
            messageBox(client, "Invalid group name", MB_INFO)
        end
        local data = {}
        for id, group in ipairs(aclGroupList()) do
            table.insert(data, aclGroupGetName(group))
        end
        triggerClientEvent(client, EVENT_ACL, client, ACL_GROUPS, data)
    end,
    [ACL_USERS] = function(action,group,object)
        if (action == ACL_GET) then
            local data = {}
            for _,obj in ipairs(aclGroupListObjects(aclGetGroup(group))) do
                if (obj:sub(1,5) == 'user.') then
                    table.insert(data, obj)
                end
            end

            triggerClientEvent(client, EVENT_ACL, client, ACL_USERS, group, data)
        elseif (action == ACL_REMOVE) then
            if (aclGroupRemoveObject(aclGetGroup(group), object)) then
                messageBox(client, "Successfully removed user '"..object:gsub('user.','').."' from the '"..group.."' ACL group", MB_INFO)
            else
                messageBox(client, "Failed to remove user '"..object:gsub('user.','').."' from the '"..group.."' ACL group", MB_INFO)
            end
        elseif (action == ACL_ADD) then
            if (aclGroupAddObject(aclGetGroup(group), 'user.'..object)) then
                messageBox(client, "Successfully added user '"..object:gsub('user.','').."' to the '"..group.."' ACL group", MB_INFO)
            else
                messageBox(client, "Failed to add user '"..object:gsub('user.','').."' to the '"..group.."' ACL group", MB_INFO)
            end
        end
    end,
    [ACL_RESOURCES] = function(action,group,object)
        if (action == ACL_GET) then
            local data = {}
            for _,obj in ipairs(aclGroupListObjects(aclGetGroup(group))) do
                if (obj:sub(1,9) == 'resource.') then
                    table.insert(data, obj)
                end
            end

            triggerClientEvent(client, EVENT_ACL, client, ACL_RESOURCES, group, data)
        elseif (action == ACL_REMOVE) then
            if (aclGroupRemoveObject(aclGetGroup(group), object)) then
                messageBox(client, "Successfully removed resource '"..object:gsub('resource.','').."' from the '"..group.."' ACL group", MB_INFO)
            else
                messageBox(client, "Failed to remove resource '"..object:gsub('resource.','').."' from the '"..group.."' ACL group", MB_INFO)
            end
        elseif (action == ACL_ADD) then
            if (aclGroupAddObject(aclGetGroup(group), 'resource.'..object)) then
                messageBox(client, "Successfully added resource '"..object:gsub('resource.','').."' to the '"..group.."' ACL group", MB_INFO)
            else
                messageBox(client, "Failed to add resource '"..object:gsub('resource.','').."' to the '"..group.."' ACL group", MB_INFO)
            end
        end
    end,
    [ACL_ACL] = function(action, group, aclName, right, access)
        local aclGroup = type(group) == "string" and aclGetGroup(group)
        if (not aclGroup) then
            return
        end
        if (action == ACL_ADD or action == ACL_REMOVE) then
            if (type(aclName) ~= "string" or type(right) ~= "string" or
                not right:match("^%a+%..+$") or
                (action == ACL_ADD and type(access) ~= "boolean")) then
                messageBox(client, "Invalid ACL right", MB_ERROR)
                return
            end
            local acl = aclGet(aclName)
            local attached = false
            for _, groupACL in ipairs(aclGroupListACL(aclGroup)) do
                if (groupACL == acl) then
                    attached = true
                    break
                end
            end
            if (not attached) then
                messageBox(client, "ACL does not belong to the selected group", MB_ERROR)
                return
            end
            local success
            if (action == ACL_REMOVE) then
                success = aclRemoveRight(acl, right)
            else
                success = aclSetRight(acl, right, access)
            end
            if (not success) then
                messageBox(client, "Failed to update right '" .. right .. "'", MB_ERROR)
            elseif (not aclSave()) then
                messageBox(client, "Right updated, but failed to save ACL changes", MB_ERROR)
            end
        elseif (action ~= ACL_GET) then
            return
        end
        local data = {}
        for id, acl in ipairs(aclGroupListACL(aclGetGroup(group))) do
            local storage = {}
            for i, rightName in ipairs(aclListRights(acl)) do
                storage[rightName] = aclGetRight(acl, rightName)
            end
            data[aclGetName(acl)] = storage
        end
        triggerClientEvent(client, EVENT_ACL, client, ACL_ACL, group, data)
    end
}

addEvent(EVENT_ACL, true)
addEventHandler(EVENT_ACL, root,
    function(action, ...)
        if not client or client ~= source or not aACLFunctions[action] then return end
        if not hasObjectPermissionTo( client, "general.tab_acl", false ) then
            outputServerLog( ( "[ADMIN SECURITY]: Player %s [%s %s] attempted to tamper with server ACL without proper rights" ):format( client.name, client.ip, client.serial ) )
            return
        end
        local operation, group, object = ...
        if action == ACL_GROUPS then
            if operation ~= nil and operation ~= ACL_GET and operation ~= ACL_ADD and operation ~= ACL_REMOVE then return end
            if (operation == ACL_ADD or operation == ACL_REMOVE) and (type(group) ~= "string" or group == "") then return end
        else
            if type(group) ~= "string" or not aclGetGroup(group) then return end
            if operation ~= ACL_GET and operation ~= ACL_ADD and operation ~= ACL_REMOVE then return end
            if operation ~= ACL_GET and (type(object) ~= "string" or object == "") then return end
            if operation == ACL_REMOVE then
                if action == ACL_USERS and not object:match("^user%..+") then return end
                if action == ACL_RESOURCES and not object:match("^resource%..+") then return end
            end
        end
        aACLFunctions[action](...)
    end
)

function moo()
    local mdata = ""
    local mdata2 = ""
    if (action == "password") then
        action = nil
        if (not arg[1]) then
            outputChatBox("Error - Password missing.", client, 255, 0, 0)
        elseif (not arg[2]) then
            outputChatBox("Error - New password missing.", client, 255, 0, 0)
        elseif (not arg[3]) then
            outputChatBox("Error - Confirm password.", client, 255, 0, 0)
        elseif (tostring(arg[2]) ~= tostring(arg[3])) then
            outputChatBox("Error - Passwords do not match.", client, 255, 0, 0)
        else
            local account = getAccount(getPlayerUserName(client), tostring(arg[1]))
            if (account) then
                action = "password"
                setAccountPassword(account, arg[2])
                mdata = arg[2]
            else
                outputChatBox("Error - Invalid password.", client, 255, 0, 0)
            end
        end
    elseif (action == "sync") then
        local type = arg[1]
        local tableOut = {}
        if (type == "aclgroups") then
            tableOut["groups"] = {}
            for id, group in ipairs(aclGroupList()) do
                table.insert(tableOut["groups"], aclGroupGetName(group))
            end
            tableOut["acl"] = {}
            for id, acl in ipairs(aclList()) do
                table.insert(tableOut["acl"], aclGetName(acl))
            end
        elseif (type == "aclobjects") then
            local group = aclGetGroup(tostring(arg[2]))
            if (group) then
                tableOut["name"] = arg[2]
                tableOut["objects"] = aclGroupListObjects(group)
                tableOut["acl"] = {}
                for id, acl in ipairs(aclGroupListACL(group)) do
                    table.insert(tableOut["acl"], aclGetName(acl))
                end
            end
        elseif (type == "aclrights") then
            local acl = aclGet(tostring(arg[2]))
            if (acl) then
                tableOut["name"] = arg[2]
                tableOut["rights"] = {}
                for id, name in ipairs(aclListRights(acl)) do
                    tableOut["rights"][name] = aclGetRight(acl, name)
                end
            end
        end
        triggerClientEvent(client, "aAdminACL", root, type, tableOut)
    elseif (action == "aclcreate") then
        local name = arg[2]
        if ((name) and (string.len(name) >= 1)) then
            if (arg[1] == "group") then
                mdata = "Group " .. name
                if (not aclCreateGroup(name)) then
                    action = nil
                end
            elseif (arg[1] == "acl") then
                mdata = "ACL " .. name
                if (not aclCreate(name)) then
                    action = nil
                end
            end
            triggerEvent("aAdmin", client, "sync", "aclgroups")
        else
            outputChatBox("Error - Invalid " .. arg[1] .. " name", client, 255, 0, 0)
        end
    elseif (action == "acldestroy") then
        local name = arg[2]
        if (arg[1] == "group") then
            if (aclGetGroup(name)) then
                mdata = "Group " .. name
                aclDestroyGroup(aclGetGroup(name))
            else
                action = nil
            end
        elseif (arg[1] == "acl") then
            if (aclGet(name)) then
                mdata = "ACL " .. name
                aclDestroy(aclGet(name))
            else
                action = nil
            end
        end
        triggerEvent("aAdmin", client, "sync", "aclgroups")
    elseif (action == "acladd") then
        if (arg[3]) then
            action = action
            mdata = "Group '" .. arg[2] .. "'"
            if (arg[1] == "object") then
                local group = aclGetGroup(arg[2])
                local object = arg[3]
                if (not aclGroupAddObject(group, object)) then
                    action = nil
                    outputChatBox(
                        "Error adding object '" .. tostring(object) .. "' to group '" .. tostring(arg[2]) .. "'",
                        client,
                        255,
                        0,
                        0
                    )
                else
                    mdata2 = "Object '" .. arg[3] .. "'"
                    triggerEvent("aAdmin", client, "sync", "aclobjects", arg[2])
                end
            elseif (arg[1] == "acl") then
                local group = aclGetGroup(arg[2])
                local acl = aclGet(arg[3])
                if (not aclGroupAddACL(group, acl)) then
                    action = nil
                    outputChatBox(
                        "Error adding ACL '" .. tostring(arg[3]) .. "' to group '" .. tostring(arg[2]) .. "'",
                        client,
                        255,
                        0,
                        0
                    )
                else
                    mdata2 = "ACL '" .. arg[3] .. "'"
                    triggerEvent("aAdmin", client, "sync", "aclobjects", arg[2])
                end
            elseif (arg[1] == "right") then
                local acl = aclGet(arg[2])
                local right = arg[3]
            end
        else
            action = nil
        end
    elseif (action == "aclremove") then
        --action = nil
        if (arg[3]) then
            action = action
            mdata = "Group '" .. arg[2] .. "'"
            if (arg[1] == "object") then
                local group = aclGetGroup(arg[2])
                local object = arg[3]
                if (not aclGroupRemoveObject(group, object)) then
                    action = nil
                    outputChatBox(
                        "Error - object '" ..
                            tostring(object) .. "' does not exist in group '" .. tostring(arg[2]) .. "'",
                        client,
                        255,
                        0,
                        0
                    )
                else
                    mdata2 = "Object '" .. arg[3] .. "'"
                    triggerEvent("aAdmin", client, "sync", "aclobjects", arg[2])
                end
            elseif (arg[1] == "acl") then
                local group = aclGetGroup(arg[2])
                local acl = aclGet(arg[3])
                if (not aclGroupRemoveACL(group, acl)) then
                    action = nil
                    outputChatBox(
                        "Error - ACL '" .. tostring(arg[3]) .. "' does not exist in group '" .. tostring(arg[2]) .. "'",
                        client,
                        255,
                        0,
                        0
                    )
                else
                    mdata2 = "ACL '" .. arg[3] .. "'"
                    triggerEvent("aAdmin", client, "sync", "aclobjects", arg[2])
                end
            elseif (arg[1] == "right") then
                local acl = aclGet(arg[2])
                local right = arg[3]
                if (not aclRemoveRight(acl, right)) then
                    action = nil
                    outputChatBox(
                        "Error - right '" .. tostring(arg[3]) .. "' does not exist in ACL '" .. tostring(arg[2]) .. "'",
                        client,
                        255,
                        0,
                        0
                    )
                else
                    mdata = "ACL '" .. arg[2] .. "'"
                    mdata2 = "Right '" .. arg[3] .. "'"
                    triggerEvent("aAdmin", client, "sync", "aclrights", arg[2])
                end
            end
        else
            action = nil
        end
    end
    if (action ~= nil) then
        aAction("admin", action, client, false, mdata, mdata2)
    end
end

addEvent("aAdmin", true)
addEventHandler("aAdmin", root,
    function(action, oldPassword, newPassword, confirmPassword)
        if client and client == source then
            if (action ~= "password") then
                return
            end
            if (type(oldPassword) ~= "string" or type(newPassword) ~= "string" or type(confirmPassword) ~= "string") then
                return
            end
            if (oldPassword == "") then
                outputChatBox("Error - Password missing.", client, 255, 0, 0)
                return
            elseif (newPassword == "") then
                outputChatBox("Error - New password missing.", client, 255, 0, 0)
                return
            elseif (newPassword ~= confirmPassword) then
                outputChatBox("Error - Passwords do not match.", client, 255, 0, 0)
                return
            elseif (string.len(newPassword) < 4) then
                outputChatBox("Error - The new password must be at least 4 characters long", client, 255, 0, 0)
                return
            end
            local account = getPlayerAccount(client)
            if (not account or isGuestAccount(account)) then
                outputChatBox("Error - You must be logged into an account.", client, 255, 0, 0)
                return
            end
            local accountName = getAccountName(account)
            if (not accountName or not getAccount(accountName, oldPassword)) then
                outputChatBox("Error - Invalid password.", client, 255, 0, 0)
                return
            end
            if (not setAccountPassword(account, newPassword)) then
                outputChatBox("Error - Failed to change password.", client, 255, 0, 0)
                return
            end
            outputChatBox("Password changed successfully.", client, 0, 255, 0)
        end
    end
)

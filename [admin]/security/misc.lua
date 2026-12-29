-- https://wiki.multitheftauto.com/wiki/OnSettingChange
-- gets triggered when a resource setting has been changed
local function settingValueToString(settingValue)
	if (settingValue == nil) then
		return "nil"
	end

	local parsedValue = fromJSON(settingValue)

	if (parsedValue == nil) then
		return tostring(settingValue)
	end

	if (type(parsedValue) == "table") then
		return toJSON(parsedValue)
	end

	return tostring(parsedValue)
end

function resourceSettingChanged(strSetting, strOldValue, strNewValue)
	logAction("Setting \""..strSetting.."\" has been changed from \""..settingValueToString(strOldValue).."\" to \""..settingValueToString(strNewValue).."\"");
end
addEventHandler("onSettingChange", root, resourceSettingChanged);

-- https://wiki.multitheftauto.com/wiki/OnAccountDataChange
-- gets triggered when account has been changed
function accountDataChanged(uAccount, strKey, strValue)
	logAction("Data \""..strKey.."\" of account \""..getAccountName(uAccount).."\" has been changed to \""..strValue.."\"");
end
addEventHandler("onAccountDataChange", root, accountDataChanged);

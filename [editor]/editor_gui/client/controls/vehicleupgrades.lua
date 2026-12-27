local compatibleUpgrades = GUIState.vehicles

editingControl.register("vehicleupgrades", {
	default = {
		x = 0,
		y = 0,
		width=240,
		height=320,
		buttonHeight=20,
		buttonWidth=100,
		relative = false,
		value = {},
	},
	constructor = function( self, info )
		local vehicleID
		local IDnumber = tonumber(info.vehicle)
		if IDnumber then
			vehicleID = IDnumber
		elseif isElement(info.vehicle) and getElementType(info.vehicle) == "vehicle" then
			vehicleID = getElementModel(info.vehicle)
		else
			error("Vehicle ID or vehicle element expected in 'vehicle' parameter, got '"..tostring(info.vehicle).."'.",2)
		end

		self.selectedUpgrades = {}

		local gridlistHeight = info.height - info.buttonHeight

		self.GUI.list = guiCreateGridList(info.x, info.y, info.width, gridlistHeight, info.relative, info.parent)
		guiGridListSetSortingEnabled(self.GUI.list, false)
		guiGridListSetSelectionMode(self.GUI.list, 0)
		guiGridListAddColumn(self.GUI.list, "Upgrade",  .4)
		guiGridListAddColumn(self.GUI.list, "Installed?", .2)

		self:addCompatibleUpgrades(vehicleID)
		self:setValue(info.value)

		--add a handler to update the caption when the selected item changes
		self:addHandler("onClientGUIClick", self.GUI.list, self.changeCaptionOnClick)
		self:addHandler("onClientGUIDoubleClick", self.GUI.list, self.toggleUpgrade)

		self.GUI.button = guiCreateButton(info.x, info.y + gridlistHeight, info.buttonWidth, info.buttonHeight, "Add", info.relative, info.parent)
		self:addHandler("onClientGUIClick", self.GUI.button, self.toggleUpgrade)

		return self
	end,
	addCompatibleUpgrades = function ( self, vehicleID  )
		guiGridListClear(self.GUI.list)
		self.currentModel = vehicleID

		--populate list with compatible upgrades
		self.upgradeItemRows = {}
		if compatibleUpgrades[vehicleID] then
			for upgradeSlot=0,16 do
				local compatList = compatibleUpgrades[vehicleID][upgradeSlot]
				if compatList then
					guiGridListSetItemText(self.GUI.list, guiGridListAddRow(self.GUI.list), 1,
					                       getVehicleUpgradeSlotName(upgradeSlot), true, false) --!
					for i, upgradeID in ipairs(compatList) do
						local itemRow = guiGridListAddRow(self.GUI.list)
						self.upgradeItemRows[upgradeID] = itemRow
						guiGridListSetItemText(self.GUI.list, itemRow, 1, getVehicleUpgradeName(upgradeID), false, true)
						guiGridListSetItemData(self.GUI.list, itemRow, 1, tostring(upgradeID))
						guiGridListSetItemText(self.GUI.list, itemRow, 2, " ", false, false)
					end
				end
			end
		end

		self.selectedUpgrades = {}

		guiGridListSetSelectedItem(self.GUI.list, 1, 1)
		guiGridListSetSelectedItem(self.GUI.list, -1, -1)
	end,
	getCurrentModel = function ( self )
		return self.currentModel
	end,
	setValue = function( self, ... )
		local arg = {...}

		--get the list
		local newSelectedUpgrades
		if type(arg[1]) == "number" then
			newSelectedUpgrades = arg
		elseif type(arg[1]) == "table" then
			newSelectedUpgrades = arg[1]
		elseif type(arg[1]) == "string" then
			local upgrades = split(arg[1], string.byte(','))
			for i, upgradeID in ipairs(upgrades) do
				upgrades[i] = tonumber(upgradeID)
			end
			newSelectedUpgrades = upgrades
		else
			error("Upgrade ID list, table or comma-separated string expected.",2)
		end

		--remove current selection marks
		for i, upgradeID in ipairs(self.selectedUpgrades) do
			guiGridListSetItemText(self.GUI.list, self.upgradeItemRows[upgradeID], 2, "", false, false)
		end

		self.selectedUpgrades = {}

		--only take last upgrade of the same slot
		local upgradeOnSlot = {}
		for i, selectedUpgrade in ipairs(newSelectedUpgrades) do
			local slotName = getVehicleUpgradeSlotName( selectedUpgrade )
			upgradeOnSlot[slotName] = selectedUpgrade
		end

		--add them to list and update selection marks
		for k, upgradeID in pairs(upgradeOnSlot) do
			table.insert(self.selectedUpgrades, upgradeID)
			guiGridListSetItemText(self.GUI.list, self.upgradeItemRows[upgradeID], 2, "X", false, false)
		end

		---[[!w
		guiGridListSetSelectedItem( self.GUI.list, 1, 1 )
		guiGridListSetSelectedItem( self.GUI.list, -1, -1 )
		---]]

		self:callChangeHandlers()

		return true
	end,
	getValue = function( self )
		return {unpack(self.selectedUpgrades)}
	end,
	changeCaptionOnClick = function( self )
		local selectedItem = guiGridListGetSelectedItem( self.GUI.list )
		if not selectedItem then return end

		local upgradeID = tonumber(guiGridListGetItemData( self.GUI.list, selectedItem, 1 ))
		if not upgradeID then return end

		local buttonCaption
		if GUIState.findKey(self.selectedUpgrades, upgradeID) then
			buttonCaption = "Remove"
		else
			buttonCaption = "Add"
		end
		guiSetText(self.GUI.button, buttonCaption)
	end,
	toggleUpgrade = function( self )
		local selectedItem = guiGridListGetSelectedItem( self.GUI.list )
		if not selectedItem then return end

		local upgradeID = tonumber(guiGridListGetItemData( self.GUI.list, selectedItem, 1 ))
		if not upgradeID then return end

		local buttonCaption
		local pos = GUIState.findKey(self.selectedUpgrades, upgradeID)
		if pos then
			table.remove(self.selectedUpgrades, pos)
			guiGridListSetItemText(self.GUI.list, self.upgradeItemRows[upgradeID], 2, " ", false, false)
			buttonCaption = "Add"
		else
			--remove the currently selected upgrade for the same slot
			local slotName = getVehicleUpgradeSlotName(upgradeID)
			for i, selectedUpgrade in ipairs(self.selectedUpgrades) do
				if getVehicleUpgradeSlotName(selectedUpgrade) == slotName then
					guiGridListSetItemText(self.GUI.list, self.upgradeItemRows[selectedUpgrade], 2, " ", false, false)
					table.remove(self.selectedUpgrades, i)
					break
				end
			end

			table.insert(self.selectedUpgrades, upgradeID)
			guiGridListSetItemText(self.GUI.list, self.upgradeItemRows[upgradeID], 2, "X", false, false)
			buttonCaption = "Remove"
		end

		---[[!w
		guiGridListSetSelectedItem( self.GUI.list, selectedItem, 2 )
		guiGridListSetSelectedItem( self.GUI.list, selectedItem, 1 )
		---]]
		guiSetText(self.GUI.button, buttonCaption)

		self:callChangeHandlers()
	end,
})

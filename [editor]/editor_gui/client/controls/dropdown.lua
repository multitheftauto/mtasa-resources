local dropdownTypes = {
	markerType   = {"arrow","checkpoint","corona","cylinder","ring"},
	colshapeType = {"colcircle","coltube","colsquare","colcube"},
}

local weaponDropDownTypes = {
	weaponID = {"[1] Brassknuckle","[2] Golfclub","[3] Nightstick","[4] Knife","[5] Bat","[6] Shovel","[7] Poolstick","[8] Katana","[9] Chainsaw","[10] Dildo 1","[11] Dildo 2","[12] Vibrator 1","[13] Vibrator 2","[14] Flower","[15] Cane","[16] Grenade","[17] Teargas","[18] Molotov","[22] Colt 45","[23] Silenced","[24] Deagle","[25] Shotgun","[26] Sawed-off","[27] Combat Shotgun","[28] Uzi","[29] MP5","[30] AK-47","[31] M4","[32] Tec-9","[33] Rifle","[34] Sniper","[35] Rocket Launcher","[36] Rocket Launcher HS","[37] Flamethrower","[38] Minigun","[39] Satchel","[40] Satchel Detonator","[41] Spraycan","[42] Fire Extinguisher","[43] Camera","[44] Nightvision goggles","[45] Infrared goggles","[46] Parachute"},
	pickupType = {"Health","Armor","[1] Brassknuckle","[2] Golfclub","[3] Nightstick","[4] Knife","[5] Bat","[6] Shovel","[7] Poolstick","[8] Katana","[9] Chainsaw","[10] Dildo 1","[11] Dildo 2","[12] Vibrator 1","[13] Vibrator 2","[14] Flower","[15] Cane","[16] Grenade","[17] Teargas","[18] Molotov","[22] Colt 45","[23] Silenced","[24] Deagle","[25] Shotgun","[26] Sawed-off","[27] Combat Shotgun","[28] Uzi","[29] MP5","[30] AK-47","[31] M4","[32] Tec-9","[33] Rifle","[34] Sniper","[35] Rocket Launcher","[36] Rocket Launcher HS","[37] Flamethrower","[38] Minigun","[39] Satchel","[40] Satchel Detonator","[41] Spraycan","[42] Fire Extinguisher","[43] Camera","[44] Nightvision goggles","[45] Infrared goggles","[46] Parachute"},
}

local nameToID = {
	["Health"] = "health",
	["Armor"] = "armor",
	["[1] Brassknuckle"] = 1,
	["[2] Golfclub"] = 2,
	["[3] Nightstick"] = 3,
	["[4] Knife"] = 4,
	["[5] Bat"] = 5,
	["[6] Shovel"] = 6,
	["[7] Poolstick"] = 7,
	["[8] Katana"] = 8,
	["[9] Chainsaw"] = 9,
	["[10] Dildo 1"] = 10,
	["[11] Dildo 2"] = 11,
	["[12] Vibrator 1"] = 12,
	["[13] Vibrator 2"] = 13,
	["[14] Flower"] = 14,
	["[15] Cane"] = 15,
	["[16] Grenade"] = 16,
	["[17] Teargas"] = 17,
	["[18] Molotov"] = 18,
	["[22] Colt 45"] = 22,
	["[23] Silenced"] = 23,
	["[24] Deagle"] = 24,
	["[25] Shotgun"] = 25,
	["[26] Sawed-off"] = 26,
	["[27] Combat Shotgun"] = 27,
	["[28] Uzi"] = 28,
	["[29] MP5"] = 29,
	["[30] AK-47"] = 30,
	["[31] M4"] = 31,
	["[32] Tec-9"] = 32,
	["[33] Rifle"] = 33,
	["[34] Sniper"] = 34,
	["[35] Rocket Launcher"] = 35,
	["[36] Rocket Launcher HS"] = 36,
	["[37] Flamethrower"] = 37,
	["[38] Minigun"] = 38,
	["[39] Satchel"] = 39,
	["[40] Satchel Detonator"] = 40,
	["[41] Spraycan"] = 41,
	["[42] Fire Extinguisher"] = 42,
	["[43] Camera"] = 43,
	["[44] Nightvision goggles"] = 44,
	["[45] Infrared goggles"] = 45,
	["[46] Parachute"] = 46
}

editingControl.register("dropdown", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 23,
		labelLeftPadding = 10,
		labelTopPadding = 1,
		relative = false,
		visibleOptions = 3,
		enabled = true,
	},
	constructor = function ( self, info )
		if dropdownTypes[info.type] then
			info.rows = dropdownTypes[info.type]
		elseif weaponDropDownTypes[info.type] then
			info.rows = weaponDropDownTypes[info.type]
			self.weaponType = true
		else
			local rowsParameterDatatype = type(info.rows)
			if rowsParameterDatatype ~= "table" then
				error("Options table expected in 'rows' parameter, got "..rowsParameterDatatype..".", 2)
			elseif #info.rows < 1 then
				error("At least one string is necessary in 'rows' parameter.", 2)
			end
		end

		self.GUI.gridlist = guiCreateGridList ( info.x, info.y, info.width, info.height, info.relative, info.parent )

		guiGridListSetScrollBars ( self.GUI.gridlist, false, false )
		guiGridListAddColumn ( self.GUI.gridlist, " ", 0.85 )

		local screenX, screenY = guiGetScreenSize()
		self.GUI.label = guiCreateLabel ( info.labelLeftPadding, info.labelTopPadding, screenX, 16, "", false, self.GUI.gridlist )

		guiGridListSetSortingEnabled ( self.GUI.gridlist, false )
		guiGridListSetSelectionMode ( self.GUI.gridlist, 2 )

		--create a button as a hitbox instead of the header, make it invisible.
		self.GUI.button = guiCreateButton ( 0, 0, 1, 1, "", true, self.GUI.gridlist )
		guiSetAlpha ( self.GUI.button, 0 )

		self.width = info.width
		self.height = info.height
		self.relative = info.relative
		self.dropWidth = info.dropWidth or info.width
		self.dropHeight = info.dropHeight or info.height * (math.min(info.visibleOptions, #info.rows) + .5)
		self.isOpen = false

		self.enabled = info.enabled
		if self.enabled then
			self:addHandler ( "onClientGUIClick", root, self.dropdownClick, true )
		else
			self.enabled = true
			self:disable()
		end

		self.rows = info.rows

		for k, rowtext in ipairs(self.rows) do
			guiGridListSetItemText ( self.GUI.gridlist, guiGridListAddRow ( self.GUI.gridlist ), 1, rowtext, false, false )
		end

		self.row = info.rows.initial or info.value
		if (self.weaponType) then
			self.row = GUIState.findKey ( nameToID, self.row )
		end
		if type(self.row) == "string" then
			self.row = self:getRowsFromName(self.row)[1]
		end
		self.row = self.row or 1

		guiGridListSetSelectedItem ( self.GUI.gridlist, self.row-1, 1 )
		local rowText = guiGridListGetItemText ( self.GUI.gridlist, self.row-1, 1 )
		guiSetText ( self.GUI.label, rowText )

		return self
	end,
	setValue = function( self, value, index, internal )
		local row
		if type(value) == "number" then
			row = math.abs(math.floor(value))
			if row == 0 or row > #(self.rows) then
				return false
			end
		elseif type(value) == "string" then
			row = self:getRowsFromName(value)[index or 1]
			if not row then
				return false
			end
		end
		self.row = row
		local selectedText = guiGridListGetItemText ( self.GUI.gridlist, row-1, 1 )
		if selectedText then
			guiSetText ( self.GUI.label, selectedText )
		end
		guiBringToFront ( self.GUI.button )

		self:callChangeHandlers()

		return true
	end,
	getValue = function( self )
		if (self.weaponType) then
			return nameToID[self.rows[self.row]]
		end
		return self.rows[self.row] or false
	end,
	getRow = function( self )
		return self.row
	end,
	getRowName = function( self, row )
		return self.rows[row] or false
	end,
	getRows = function( self )
		local rowsCopy = {}
		for i, rowtext in ipairs(self.rows) do
			rowsCopy[i] = rowtext
		end
		return rowsCopy
	end,
	getRowsFromName = function( self, name )
		local rowsFromName = {}
		for i, rowtext in ipairs(self.rows) do
			if rowtext == name then
				table.insert(rowsFromName,i)
			end
		end
		return rowsFromName
	end,
	dropdownClick = function ( self, passedSource )
		local clicked = source
		if type(passedSource) ~= "string" then clicked = passedSource end
		if clicked == self.GUI.gridlist or clicked == self.GUI.button then
			if self.isOpen == false then
				self.isOpen = true

				guiSetSize ( self.GUI.gridlist, self.dropWidth, self.dropHeight, self.relative )

				guiBringToFront ( self.GUI.button )
				local screenX = guiGetScreenSize()
				guiSetSize ( self.GUI.button, screenX, 23, false )
				guiSetAlpha ( self.GUI.button, 0 )

				triggerEvent ( "onClientDropDownOpen", self.GUI.gridlist )
			else
				local cellrow = guiGridListGetSelectedItem ( self.GUI.gridlist )
				self.isOpen = false

				guiSetSize ( self.GUI.gridlist, self.width, self.height, self.relative )

				guiBringToFront ( self.GUI.button )

				if cellrow ~= -1 then
					self:setValue(cellrow+1)
				else
					--ensure one is selected
					guiGridListSetSelectedItem ( self.GUI.gridlist, self.row-1, 1 )
					self:callChangeHandlers()
				end

				triggerEvent ( "onClientDropDownSelect", self.GUI.gridlist, cellrow )
			end
		else
			if clicked ~= root then
				local height = self.height
				local width = self.width

				guiSetSize ( self.GUI.gridlist, width, height, self.relative )
				self.isOpen = false
				guiGridListSetSelectedItem ( self.GUI.gridlist, self.row-1, 1 )
			end
		end
	end,
	enable = function ( self )
		if not self.enabled then
			self:addHandler ( "onClientGUIClick", root, self.dropdownClick, true )
			self.enabled = true
			guiLabelSetColor(self.GUI.label,255,255,255,255)
			return true
		else
			return false
		end
	end,
	disable = function ( self )
		if self.enabled then
			self:removeHandler()
			self.enabled = false
			guiLabelSetColor(self.GUI.label,112,112,112,255)
			return true
		else
			return false
		end
	end,
	isEnabled = function ( self )
		return self.enabled
	end,
	setSize = function ( self, width, height, dropWidth, dropHeight, relative )
		self.width = width
		self.height = height
		self.relative = relative
		self.dropWidth = dropWidth or width
		self.dropHeight = dropHeight or self.dropHeight
		if ( self.isOpen ) then
			guiSetSize ( self.GUI.gridlist, self.dropWidth, self.dropHeight, self.relative )
		else
			guiSetSize ( self.GUI.gridlist, self.width, self.height, self.relative )
		end
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.GUI.gridlist) )
		self:dropdownClick(self.GUI.gridlist)
	end,
})

editingControl.register("selection", {
	default = editingControl.dropdown.default,
	constructor = function( self, info )
		if info.validvalues then
			info.rows = info.validvalues
		else
			info.rows = {}
		end
		self.children.dropdown = editingControl.dropdown:create( info )
		self.children.dropdown:addChangeHandler(function() self:callChangeHandlers() end)
		return self
	end,
	setValue = function ( self, value )
		self.children.dropdown:setValue ( value )
	end,
	getValue = function( self )
		return self.children.dropdown:getValue()
	end,
	focus = function(self)
		self.children.dropdown:focus()
	end,
})

for name in pairs(dropdownTypes) do
	editingControl.shortcut(name, editingControl.dropdown)
end
for name in pairs(weaponDropDownTypes) do
	editingControl.shortcut(name, editingControl.dropdown)
end

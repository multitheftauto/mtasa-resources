local dropdownTypes = {
	markerType   = {"arrow","checkpoint","corona","cylinder","ring"},
	colshapeType = {"colcircle","coltube","colsquare","colcube"},
}

local weapons = {
	"[1] Brassknuckle", "[2] Golfclub", "[3] Nightstick", "[4] Knife",
	"[5] Bat", "[6] Shovel", "[7] Poolstick", "[8] Katana",
	"[9] Chainsaw", "[10] Dildo 1", "[11] Dildo 2", "[12] Vibrator 1",
	"[13] Vibrator 2", "[14] Flower", "[15] Cane", "[16] Grenade",
	"[17] Teargas", "[18] Molotov", "[22] Colt 45", "[23] Silenced",
	"[24] Deagle", "[25] Shotgun", "[26] Sawed-off", "[27] Combat Shotgun",
	"[28] Uzi", "[29] MP5", "[30] AK-47", "[31] M4",
	"[32] Tec-9", "[33] Rifle", "[34] Sniper", "[35] Rocket Launcher",
	"[36] Rocket Launcher HS", "[37] Flamethrower", "[38] Minigun", "[39] Satchel",
	"[40] Satchel Detonator", "[41] Spraycan", "[42] Fire Extinguisher", "[43] Camera",
	"[44] Nightvision goggles", "[45] Infrared goggles", "[46] Parachute",
}
local pickups = {"Health", "Armor"}
local ids = {Health = "health", Armor = "armor"}
for _, label in ipairs(weapons) do
	pickups[#pickups + 1] = label
	ids[label] = tonumber(label:match("^%[(%d+)%]"))
end
dropdownTypes.weaponID, dropdownTypes.pickupType = weapons, pickups

local function findRow(self, value, occurrence)
	if self.ids then
		local id = tonumber(value) or value
		for row, label in ipairs(self.rows) do
			if self.ids[label] == id then return row end
		end
	elseif type(value) == "number" then
		local row = math.abs(math.floor(value))
		if self.rows[row] then return row end
	end
	occurrence = occurrence or 1
	for row, label in ipairs(self.rows) do
		if label == value then
			if occurrence == 1 then return row end
			occurrence = occurrence - 1
		end
	end
end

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
		local rows = dropdownTypes[info.type] or info.validvalues or info.rows
		assert(type(rows) == "table" and #rows > 0, "Expected non-empty dropdown rows")
		self.rows = rows
		if rows == weapons or rows == pickups then self.ids = ids end

		self.GUI.gridlist = guiCreateGridList ( info.x, info.y, info.width, info.height, info.relative, info.parent )

		guiGridListSetScrollBars ( self.GUI.gridlist, false, false )
		guiGridListAddColumn ( self.GUI.gridlist, " ", 0.85 )

		self.GUI.label = guiCreateLabel ( info.labelLeftPadding, info.labelTopPadding, GUIState.screenX, 16, "", false, self.GUI.gridlist )

		guiGridListSetSortingEnabled ( self.GUI.gridlist, false )
		guiGridListSetSelectionMode ( self.GUI.gridlist, 2 )

		--create a button as a hitbox instead of the header, make it invisible.
		self.GUI.button = guiCreateButton ( 0, 0, 1, 1, "", true, self.GUI.gridlist )
		guiSetAlpha ( self.GUI.button, 0 )

		self.width = info.width
		self.height = info.height
		self.relative = info.relative
		self.dropWidth = info.dropWidth or info.width
		self.dropHeight = info.dropHeight or info.height * (math.min(info.visibleOptions, #rows) + .5)
		self.isOpen = false

		if info.enabled then self:enable() else self:disable() end
		for _, label in ipairs(rows) do
			guiGridListSetItemText(self.GUI.gridlist, guiGridListAddRow(self.GUI.gridlist), 1, label, false, false)
		end
		self.row = findRow(self, rows.initial or info.value) or 1
		guiGridListSetSelectedItem(self.GUI.gridlist, self.row - 1, 1)
		guiSetText(self.GUI.label, rows[self.row])
		return self
	end,
	selectRow = function(self, row)
		if not row then return false end
		self.row = row
		guiGridListSetSelectedItem(self.GUI.gridlist, row - 1, 1)
		guiSetText(self.GUI.label, self.rows[row])
		guiBringToFront(self.GUI.button)
		self:callChangeHandlers()
		return true
	end,
	setValue = function(self, value, occurrence)
		return self:selectRow(findRow(self, value, occurrence))
	end,
	getValue = function(self)
		local label = self.rows[self.row]
		return self.ids and self.ids[label] or label
	end,
	getRow = function(self)
		return self.row
	end,
	dropdownClick = function(self, button)
		local clicked = type(button) == "string" and source or button
		local grid = self.GUI.gridlist
		if clicked ~= grid and clicked ~= self.GUI.button then
			if self.isOpen and clicked ~= root then
				self.isOpen = false
				guiSetSize(grid, self.width, self.height, self.relative)
				guiGridListSetSelectedItem(grid, self.row - 1, 1)
			end
			return
		end
		self.isOpen = not self.isOpen
		if self.isOpen then
			guiSetSize(grid, self.dropWidth, self.dropHeight, self.relative)
			guiBringToFront(self.GUI.button)
			guiSetSize(self.GUI.button, GUIState.screenX, 23, false)
			triggerEvent("onClientDropDownOpen", grid)
		else
			local row = guiGridListGetSelectedItem(grid)
			guiSetSize(grid, self.width, self.height, self.relative)
			self:selectRow(row == -1 and self.row or row + 1)
			triggerEvent("onClientDropDownSelect", grid, row)
		end
	end,
	enable = function(self)
		if self.enabled then return false end
		self.enabled = true
		self:addHandler("onClientGUIClick", root, self.dropdownClick, true)
		guiLabelSetColor(self.GUI.label, 255, 255, 255)
		return true
	end,
	disable = function(self)
		if self.enabled == false then return false end
		if self.enabled then self:removeHandler() end
		self.enabled = false
		guiLabelSetColor(self.GUI.label, 112, 112, 112)
		return true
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

editingControl.shortcut("selection", editingControl.dropdown)
for name in pairs(dropdownTypes) do
	editingControl.shortcut(name, editingControl.dropdown)
end

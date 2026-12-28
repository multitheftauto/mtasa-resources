local dropdownTypes = {
	markerType   = {"arrow","checkpoint","corona","cylinder","ring"},
	colshapeType = {"colsphere","colcircle","coltube","colrectangle","colcube"},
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

local dropdown = {
	default = {
		x = 0, y = 0, width = 200, height = 23, relative = false,
		labelLeftPadding = 10, labelTopPadding = 1, visibleOptions = 3, enabled = true,
	},
}
editingControl.register("dropdown", dropdown)
editingControl.shortcut("selection", dropdown)
for name in pairs(dropdownTypes) do editingControl.shortcut(name, dropdown) end

local function findRow(self, value, occurrence)
	if not self.ids and type(value) == "number" then
		local row = math.abs(math.floor(value))
		return self.rows[row] and row
	end
	local id = tonumber(value) or value
	occurrence = occurrence or 1
	for row, label in ipairs(self.rows) do
		if self.ids and self.ids[label] == id then return row end
		if label == value then
			if occurrence == 1 then return row end
			occurrence = occurrence - 1
		end
	end
end

local function resize(self)
	guiSetSize(self.GUI.gridlist, self.outsideHandler and self.dropWidth or self.width,
		self.outsideHandler and self.dropHeight or self.height, self.relative)
end

local function close(self)
	if not self.outsideHandler then return end
	self:removeHandler(self.outsideHandler)
	self.outsideHandler = nil
	resize(self)
	guiGridListSetSelectedItem(self.GUI.gridlist, self.row - 1, 1)
end

local function outsideClick(self)
	if source ~= self.GUI.gridlist and source ~= self.GUI.button then close(self) end
end

local function selectRow(self, row)
	if not row then return false end
	self.row = row
	guiGridListSetSelectedItem(self.GUI.gridlist, row - 1, 1)
	guiSetText(self.GUI.label, self.rows[row])
	self:callChangeHandlers()
	return true
end

local function open(self)
	self.outsideHandler = self:addHandler("onClientGUIClick", root, outsideClick, true)
	resize(self)
	guiBringToFront(self.GUI.button)
end

local function click(self)
	if not self.enabled or (source ~= self.GUI.gridlist and source ~= self.GUI.button) then return end
	if not self.outsideHandler then return open(self) end
	local row = guiGridListGetSelectedItem(self.GUI.gridlist)
	close(self)
	selectRow(self, row == -1 and self.row or row + 1)
end

function dropdown:constructor(info)
	local rows = dropdownTypes[info.type] or info.validvalues or info.rows
	assert(type(rows) == "table" and #rows > 0, "Expected non-empty dropdown rows")
	self.rows = rows
	if rows == weapons or rows == pickups then self.ids = ids end
	self.width, self.height, self.relative = info.width, info.height, info.relative
	self.dropWidth = info.dropWidth or info.width
	self.dropHeight = info.dropHeight or info.height * (math.min(info.visibleOptions, #rows) + 0.5)

	local grid = guiCreateGridList(info.x, info.y, info.width, info.height, info.relative, info.parent)
	self.GUI.gridlist = grid
	guiGridListSetScrollBars(grid, false, false)
	guiGridListAddColumn(grid, " ", 0.85)
	guiGridListSetSortingEnabled(grid, false)
	guiGridListSetSelectionMode(grid, 2)
	for _, label in ipairs(rows) do
		guiGridListSetItemText(grid, guiGridListAddRow(grid), 1, label, false, false)
	end

	-- Only the header needs a hitbox. The grid handles clicks on the rows.
	self.GUI.label = guiCreateLabel(info.labelLeftPadding, info.labelTopPadding, GUIState.screenX, 16, "", false, grid)
	self.GUI.button = guiCreateButton(0, 0, GUIState.screenX, 23, "", false, grid)
	guiSetAlpha(self.GUI.button, 0)
	self:addHandler("onClientGUIClick", grid, click, true)
	self:setEnabled(info.enabled)
	selectRow(self, findRow(self, rows.initial or info.value) or 1)
	return self
end

function dropdown:setValue(value, occurrence)
	return selectRow(self, findRow(self, value, occurrence))
end

function dropdown:getValue()
	local label = self.rows[self.row]
	return self.ids and self.ids[label] or label
end

function dropdown:getRow()
	return self.row
end

function dropdown:setEnabled(enabled)
	if not enabled then close(self) end
	self.enabled = enabled
	local shade = enabled and 255 or 112
	guiLabelSetColor(self.GUI.label, shade, shade, shade)
end

function dropdown:setSize(width, height, dropWidth, dropHeight, relative)
	self.width, self.height, self.relative = width, height, relative
	self.dropWidth, self.dropHeight = dropWidth or width, dropHeight or self.dropHeight
	resize(self)
end

function dropdown:focus()
	if not self.enabled then return end
	setCursorPosition(self:screenPosition(self.GUI.gridlist))
	if not self.outsideHandler then open(self) end
end

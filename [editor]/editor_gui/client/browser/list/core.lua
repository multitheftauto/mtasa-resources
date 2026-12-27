browserList = {}
browserList.__index = browserList

function browserList:create(x, y, width, height, columns, relative, parent)
	local list = setmetatable({
		rowList = {}, rowCount = 0, selected = 0, startKey = 1,
	}, browserList)
	list.gridlist = guiCreateGridList(x, y, width, height, relative, parent)
	guiGridListSetSortingEnabled(list.gridlist, false)
	for _, column in ipairs(columns) do
		for name, size in pairs(column) do
			guiGridListAddColumn(list.gridlist, tostring(name), size)
		end
	end
	local w, h = guiGetSize(list.gridlist, false)
	list.scrollbar = guiCreateScrollBar(w - 20, 0, 20, h, false, false, list.gridlist)
	guiSetProperty(list.scrollbar, "StepSize", "0")
	list:updateSize(h)
	return list
end

function browserList:setRows(rows)
	self.rowList = rows
	self.rowCount = #rows
	self.selected = 0
	self:showRows(1, true)
	if self.callback then self.callback(0) end
	return true
end

function browserList:setSelected(index)
	if not self.rowList[index] then index = 0 end
	self.selected = index
	self:highlightSelection()
	if self.callback then self.callback(index) end
	return true
end

function browserList:getSelected()
	return self.selected
end

function browserList:getSelectedText()
	return self.rowList[self.selected]
end

local ROW_HEIGHT = 14.1

function browserList:updateSize(height)
	self.visibleRows = math.max(1, math.ceil((height - 25) / ROW_HEIGHT))
	self:showRows(self.startKey, true)
end

function browserList:setSize(width, height)
	guiSetSize(self.gridlist, width, height, false)
	local w, h = guiGetSize(self.gridlist, false)
	guiSetPosition(self.scrollbar, w - 20, 0, false)
	guiSetSize(self.scrollbar, 20, h, false)
	self:updateSize(h)
end

function browserList:highlightSelection()
	local row = self.selected - self.startKey
	if row < 0 or row >= self.visibleRows then row = -1 end
	guiGridListSetSelectedItem(self.gridlist, row, 1)
end

local function drawRows(list)
	local grid = list.gridlist
	guiGridListClear(grid)
	if list.rowCount == 0 then
		local row = guiGridListAddRow(grid)
		guiGridListSetItemText(grid, row, 1, "No results found", true, false)
		return
	end

	local last = math.min(list.rowCount, list.startKey + list.visibleRows - 1)
	for index = list.startKey, last do
		local item = list.rowList[index]
		local row = guiGridListAddRow(grid)
		if type(item) == "table" then
			for column, text in ipairs(item) do
				if text then guiGridListSetItemText(grid, row, column, text, false, false) end
			end
		else
			guiGridListSetItemText(grid, row, 1, item, false, false)
		end
		if list.styleRow then list.styleRow(grid, row, index) end
	end
	list:highlightSelection()
end

-- Keep an exact row offset even when the scrollbar rounds its percentage.
function browserList:showRows(first, force)
	local distance = math.max(0, self.rowCount - self.visibleRows)
	first = math.max(1, math.min(first, distance + 1))
	if not force and first == self.startKey then return end
	self.startKey = first
	self.distance = distance
	guiSetVisible(self.scrollbar, distance > 0)
	guiScrollBarSetScrollPosition(self.scrollbar, distance > 0 and (first - 1) * 100 / distance or 0)
	self.scrollPosition = guiScrollBarGetScrollPosition(self.scrollbar)
	drawRows(self)
end

function browserList:checkScrollbar()
	local position = guiScrollBarGetScrollPosition(self.scrollbar)
	if position == self.scrollPosition then return end
	self.scrollPosition = position
	local first = math.floor(position * self.distance / 100 + 0.5) + 1
	if first ~= self.startKey then
		self.startKey = first
		drawRows(self)
	end
end

function browserList:centre(row)
	self:showRows(row - math.floor(self.visibleRows / 2))
end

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
browserList.center = browserList.centre

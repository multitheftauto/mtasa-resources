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

function browserList:clear()
	return self:setRows({})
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

function browserList:addCallback(callback)
	self.callback = callback
end

function browserList:addDoubleClickCallback(callback)
	self.doubleClickCallback = callback
end

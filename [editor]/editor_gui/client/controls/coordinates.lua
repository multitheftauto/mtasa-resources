editingControl.register("camera", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 23,
		relative = false,
		value = {{0,0,0},{0,0,0}}
	},
	constructor = function( self, info )
		self.value = info.value
		local eye = info.value[1]

		local current = tostring(math.ceil(eye[1]))..","..tostring(math.ceil(eye[2]))..","..tostring(math.ceil(eye[3]))
		self.GUI.showButton = guiCreateButton( info.x, info.y, info.width/2, info.height, current, info.relative, info.parent )
		self.GUI.grabButton = guiCreateButton( info.x+info.width/2, info.y, info.width/2, info.height, "Get current", info.relative, info.parent )
		guiSetFont ( self.GUI.showButton, "default-bold-small" )

		self:addHandler ( "onClientGUIClick", self.GUI.showButton, self.showCamera )
		self:addHandler ( "onClientGUIClick", self.GUI.grabButton, self.grabCamera )

		return self
	end,
	setValue = function( self, value )
		self.value = value
		local eye = value[1]
		local current = tostring(math.ceil(eye[1]))..","..tostring(math.ceil(eye[2]))..","..tostring(math.ceil(eye[3]))
		guiSetText ( self.GUI.showButton, current )

		self:callChangeHandlers()

		return true
	end,
	getValue = function( self )
		return self.value
	end,
	showCamera = function( self )
		setCameraMatrix(self.value[1][1], self.value[1][2], self.value[1][3], self.value[2][1], self.value[2][2], self.value[2][3])
	end,
	grabCamera = function( self )
		local camX, camY, camZ, targetX, targetY, targetZ = getCameraMatrix()
		self:setValue({{camX, camY, camZ}, {targetX, targetY, targetZ}})
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.GUI.grabButton) )
	end,
})

editingControl.register("coord3d", {
	default = {
		x = 0,
		y = 0,
		width = 200,
		height = 69,
		relative = false,
		value = {0,0,0},
	},
	constructor = function( self, info )
		local heightThird = info.height/3
		local info_mt = {__index=info}
		local labelX = guiCreateLabel ( info.x, info.y + 3, 10, 23, "x:", false, info.parent )
		local infoX = setmetatable( {value=info.value[1], x=info.x + 14, height = heightThird, width = info.width - 14, y=info.y + 2 }, info_mt )
		local labelY = guiCreateLabel ( info.x, info.y + 26, 10, 23, "y:", false, info.parent )
		local infoY = setmetatable( {value=info.value[2], x=info.x + 14, height = heightThird, width = info.width - 14, y=info.y + 25 }, info_mt )
		local labelZ = guiCreateLabel ( info.x, info.y + 48, 10, 23, "z:", false, info.parent )
		local infoZ = setmetatable( {value=info.value[3], x=info.x + 14, height = heightThird, width = info.width - 14, y=info.y + 48 }, info_mt )
		self.children.numberX = editingControl.number:create( infoX )
		self.children.numberY = editingControl.number:create( infoY )
		self.children.numberZ = editingControl.number:create( infoZ )

		self.children.numberX:addChangeHandler(function() self:callChangeHandlers() end)
		self.children.numberY:addChangeHandler(function() self:callChangeHandlers() end)
		self.children.numberZ:addChangeHandler(function() self:callChangeHandlers() end)

		self.GUI = { self.children.numberX.GUI.editField, self.children.numberY.GUI.editField, self.children.numberZ.GUI.editField, labelX, labelY, labelZ }

		return self
	end,
	setValue = function( self, value )
		return self.children.numberX:setValue(value[1]) and self.children.numberY:setValue(value[2]) and self.children.numberZ:setValue(value[3])
	end,
	getValue = function( self )
		return {self.children.numberX:getValue(), self.children.numberY:getValue(), self.children.numberZ:getValue()}
	end,
	focus = function(self)
		setCursorPosition ( self:screenPosition(self.children.numberX.GUI.editField) )
	end,
})

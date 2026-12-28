local function cameraLabel(eye)
	return table.concat({math.ceil(eye[1]), math.ceil(eye[2]), math.ceil(eye[3])}, ",")
end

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
		local current = cameraLabel(info.value[1])
		self.GUI.showButton = guiCreateButton( info.x, info.y, info.width/2, info.height, current, info.relative, info.parent )
		self.GUI.grabButton = guiCreateButton( info.x+info.width/2, info.y, info.width/2, info.height, "Get current", info.relative, info.parent )
		guiSetFont ( self.GUI.showButton, "default-bold-small" )

		self:addHandler ( "onClientGUIClick", self.GUI.showButton, self.showCamera )
		self:addHandler ( "onClientGUIClick", self.GUI.grabButton, self.grabCamera )

		return self
	end,
	setValue = function( self, value )
		self.value = value
		local current = cameraLabel(value[1])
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
		local height = info.height / 3
		local inherited = {__index = info}
		local function changed() self:callChangeHandlers() end
		for i, axis in ipairs({"x:", "y:", "z:"}) do
			local y = info.y + (i - 1) * height + 2
			local child = editingControl.number:create(setmetatable({
				x = info.x + 14, y = y, width = info.width - 14, height = height, value = info.value[i],
			}, inherited))
			child:addChangeHandler(changed)
			self.children[i] = child
			self.GUI[i] = child.GUI.editField
			self.GUI[i + 3] = guiCreateLabel(info.x, y + 1, 10, height, axis, false, info.parent)
		end
		return self
	end,
	setValue = function(self, value)
		for i, child in ipairs(self.children) do
			if not child:setValue(value[i]) then return false end
		end
		return true
	end,
	getValue = function(self)
		local fields = self.children
		return {fields[1]:getValue(), fields[2]:getValue(), fields[3]:getValue()}
	end,
	focus = function(self)
		self.children[1]:focus()
	end,
})

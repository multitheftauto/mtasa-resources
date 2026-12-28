editingControl.register("camera", {
	default = {
		x = 0, y = 0, width = 200, height = 23, relative = false,
		value = {{0, 0, 0}, {0, 0, 0}},
	},
	constructor = function(self, info)
		local gui, width = self.GUI, info.width / 2
		gui.showButton = guiCreateButton(info.x, info.y, width, info.height, "", info.relative, info.parent)
		gui.grabButton = guiCreateButton(info.x + width, info.y, width, info.height, "Get current", info.relative, info.parent)
		guiSetFont(gui.showButton, "default-bold-small")
		self:setValue(info.value)
		self:addHandler("onClientGUIClick", gui.showButton, function(control)
			local eye, target = control.value[1], control.value[2]
			setCameraMatrix(eye[1], eye[2], eye[3], target[1], target[2], target[3])
		end)
		self:addHandler("onClientGUIClick", gui.grabButton, function(control)
			local x, y, z, tx, ty, tz = getCameraMatrix()
			control:setValue({{x, y, z}, {tx, ty, tz}})
		end)
		return self
	end,
	setValue = function(self, value)
		self.value = value
		local eye = value[1]
		guiSetText(self.GUI.showButton, table.concat({math.ceil(eye[1]), math.ceil(eye[2]), math.ceil(eye[3])}, ","))
		self:callChangeHandlers()
		return true
	end,
	getValue = function(self)
		return self.value
	end,
	focus = function(self)
		setCursorPosition(self:screenPosition(self.GUI.grabButton))
	end,
})

editingControl.register("coord3d", {
	default = {x = 0, y = 0, width = 200, height = 69, relative = false, value = {0, 0, 0}},
	constructor = function(self, info)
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

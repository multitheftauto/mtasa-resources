local names = {
	[1000] = "Pro", [1001] = "Win", [1002] = "Drag", [1003] = "Alpha",
	[1004] = "Champ Scoop", [1005] = "Fury Scoop", [1006] = "Roof Scoop", [1007] = "Sideskirt",
	[1008] = "5 times", [1009] = "2 times", [1010] = "10 times", [1011] = "Race Scoop",
	[1012] = "Worx Scoop", [1013] = "Round Fog", [1014] = "Champ", [1015] = "Race",
	[1016] = "Worx", [1017] = "Sideskirt", [1018] = "Upswept", [1019] = "Twin",
	[1020] = "Large", [1021] = "Medium", [1022] = "Small", [1023] = "Fury",
	[1024] = "Square Fog", [1025] = "Offroad", [1026] = "Alien", [1027] = "Alien",
	[1028] = "Alien", [1029] = "X-Flow", [1030] = "X-Flow", [1031] = "X-Flow",
	[1032] = "Alien", [1033] = "Alien", [1034] = "Alien", [1035] = "Alien",
	[1036] = "Alien", [1037] = "X-Flow", [1038] = "Alien", [1039] = "X-Flow",
	[1040] = "Alien", [1041] = "X-Flow", [1042] = "Chrome", [1043] = "Slamin",
	[1044] = "Chrome", [1045] = "X-Flow", [1046] = "Alien", [1047] = "Alien",
	[1048] = "X-Flow", [1049] = "Alien", [1050] = "X-Flow", [1051] = "Alien",
	[1052] = "X-Flow", [1053] = "X-Flow", [1054] = "Alien", [1055] = "Alien",
	[1056] = "Alien", [1057] = "X-Flow", [1058] = "Alien", [1059] = "X-Flow",
	[1060] = "X-Flow", [1061] = "X-Flow", [1062] = "Alien", [1063] = "X-Flow",
	[1064] = "Alien", [1065] = "Alien", [1066] = "X-Flow", [1067] = "Alien",
	[1068] = "X-Flow", [1069] = "Alien", [1070] = "X-Flow", [1071] = "Alien",
	[1072] = "X-Flow", [1073] = "Shadow", [1074] = "Mega", [1075] = "Rimshine",
	[1076] = "Wires", [1077] = "Classic", [1078] = "Twist", [1079] = "Cutter",
	[1080] = "Switch", [1081] = "Grove", [1082] = "Import", [1083] = "Dollar",
	[1084] = "Trance", [1085] = "Atomic", [1086] = "Stereo", [1087] = "Hydraulics",
	[1088] = "Alien", [1089] = "X-Flow", [1090] = "Alien", [1091] = "X-Flow",
	[1092] = "Alien", [1093] = "X-Flow", [1094] = "Alien", [1095] = "X-Flow",
	[1096] = "Ahab", [1097] = "Virtual", [1098] = "Access", [1099] = "Sideskirt",
	[1100] = "Chrome Grill", [1101] = "Chrome Flames", [1102] = "Chrome Strip", [1103] = "Covertible",
	[1104] = "Chrome", [1105] = "Slamin", [1106] = "Chrome Arches", [1107] = "Chrome Strip",
	[1108] = "Chrome Strip", [1109] = "Chrome", [1110] = "Slamin", [1111] = "Little Sign?",
	[1112] = "Little Sign?", [1113] = "Chrome", [1114] = "Slamin", [1115] = "Chrome",
	[1116] = "Slamin", [1117] = "Chrome", [1118] = "Chrome Trim", [1119] = "Wheelcovers",
	[1120] = "Chrome Trim", [1121] = "Wheelcovers", [1122] = "Chrome Flames", [1123] = "Bullbar Chrome Bars",
	[1124] = "Chrome Arches", [1125] = "Bullbar Chrome Lights", [1126] = "Chrome Exhaust", [1127] = "Slamin Exhaust",
	[1128] = "Vinyl Hardtop", [1129] = "Chrome", [1130] = "Hardtop", [1131] = "Softtop",
	[1132] = "Slamin", [1133] = "Chrome Strip", [1134] = "Chrome Strip", [1135] = "Slamin",
	[1136] = "Chrome", [1137] = "Chrome Strip", [1138] = "Alien", [1139] = "X-Flow",
	[1140] = "X-Flow", [1141] = "Alien", [1142] = "Oval Vents", [1143] = "Oval Vents",
	[1144] = "Square Vents", [1145] = "Square Vents", [1146] = "X-Flow", [1147] = "Alien",
	[1148] = "X-Flow", [1149] = "Alien", [1150] = "Alien", [1151] = "X-Flow",
	[1152] = "X-Flow", [1153] = "Alien", [1154] = "Alien", [1155] = "Alien",
	[1156] = "X-Flow", [1157] = "X-Flow", [1158] = "X-Flow", [1159] = "Alien",
	[1160] = "Alien", [1161] = "X-Flow", [1162] = "Alien", [1163] = "X-Flow",
	[1164] = "Alien", [1165] = "X-Flow", [1166] = "Alien", [1167] = "X-Flow",
	[1168] = "Alien", [1169] = "Alien", [1170] = "X-Flow", [1171] = "Alien",
	[1172] = "X-Flow", [1173] = "X-Flow", [1174] = "Chrome", [1175] = "Slamin",
	[1176] = "Chrome", [1177] = "Slamin", [1178] = "Slamin", [1179] = "Chrome",
	[1180] = "Chrome", [1181] = "Slamin", [1182] = "Chrome", [1183] = "Slamin",
	[1184] = "Chrome", [1185] = "Slamin", [1186] = "Slamin", [1187] = "Chrome",
	[1188] = "Slamin", [1189] = "Chrome", [1190] = "Slamin", [1191] = "Chrome",
	[1192] = "Chrome", [1193] = "Slamin",
}

local upgrades = {
	default = {
		x = 0, y = 0, width = 240, height = 320, relative = false,
		buttonHeight = 20, buttonWidth = 100, value = {},
	},
}
editingControl.register("vehicleupgrades", upgrades)

local function compatible(vehicle)
	if isElement(vehicle) and getElementType(vehicle) == "vehicle" then
		return getVehicleCompatibleUpgrades(vehicle) or {}
	end
	-- A creation form can have a model ID before the vehicle exists.
	local model = tonumber(vehicle)
	if not model then return {} end
	local temporary = createVehicle(model, 0, 0, -100)
	if not temporary then return {} end
	local ids = getVehicleCompatibleUpgrades(temporary)
	destroyElement(temporary)
	return ids or {}
end

local function selectUpgrade(self, slot, item)
	local previous = self.installed[slot]
	if item == previous then return end
	if previous then guiGridListSetItemText(self.GUI.list, previous.row, 2, " ", false, false) end
	if item then guiGridListSetItemText(self.GUI.list, item.row, 2, "X", false, false) end
	self.installed[slot] = item
end

local function updateButton(self)
	local row = guiGridListGetSelectedItem(self.GUI.list)
	local item = self.rows[row]
	local installed = item and self.installed[item.slot] == item
	guiSetText(self.GUI.button, installed and "Remove" or "Add")
	guiSetEnabled(self.GUI.button, item ~= nil)
end

local function toggle(self)
	local row = guiGridListGetSelectedItem(self.GUI.list)
	local item = self.rows[row]
	if not item then return end
	local replacement = item
	if self.installed[item.slot] == item then replacement = nil end
	selectUpgrade(self, item.slot, replacement)
	updateButton(self)
	self:callChangeHandlers()
end

function upgrades:setVehicle(vehicle)
	local model = isElement(vehicle) and getElementModel(vehicle) or tonumber(vehicle)
	if self.rows and self.model == model then return end
	self.model = model
	self.rows, self.byID, self.installed = {}, {}, {}
	local list = self.GUI.list
	guiGridListClear(list)
	local groups = {}
	for _, id in ipairs(compatible(vehicle)) do
		local name = getVehicleUpgradeSlotName(id)
		groups[name] = groups[name] or {}
		table.insert(groups[name], id)
	end
	for slot = 0, 16 do
		local name = getVehicleUpgradeSlotName(slot)
		if groups[name] then
			guiGridListSetItemText(list, guiGridListAddRow(list), 1, name, true, false)
			for _, id in ipairs(groups[name]) do
				local row = guiGridListAddRow(list)
				local item = {id = id, slot = slot, row = row}
				self.rows[row], self.byID[id] = item, item
				guiGridListSetItemText(list, row, 1, names[id] or tostring(id), false, false)
				guiGridListSetItemText(list, row, 2, " ", false, false)
			end
		end
	end
	updateButton(self)
end

function upgrades:setValue(value, ...)
	if type(value) == "number" then value = {value, ...} end
	if type(value) == "string" then value = split(value, 44) end
	local selected = {}
	for _, id in ipairs(value or {}) do
		local item = self.byID[tonumber(id)]
		if item then selected[item.slot] = item end
	end
	for slot = 0, 16 do selectUpgrade(self, slot, selected[slot]) end
	guiGridListSetSelectedItem(self.GUI.list, -1, -1)
	updateButton(self)
	self:callChangeHandlers()
	return true
end

function upgrades:getValue()
	local ids = {}
	for slot = 0, 16 do
		local item = self.installed[slot]
		if item then ids[#ids + 1] = item.id end
	end
	return ids
end

function upgrades:constructor(info)
	local height = info.height - info.buttonHeight
	local list = guiCreateGridList(info.x, info.y, info.width, height, info.relative, info.parent)
	guiGridListSetSortingEnabled(list, false)
	guiGridListSetSelectionMode(list, 0)
	guiGridListAddColumn(list, "Upgrade", 0.4)
	guiGridListAddColumn(list, "Installed?", 0.2)
	self.GUI.list = list
	self.GUI.button = guiCreateButton(info.x, info.y + height, info.buttonWidth, info.buttonHeight, "Add", info.relative, info.parent)
	self:setVehicle(info.vehicle)
	self:setValue(info.value)
	self:addHandler("onClientGUIClick", list, updateButton)
	self:addHandler("onClientGUIDoubleClick", list, toggle)
	self:addHandler("onClientGUIClick", self.GUI.button, toggle)
	return self
end

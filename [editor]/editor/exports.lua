addEventHandler("onResourceStart", resourceRoot, function()
	if getResourceFromName("freeroam") then return end
	local warning = "WARNING: 'FREEROAM' RESOURCE NOT FOUND.  Editor will not function properly.  Please install the 'freeroam' resource immediately!"
	outputChatBox(warning, root, 255, 0, 0)
	outputDebugString(warning)
end)

function import(...)
	return call(getResourceFromName("editor_main"), "import", ...)
end

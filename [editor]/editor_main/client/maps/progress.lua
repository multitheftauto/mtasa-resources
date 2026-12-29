local totalBar = 0
local loadingBar = 0
local resX, resY = guiGetScreenSize()

local function drawStaticBar()
	dxDrawRectangle((resX/2)-270, (resY/2)-22, 540.0, 44.0, tocolor(0,0,0,150), false)
	dxDrawRectangle((resX/2)-265, (resY/2)-16, 530.0, 33.0, tocolor(0,0,0,250), false)
end

local function drawLoadingBar()
	dxDrawRectangle((resX/2)-261, (resY/2)-12, loadingBar, 25.0, tocolor(200,200,50,255), false)
	dxDrawText("Loading... "..(math.floor(loadingBar/5.2)).."%", (resX/2)-145, (resY/2)-15, (resX/2)+145, (resY/2)+15, tocolor(0,0,255,255),1.0,"bankgothic","center","center",false,false,false)
end

local function showProgressBar(done, total)
	if type(done) == "boolean" then
		if totalBar > 0 then
			removeEventHandler("onClientRender", root, drawStaticBar)
			removeEventHandler("onClientRender", root, drawLoadingBar)
		end
		loadingBar, totalBar = 0, 0
		return
	end
	if total and total > 0 then
		if totalBar == 0 then
			addEventHandler("onClientRender", root, drawStaticBar)
			addEventHandler("onClientRender", root, drawLoadingBar)
		end
		totalBar = total
	end
	if totalBar > 0 then
		loadingBar = math.min(done / totalBar, 1) * 520
	end
end
addEvent("saveLoadProgressBar", true)
addEventHandler("saveLoadProgressBar", localPlayer, showProgressBar)

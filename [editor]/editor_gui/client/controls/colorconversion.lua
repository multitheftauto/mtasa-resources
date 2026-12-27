local color = editingControl.color

function color:convertColorToTable(color)
	local result

	if type(color) == "string" then
		result = {getColorFromString(color)}
	elseif type(color) == "number" then
		local str
		if color > 0xFFFFFF then
			-- RGBA color
			str = "#" .. string.format("%08X", color)
		else
			-- RGB color
			str = "#" .. string.format("%06X", color)
		end
		result = {getColorFromString(str)}
	elseif type(color) == "table" then
		result = color
	else
		result = { 255, 255, 255, 255 }
	end

	for i = 1, 4 do
		local value = math.floor(tonumber(result[i]) or 255)
		result[i] = math.max(0, math.min(255, value))
	end

	return result
end

function color:hsl2rgb(h, s, l)
	local m2
	if l < 0.5 then
		m2 = l * (s + 1)
	else
		m2 = (l + s) - (l * s)
	end
	local m1 = l * 2 - m2

	local hue2rgb = function(m3, m4, h2)
		if h2 < 0 then
			h2 = h2 + 1
		elseif h2 > 1 then
			h2 = h2 - 1
		end

		if h2*6 < 1 then
			return m3 + (m4 - m3) * h2 * 6
		elseif h2*2 < 1 then
			return m4
		elseif h2*3 < 2 then
			return m3 + (m4 - m3) * (2/3 - h2) * 6
		else
			return m3
		end
	end

	local r = hue2rgb(m1, m2, h + 1/3)
	local g = hue2rgb(m1, m2, h)
	local b = hue2rgb(m1, m2, h - 1/3)
	return r, g, b
end

function color:rgb2hsl(r, g, b)
	local max = math.max(r, g, b)
	local min = math.min(r, g, b)
	local l = (min + max) / 2
	local h
	local s

	if max == min then
		h = 0
		s = 0
	else
		local d = max - min

		if l < 0.5 then
			s = d / (max + min)
		else
			s = d / (2 - max - min)
		end

		if max == r then
			h = (g - b) / d
			if g < b then h = h + 6 end
		elseif max == g then
			h = (b - r) / d + 2
		else
			h = (r - g) / d + 4
		end

		h = h / 6
	end

	return h, s, l
end

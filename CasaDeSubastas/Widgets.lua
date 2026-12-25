--[[ Casa de Subastas - Widgets.lua: piezas de la interfaz (un solo sitio para el estilo) ]]
local _, ns = ...
local A = ns.A
local W = {}
A.W = W
local M = A.MEDIA

-- ---------------------------------------------------------------- básicos

function W.Text(parent, font, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY", font or "GameFontNormal")
	fs:SetJustifyH("LEFT")
	return fs
end

function W.Flat(parent, layer, r, g, b, a)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	t:SetTexture(r, g, b, a or 1)
	return t
end

-- Tres partes: extremos fijos y centro estirado
function W.Slice3(f, file, cap, capCoord, layer)
	local l, m, r = f:CreateTexture(nil, layer or "BACKGROUND"), f:CreateTexture(nil, layer or "BACKGROUND"), f:CreateTexture(nil, layer or "BACKGROUND")
	for _, t in ipairs({ l, m, r }) do t:SetTexture(file) end
	l:SetTexCoord(0, capCoord, 0, 1); r:SetTexCoord(1 - capCoord, 1, 0, 1); m:SetTexCoord(capCoord, 1 - capCoord, 0, 1)
	l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(cap)
	r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(cap)
	m:SetPoint("TOPLEFT", l, "TOPRIGHT"); m:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
	local s = { l, m, r }
	function s.SetFile(_, file2) for i = 1, 3 do s[i]:SetTexture(file2) end end
	function s.SetColor(_, rr, gg, bb, aa) for i = 1, 3 do s[i]:SetVertexColor(rr, gg, bb, aa or 1) end end
	return s
end

-- Panel hundido: fondo oscuro y borde fino
function W.Inset(f, alpha)
	local bg = W.Flat(f, "BACKGROUND", 0.025, 0.025, 0.028, alpha or 0.85)
	bg:SetAllPoints(f)
	local c = { 0.30, 0.28, 0.25, 1 }
	local function line(p1, p2, horiz)
		local t = W.Flat(f, "BORDER", c[1], c[2], c[3], c[4])
		t:SetPoint(p1); t:SetPoint(p2)
		if horiz then t:SetHeight(1) else t:SetWidth(1) end
	end
	line("TOPLEFT", "TOPRIGHT", true); line("BOTTOMLEFT", "BOTTOMRIGHT", true)
	line("TOPLEFT", "BOTTOMLEFT", false); line("TOPRIGHT", "BOTTOMRIGHT", false)
	return bg
end

-- Moldura metálica con esquinas (sobre todo el marco f)
function W.MetalBorder(f, thick, layer)
	thick = thick or 8
	layer = layer or "OVERLAY"
	local top, bot = f:CreateTexture(nil, layer), f:CreateTexture(nil, layer)
	local lef, rig = f:CreateTexture(nil, layer), f:CreateTexture(nil, layer)
	top:SetTexture(M .. "metal_h"); bot:SetTexture(M .. "metal_h"); lef:SetTexture(M .. "metal_v"); rig:SetTexture(M .. "metal_v")
	top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(thick)
	bot:SetPoint("BOTTOMLEFT"); bot:SetPoint("BOTTOMRIGHT"); bot:SetHeight(thick)
	lef:SetPoint("TOPLEFT"); lef:SetPoint("BOTTOMLEFT"); lef:SetWidth(thick)
	rig:SetPoint("TOPRIGHT"); rig:SetPoint("BOTTOMRIGHT"); rig:SetWidth(thick)
	local s = thick + 6
	for i, p in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local c = f:CreateTexture(nil, layer)
		c:SetTexture(M .. "esquina"); c:SetWidth(s); c:SetHeight(s)
		local dx = (i == 1 or i == 3) and -3 or 3
		local dy = (i <= 2) and 3 or -3
		c:SetPoint(p, f, p, dx, dy)
	end
end

-- ---------------------------------------------------------------- botones

-- kind: "rojo" (plantilla de Blizzard) u "oscuro" (propio, borde dorado)
function W.Button(parent, text, w, h, kind, name)
	local b
	if kind == "rojo" then
		b = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
		b:SetText(text or "")
	else
		b = CreateFrame("Button", name, parent)
		b.bg = W.Slice3(b, M .. "oscuro", 10, 16 / 256, "BACKGROUND")
		b:SetHighlightTexture(M .. "oscuro_hl")
		b:GetHighlightTexture():SetBlendMode("ADD")
		local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		fs:SetPoint("CENTER", 0, 1)
		b:SetFontString(fs)
		b:SetNormalFontObject("GameFontNormal")
		b:SetHighlightFontObject("GameFontHighlight")
		b:SetDisabledFontObject("GameFontDisable")
		b:SetText(text or "")
		b:SetScript("OnMouseDown", function(self) if self:IsEnabled() == 1 then self.bg:SetColor(0.7, 0.7, 0.7) end end)
		b:SetScript("OnMouseUp", function(self) self.bg:SetColor(1, 1, 1) end)
	end
	b:SetWidth(w or 100); b:SetHeight(h or 22)
	return b
end

-- Botón cuadrado con icono (estrella, X...)
function W.IconButton(parent, size, file, iconSize)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(size); b:SetHeight(size)
	b.bg = W.Slice3(b, M .. "oscuro", 8, 16 / 256, "BACKGROUND")
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(file)
	b.icon:SetWidth(iconSize or size - 8); b.icon:SetHeight(iconSize or size - 8)
	b.icon:SetPoint("CENTER")
	b:SetHighlightTexture(M .. "oscuro_hl")
	b:GetHighlightTexture():SetBlendMode("ADD")
	return b
end

-- ---------------------------------------------------------------- texto

function W.Edit(parent, w, h, numeric, name)
	local e = CreateFrame("EditBox", name, parent)
	e:SetWidth(w); e:SetHeight(h or 24)
	e:SetAutoFocus(false)
	e:SetFontObject(ChatFontNormal)
	e:SetTextInsets(8, 8, 0, 0)
	if numeric then e:SetNumeric(true) end
	e.bg = W.Slice3(e, M .. "caja", 8, 16 / 256, "BACKGROUND")
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEditFocusGained", function(self) self.bg:SetColor(1, 0.92, 0.75); self:HighlightText() end)
	e:SetScript("OnEditFocusLost", function(self) self.bg:SetColor(1, 1, 1); self:HighlightText(0, 0) end)
	return e
end

-- Buscador con lupa y texto de ayuda
function W.Search(parent, w, h, placeholder)
	local e = W.Edit(parent, w, h)
	e:SetTextInsets(26, 8, 0, 0)
	local lupa = e:CreateTexture(nil, "ARTWORK")
	lupa:SetTexture(M .. "lupa"); lupa:SetWidth(16); lupa:SetHeight(16)
	lupa:SetPoint("LEFT", 7, 0)
	local ph = e:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	ph:SetPoint("LEFT", 26, 0)
	ph:SetText(placeholder or "Buscar")
	local function upd() if e:GetText() == "" and not e:HasFocus() then ph:Show() else ph:Hide() end end
	e:HookScript("OnEditFocusGained", function() ph:Hide() end)
	e:HookScript("OnEditFocusLost", upd)
	e:HookScript("OnTextChanged", upd)
	e.placeholder = ph
	return e
end

function W.Check(parent, name, label, onClick)
	local c = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
	c:SetWidth(22); c:SetHeight(22)
	local fs = _G[name .. "Text"]
	if fs then fs:SetText(label); fs:SetFontObject("GameFontHighlightSmall") end
	c.label = fs
	if onClick then c:SetScript("OnClick", onClick) end
	return c
end

-- Dinero: oro / plata / cobre
function W.MoneyInput(parent, name, onChange)
	local f = CreateFrame("Frame", name, parent)
	f:SetWidth(200); f:SetHeight(24)
	local parts = {}
	local icons = { "UI-GoldIcon", "UI-SilverIcon", "UI-CopperIcon" }
	local widths = { 74, 40, 40 }
	local x = 0
	for i = 1, 3 do
		local e = W.Edit(f, widths[i], 24, true)
		e:SetPoint("LEFT", x, 0)
		e:SetMaxLetters(i == 1 and 7 or 2)
		e:SetJustifyH("RIGHT")
		e:SetTextInsets(4, 16, 0, 0)
		local ic = e:CreateTexture(nil, "OVERLAY")
		ic:SetTexture("Interface\\MoneyFrame\\" .. icons[i]); ic:SetWidth(13); ic:SetHeight(13)
		ic:SetPoint("RIGHT", -3, 0)
		e:SetScript("OnTextChanged", function() if not f.silencio and onChange then onChange(f:GetCopper()) end end)
		e:SetScript("OnTabPressed", function() local n = parts[i % 3 + 1]; n:SetFocus() end)
		e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		parts[i] = e
		x = x + widths[i] + 4
	end
	f:SetWidth(x)
	f.parts = parts
	function f:GetCopper()
		return (tonumber(parts[1]:GetText()) or 0) * 10000 + (tonumber(parts[2]:GetText()) or 0) * 100 + (tonumber(parts[3]:GetText()) or 0)
	end
	function f:SetCopper(c)
		c = math.max(0, math.floor((c or 0) + 0.5))
		self.silencio = true
		parts[1]:SetText(math.floor(c / 10000)); parts[2]:SetText(math.floor(c / 100) % 100); parts[3]:SetText(c % 100)
		self.silencio = false
		if onChange then onChange(c) end
	end
	return f
end

-- ---------------------------------------------------------------- pestañas

function W.Tab(parent, text, w)
	local t = CreateFrame("Button", nil, parent)
	t:SetWidth(w or 96); t:SetHeight(30)
	t.bg = W.Slice3(t, M .. "pest", 12, 16 / 128, "BACKGROUND")
	local fs = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("CENTER", 0, -1)
	t:SetFontString(fs)
	t:SetText(text)
	t:SetHighlightTexture(M .. "oscuro_hl")
	t:GetHighlightTexture():SetBlendMode("ADD")
	function t:SetSelected(sel)
		self.bg:SetFile(M .. (sel and "pest_sel" or "pest"))
		if sel then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(1, 0.82, 0) end
	end
	return t
end

-- ---------------------------------------------------------------- cabecera de columnas

-- cols = { { text = "Precio", width = 140, key = "precio", justify = "LEFT" }, ... }  onSort(key)
function W.Header(parent, cols, onSort)
	local h = CreateFrame("Frame", nil, parent)
	h:SetHeight(24)
	h.cols = {}
	local x = 0
	for i, c in ipairs(cols) do
		local b = CreateFrame("Button", nil, h)
		b:SetHeight(24)
		b:SetPoint("TOPLEFT", x, 0)
		if c.width then b:SetWidth(c.width) else b:SetPoint("RIGHT", h, "RIGHT") end
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetTexture(M .. "cab"); bg:SetAllPoints(b)
		local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("LEFT", 8, 0)
		fs:SetText(c.text)
		local arrow = b:CreateTexture(nil, "OVERLAY")
		arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
		arrow:SetWidth(9); arrow:SetHeight(8)
		arrow:SetPoint("LEFT", fs, "RIGHT", 4, 0)
		arrow:Hide()
		b:SetHighlightTexture(M .. "oscuro_hl")
		b:GetHighlightTexture():SetBlendMode("ADD")
		b.key, b.fs, b.arrow = c.key, fs, arrow
		if c.key and onSort then b:SetScript("OnClick", function() onSort(c.key) end) end
		h.cols[i] = b
		x = x + (c.width or 0)
	end
	function h:SetSort(key, asc)
		for _, b in ipairs(self.cols) do
			if b.key and b.key == key then
				b.arrow:Show()
				if asc then b.arrow:SetTexCoord(0, 0.5625, 1, 0) else b.arrow:SetTexCoord(0, 0.5625, 0, 1) end
			else
				b.arrow:Hide()
			end
		end
	end
	return h
end

-- ---------------------------------------------------------------- lista con desplazamiento

-- build(row, i) crea el contenido de cada fila; update(row, data, index) la rellena
function W.List(parent, name, rowH, numRows, build, update)
	local L = CreateFrame("Frame", name, parent)
	L.rowH, L.numRows, L.data, L.rows = rowH, numRows, {}, {}
	local sf = CreateFrame("ScrollFrame", name .. "Scroll", L, "FauxScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 0, 0)
	sf:SetPoint("BOTTOMRIGHT", -24, 0)
	sf:SetScript("OnVerticalScroll", function(self, offset)
		FauxScrollFrame_OnVerticalScroll(self, offset, rowH, function() L:Refresh() end)
	end)
	L.scroll = sf
	for i = 1, numRows do
		local r = CreateFrame("Button", nil, L)
		r:SetHeight(rowH)
		r:SetPoint("TOPLEFT", L, "TOPLEFT", 0, -(i - 1) * rowH)
		r:SetPoint("RIGHT", L, "RIGHT", -24, 0)
		r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		r.sel = r:CreateTexture(nil, "BACKGROUND")
		r.sel:SetTexture(M .. "fila_sel"); r.sel:SetAllPoints(r); r.sel:SetBlendMode("ADD"); r.sel:Hide()
		r.zebra = r:CreateTexture(nil, "BACKGROUND")
		r.zebra:SetTexture(1, 1, 1, (i % 2 == 0) and 0.025 or 0); r.zebra:SetAllPoints(r)
		r:SetHighlightTexture(M .. "fila_hl")
		r:GetHighlightTexture():SetBlendMode("ADD")
		build(r, i)
		L.rows[i] = r
	end
	function L:SetData(data, keepScroll)
		self.data = data or {}
		if not keepScroll then FauxScrollFrame_SetOffset(sf, 0); sf:SetVerticalScroll(0) end
		self:Refresh()
	end
	function L:Refresh()
		local n = #self.data
		FauxScrollFrame_Update(sf, n, numRows, rowH)
		local off = FauxScrollFrame_GetOffset(sf)
		for i = 1, numRows do
			local r = self.rows[i]
			local d = self.data[i + off]
			r.data, r.index = d, i + off
			if d then
				update(r, d, i + off)
				if d == self.selected then r.sel:Show() else r.sel:Hide() end
				r:Show()
			else
				r:Hide()
			end
		end
	end
	function L:Select(d) self.selected = d; self:Refresh() end
	return L
end

-- ---------------------------------------------------------------- mini gráfica de barras (historial de precios)

function W.Spark(parent, w, h, bars)
	local f = CreateFrame("Frame", nil, parent)
	f:SetWidth(w); f:SetHeight(h)
	f.bars = {}
	bars = bars or 14
	local bw = math.floor((w - (bars - 1)) / bars)
	for i = 1, bars do
		local t = f:CreateTexture(nil, "ARTWORK")
		t:SetTexture(1, 0.78, 0.25, 0.85)
		t:SetWidth(bw)
		t:SetPoint("BOTTOMLEFT", (i - 1) * (bw + 1), 0)
		t:SetHeight(1)
		f.bars[i] = t
	end
	function f:SetValues(vals)
		if not vals then self:Hide(); return end
		local mx, mn = 0, math.huge
		for _, v in ipairs(vals) do if v then mx = math.max(mx, v); mn = math.min(mn, v) end end
		for i, t in ipairs(self.bars) do
			local v = vals[i]
			if v and mx > 0 then
				local k = (mx == mn) and 0.6 or (0.15 + 0.85 * (v - mn) / (mx - mn))
				t:SetHeight(math.max(1, k * h)); t:SetAlpha(i == #self.bars and 1 or 0.7); t:Show()
			else
				t:SetHeight(1); t:SetAlpha(0.15); t:Show()
			end
		end
		self:Show()
	end
	return f
end

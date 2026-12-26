--[[ Casa de Subastas - Widgets.lua: piezas de la interfaz (un solo sitio para el estilo)
     (2.0) Todo con el arte Forever; tablas con columnas que se reparten el ancho y listas que ponen las filas que caben. ]]
local _, ns = ...
local A = ns.A
local F = A.F
local W = {}
A.W = W
local M = A.MEDIA
local Put = F.Put

W.BRONCE = { 0.42, 0.29, 0.17 }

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

local function Linea(f, p1, p2, horiz, dx, dy, r, g, b, a)
	local t = W.Flat(f, "BORDER", r, g, b, a)
	t:SetPoint(p1, dx, -dy); t:SetPoint(p2, horiz and -dx or dx, horiz and -dy or dy)
	if horiz then t:SetHeight(1) else t:SetWidth(1) end
end

-- Panel hundido: mármol negro con doble filo de bronce
function W.Inset(f, alpha)
	F.Fondo(f, "marmol", "BACKGROUND", 0.9, 0.82, 0.74, alpha or 0.92)
	local c = W.BRONCE
	for i = 0, 1 do
		local k = i == 0 and { 0.02, 0.015, 0.01, 1 } or { c[1], c[2], c[3], 1 }
		Linea(f, "TOPLEFT", "TOPRIGHT", true, i, i, unpack(k))
		Linea(f, "BOTTOMLEFT", "BOTTOMRIGHT", true, i, -i, unpack(k))
		Linea(f, "TOPLEFT", "BOTTOMLEFT", false, i, i, unpack(k))
		Linea(f, "TOPRIGHT", "BOTTOMRIGHT", false, -i, i, unpack(k))
	end
end

-- Ventanita (el filtro): fondo oscuro y marco de bronce con rombos
function W.Ventanita(p)
	local bg = W.Flat(p, "BACKGROUND", 0.03, 0.025, 0.02, 0.97)
	bg:SetPoint("TOPLEFT", 6, -6); bg:SetPoint("BOTTOMRIGHT", -6, 6)
	F.Marco(p, "d", 0.5, 2, 2, 2, 2)
end

-- ---------------------------------------------------------------- botones

-- kind: "rojo" (la acción principal) u "oscuro"
function W.Button(parent, text, w, h, kind, name)
	local b = CreateFrame("Button", name, parent)
	b:SetWidth(w or 100); b:SetHeight(h or 22)
	local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("CENTER", 0, 1)
	b:SetFontString(fs)
	b:SetPushedTextOffset(1, -1)
	b:SetText(text or "")
	return F.Boton(b, kind == "rojo" and "rojo" or "oscuro")
end

-- Botón cuadrado con icono (estrella)
function W.IconButton(parent, size, file, iconSize)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(size); b:SetHeight(size)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(file)
	b.icon:SetWidth(iconSize or size - 8); b.icon:SetHeight(iconSize or size - 8)
	b.icon:SetPoint("CENTER")
	return F.Boton(b, "oscuro")
end

-- ---------------------------------------------------------------- texto

function W.Edit(parent, w, h, numeric, name)
	local e = CreateFrame("EditBox", name, parent)
	e:SetWidth(w); e:SetHeight(h or 24)
	e:SetAutoFocus(false)
	e:SetFontObject(ChatFontNormal)
	e:SetTextInsets(8, 8, 0, 0)
	if numeric then e:SetNumeric(true) end
	local bg = W.Flat(e, "BACKGROUND", 0.02, 0.015, 0.01, 0.75)
	bg:SetPoint("TOPLEFT", 3, -3); bg:SetPoint("BOTTOMRIGHT", -3, 3)
	local l, c, r = e:CreateTexture(nil, "BORDER"), e:CreateTexture(nil, "BORDER"), e:CreateTexture(nil, "BORDER")
	Put(l, "eL"); Put(c, "eC"); Put(r, "eR")
	l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMLEFT"); l:SetWidth(9)
	r:SetPoint("TOPRIGHT"); r:SetPoint("BOTTOMRIGHT"); r:SetWidth(9)
	c:SetPoint("TOPLEFT", l, "TOPRIGHT"); c:SetPoint("BOTTOMRIGHT", r, "BOTTOMLEFT")
	local function color(a, b, d) l:SetVertexColor(a, b, d); c:SetVertexColor(a, b, d); r:SetVertexColor(a, b, d) end
	e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	e:SetScript("OnEditFocusGained", function(self) color(1.6, 1.3, 0.8); self:HighlightText() end)
	e:SetScript("OnEditFocusLost", function(self) color(1, 1, 1); self:HighlightText(0, 0) end)
	return e
end

-- Buscador con lupa, texto de ayuda y cruz para borrar
function W.Search(parent, w, h, placeholder)
	local e = W.Edit(parent, w, h)
	e:SetTextInsets(28, 24, 0, 0)
	local lupa = e:CreateTexture(nil, "ARTWORK")
	Put(lupa, "lupa", 1.1); lupa:SetPoint("LEFT", 9, 0)
	local ph = e:CreateFontString(nil, "ARTWORK", "GameFontDisable")
	ph:SetPoint("LEFT", 28, 0)
	ph:SetText(placeholder or "Buscar")
	local x = CreateFrame("Button", nil, e)
	x:SetWidth(16); x:SetHeight(16); x:SetPoint("RIGHT", -6, 0)
	local xt = x:CreateTexture(nil, "ARTWORK"); Put(xt, "borrar", 1.2); xt:SetPoint("CENTER"); xt:SetAlpha(0.6)
	x:SetScript("OnEnter", function() xt:SetAlpha(1) end); x:SetScript("OnLeave", function() xt:SetAlpha(0.6) end)
	x:SetScript("OnClick", function() e:SetText(""); e:SetFocus() end)
	local function upd()
		local vacio = e:GetText() == ""
		if vacio and not e:HasFocus() then ph:Show() else ph:Hide() end
		if vacio then x:Hide() else x:Show() end
	end
	e:HookScript("OnEditFocusGained", function() ph:Hide() end)
	e:HookScript("OnEditFocusLost", upd)
	e:SetScript("OnTextChanged", upd)
	upd()
	return e
end

function W.Check(parent, name, label, onClick)
	local c = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
	c:SetWidth(20); c:SetHeight(20)
	c:SetNormalTexture(F.DIR .. "controls-basic"); Put(c:GetNormalTexture(), "casilla")
	c:SetPushedTexture(F.DIR .. "controls-basic"); Put(c:GetPushedTexture(), "casilla")
	c:SetCheckedTexture(F.DIR .. "controls-basic"); Put(c:GetCheckedTexture(), "marca")
	local fs = _G[name .. "Text"]
	fs:SetText(label); fs:SetFontObject("GameFontHighlightSmall")
	fs:ClearAllPoints(); fs:SetPoint("LEFT", c, "RIGHT", 4, 0)
	c:SetHitRectInsets(0, -fs:GetStringWidth() - 6, 0, 0)
	c.label = fs
	if onClick then c:SetScript("OnClick", onClick) end
	return c
end

-- Dinero: oro / plata / cobre
function W.MoneyInput(parent, name, onChange)
	local f = CreateFrame("Frame", name, parent)
	f:SetHeight(26)
	local parts = {}
	local icons = { "UI-GoldIcon", "UI-SilverIcon", "UI-CopperIcon" }
	local widths = { 100, 54, 54 }
	local x = 0
	for i = 1, 3 do
		local e = W.Edit(f, widths[i], 26, true)
		e:SetPoint("LEFT", x, 0)
		e:SetMaxLetters(i == 1 and 6 or 2)
		e:SetJustifyH("RIGHT")
		e:SetTextInsets(6, 25, 0, 0)
		local ic = e:CreateTexture(nil, "OVERLAY")
		ic:SetTexture("Interface\\MoneyFrame\\" .. icons[i]); ic:SetWidth(13); ic:SetHeight(13)
		ic:SetPoint("RIGHT", -7, 0)
		e:SetScript("OnTextChanged", function(self) if not f.silencio and onChange then onChange(f:GetCopper(), self:HasFocus()) end end)
		e:SetScript("OnTabPressed", function() parts[i % 3 + 1]:SetFocus() end)
		e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
		parts[i] = e
		x = x + widths[i] + 6
	end
	f:SetWidth(x - 6)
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

-- ---------------------------------------------------------------- pestañas (cuelgan del borde de abajo)

function W.Tab(parent, text)
	local t = CreateFrame("Button", nil, parent)
	t:SetHeight(32)
	local function fila(capa, suf, alto, x1, x2)
		local l, c, r = t:CreateTexture(nil, capa), t:CreateTexture(nil, capa), t:CreateTexture(nil, capa)
		Put(l, "pL" .. suf, true); Put(r, "pR" .. suf, true); Put(c, "pC" .. suf); c:SetHeight(alto)
		l:SetPoint("TOPLEFT", x1, 0); r:SetPoint("TOPRIGHT", x2, 0)
		c:SetPoint("TOPLEFT", l, "TOPRIGHT"); c:SetPoint("TOPRIGHT", r, "TOPLEFT")
		return { l, c, r }
	end
	local off, on = fila("BACKGROUND", "", 36, -3, 7), fila("BACKGROUND", "s", 42, -1, 8)
	for _, x in ipairs(fila("HIGHLIGHT", "", 36, -3, 7)) do x:SetBlendMode("ADD"); x:SetAlpha(0.35) end
	local fs = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	fs:SetPoint("CENTER", 0, 1)
	fs:SetText(text)
	t:SetWidth(math.max(110, math.floor(fs:GetStringWidth() + 44)))
	function t:SetSelected(sel)
		for i = 1, 3 do if sel then on[i]:Show(); off[i]:Hide() else on[i]:Hide(); off[i]:Show() end end
		fs:SetPoint("CENTER", 0, sel and -2 or 1)
		if sel then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(1, 0.82, 0) end
	end
	t:SetSelected(false)
	return t
end

-- ---------------------------------------------------------------- lista con desplazamiento

local BARRA = 20   -- ancho que ocupa la barra

local function Barra(L)
	local s = CreateFrame("Slider", nil, L)
	s:SetOrientation("VERTICAL")
	s:SetWidth(12)
	s:SetPoint("TOPRIGHT", -5, -14); s:SetPoint("BOTTOMRIGHT", -5, 14)
	s:SetMinMaxValues(0, 0); s:SetValueStep(1)
	local a, c, b = s:CreateTexture(nil, "BACKGROUND"), s:CreateTexture(nil, "BACKGROUND"), s:CreateTexture(nil, "BACKGROUND")
	Put(a, "sT", true); Put(b, "sB", true); Put(c, "sC")
	a:SetPoint("TOP"); b:SetPoint("BOTTOM"); c:SetPoint("TOPLEFT", a, "BOTTOMLEFT"); c:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT")
	s:SetThumbTexture(A.WHITE)
	local th = s:GetThumbTexture()
	th:SetWidth(8); th:SetHeight(24); th:SetAlpha(0)
	local x, y, z = s:CreateTexture(nil, "OVERLAY"), s:CreateTexture(nil, "OVERLAY"), s:CreateTexture(nil, "OVERLAY")
	Put(x, "tT", true); Put(z, "tB", true); Put(y, "tC")
	x:SetPoint("TOP", th, "TOP"); z:SetPoint("BOTTOM", th, "BOTTOM"); y:SetPoint("TOPLEFT", x, "BOTTOMLEFT"); y:SetPoint("BOTTOMRIGHT", z, "TOPRIGHT")
	local function flecha(n, p, rp, dy, paso)
		local f = CreateFrame("Button", nil, s)
		f:SetWidth(17); f:SetHeight(11); f:SetPoint(p, s, rp, 0, dy)
		f:SetNormalTexture(F.DIR .. "controls-basic"); Put(f:GetNormalTexture(), n)
		f:SetHighlightTexture(F.DIR .. "controls-basic"); Put(f:GetHighlightTexture(), n .. "2")
		f:SetScript("OnClick", function() L:Mover(paso) end)
	end
	flecha("sube", "BOTTOM", "TOP", 1, -1); flecha("baja", "TOP", "BOTTOM", -1, 1)
	s:SetScript("OnValueChanged", function(_, v)
		v = math.floor(v + 0.5)
		if v ~= L.off and not L.pintando then L.off = v; L:Refresh() end
	end)
	s.thumb = th
	return s
end

-- build(row) crea el contenido de cada fila; update(row, data, index) la rellena; lay(row) (opcional) recoloca sus columnas.
-- Las filas se crean según el alto: al agrandar la ventana salen más.
function W.List(parent, name, rowH, build, update, lay)
	local L = CreateFrame("Frame", name, parent)
	L.data, L.rows, L.off = {}, {}, 0
	local barra = Barra(L)
	L.barra = barra

	local function Fila(i)
		local r = CreateFrame("Button", nil, L)
		r:SetHeight(rowH)
		r:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
		r:SetPoint("RIGHT", L, "RIGHT", -BARRA, 0)
		r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		r.zebra = W.Flat(r, "BACKGROUND", 1, 0.85, 0.65, (i % 2 == 0) and 0.035 or 0)
		r.zebra:SetAllPoints(r)
		r.sel = r:CreateTexture(nil, "BORDER")
		Put(r.sel, "activa"); r.sel:SetAllPoints(r); r.sel:SetBlendMode("ADD"); r.sel:SetAlpha(0.75); r.sel:Hide()
		local hl = r:CreateTexture(nil, "HIGHLIGHT")
		Put(hl, "encima"); hl:SetAllPoints(r); hl:SetBlendMode("ADD"); hl:SetAlpha(0.7)
		build(r)
		if lay then lay(r) end
		L.rows[i] = r
		return r
	end
	-- sin columnas (categorías), la fila llega al borde cuando no hay barra
	function L:Ancho()
		local m = (lay or barra:IsShown()) and BARRA or 4
		for _, r in ipairs(self.rows) do if r.margen ~= m then r.margen = m; r:SetPoint("RIGHT", L, "RIGHT", -m, 0) end end
	end
	function L:Caben() return math.max(1, math.floor((self:GetHeight() + 0.5) / rowH)) end
	function L:SetData(data, keepScroll)
		self.data = data or {}
		if not keepScroll then self.off = 0 end
		self:Refresh()
	end
	function L:Mover(n) self.off = self.off + n; self:Refresh() end
	function L:Refresh()
		local caben, n = self:Caben(), #self.data
		local tope = math.max(0, n - caben)
		self.off = math.max(0, math.min(self.off, tope))   -- la lista puede haber encogido
		self.pintando = true
		if tope > 0 then
			barra.thumb:SetHeight(math.max(24, math.min(barra:GetHeight() - 10, barra:GetHeight() * caben / n)))
			barra:SetMinMaxValues(0, tope); barra:SetValue(self.off); barra:Show()
		else
			barra:SetMinMaxValues(0, 0); barra:SetValue(0); barra:Hide()
		end
		self:Ancho()
		self.pintando = nil
		for i = 1, math.max(caben, #self.rows) do
			local d = i <= caben and self.data[i + self.off] or nil
			local r = self.rows[i] or (d and Fila(i))
			if r then
				r.data = d
				if d then
					update(r, d, i + self.off)
					if d == self.selected then r.sel:Show() else r.sel:Hide() end
					r:Show()
					-- la fila cambió debajo del ratón (rueda, página nueva): su ficha también
					if self.ficha == r and r:GetScript("OnEnter") and r:IsMouseOver() then r:GetScript("OnEnter")(r) end
				else
					r:Hide()
				end
			end
		end
		self:Ancho()
	end
	function L:Select(d) self.selected = d; self:Refresh() end
	function L:Recolocar() if lay then for _, r in ipairs(self.rows) do lay(r) end end end
	L:EnableMouseWheel(true)
	L:SetScript("OnMouseWheel", function(self, d) self:Mover(-d * 3) end)
	L:SetScript("OnSizeChanged", function(self) self:Recolocar(); self:Refresh() end)
	return L
end

-- ---------------------------------------------------------------- tabla: cabecera + lista

-- cols = { { text, width = n | flex = true, key = "precio", just = "RIGHT", objeto = true }, ... }
-- r.c[i] es el texto de cada columna; la columna «objeto» lleva r.icon, r.name, r.sub y r.star.
-- opts: rowH, build(row), update(row, data, i), onSort(key)
function W.Table(parent, name, cols, opts)
	local T = {}
	local h = CreateFrame("Frame", nil, parent)
	h:SetHeight(26)
	h:SetPoint("TOPLEFT", 2, -2); h:SetPoint("TOPRIGHT", -2, -2)
	local bg = h:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture(A.WHITE); bg:SetAllPoints(h)
	bg:SetGradientAlpha("VERTICAL", 0.09, 0.06, 0.04, 1, 0.21, 0.145, 0.09, 1)
	local pie = W.Flat(h, "BORDER", W.BRONCE[1], W.BRONCE[2], W.BRONCE[3], 1)
	pie:SetPoint("BOTTOMLEFT"); pie:SetPoint("BOTTOMRIGHT"); pie:SetHeight(1)
	h.cols = {}
	for i, c in ipairs(cols) do
		local b = CreateFrame("Button", nil, h)
		b:SetHeight(25)
		b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
		b.fs:SetText(c.text)
		b.fs:SetPoint(c.just or "LEFT", c.just == "RIGHT" and -8 or c.just == "CENTER" and 0 or 8, 0)
		b.arrow = b:CreateTexture(nil, "OVERLAY")
		Put(b.arrow, "baja"); b.arrow:SetWidth(12); b.arrow:SetHeight(8)
		if c.just == "RIGHT" then b.arrow:SetPoint("RIGHT", b.fs, "LEFT", -4, 0) else b.arrow:SetPoint("LEFT", b.fs, "RIGHT", 4, 0) end
		b.arrow:Hide()
		if i > 1 then
			local s = W.Flat(b, "ARTWORK", W.BRONCE[1], W.BRONCE[2], W.BRONCE[3], 0.6)
			s:SetPoint("TOPLEFT", 0, -5); s:SetPoint("BOTTOMLEFT", 0, 5); s:SetWidth(1)
		end
		if c.key and opts.onSort then
			local hl = b:CreateTexture(nil, "HIGHLIGHT"); Put(hl, "encima"); hl:SetAllPoints(b); hl:SetBlendMode("ADD")
			b:SetScript("OnClick", function() PlaySound("igMainMenuOptionCheckBoxOn"); opts.onSort(c.key) end)
		end
		h.cols[i] = b
	end
	function T:SetSort(key, asc)
		for i, b in ipairs(h.cols) do
			if cols[i].key and cols[i].key == key then Put(b.arrow, asc and "sube" or "baja"); b.arrow:Show() else b.arrow:Hide() end
		end
	end

	local rowH = opts.rowH
	local tamIcono = math.min(34, rowH - 6)
	local function build(r)
		r.c = {}
		for i, c in ipairs(cols) do
			if c.objeto then
				r.icoF = CreateFrame("Frame", nil, r)
				r.icoF:SetWidth(tamIcono); r.icoF:SetHeight(tamIcono)
				r.borde = r.icoF:CreateTexture(nil, "BACKGROUND")
				r.borde:SetTexture(A.WHITE); r.borde:SetPoint("TOPLEFT", -1, 1); r.borde:SetPoint("BOTTOMRIGHT", 1, -1)
				r.icon = r.icoF:CreateTexture(nil, "ARTWORK")
				r.icon:SetAllPoints(r.icoF); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
				r.num = r.icoF:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
				r.num:SetPoint("BOTTOMRIGHT", 0, 1)
				r.star = r.icoF:CreateTexture(nil, "OVERLAY")
				r.star:SetTexture(M .. "estrella_on"); r.star:SetWidth(16); r.star:SetHeight(16)
				r.star:SetPoint("TOPLEFT", -6, 6); r.star:Hide()
				r.name = W.Text(r, "GameFontNormal"); r.name:SetHeight(14)
				r.sub = W.Text(r, "GameFontDisableSmall"); r.sub:SetHeight(12)
				r:SetScript("OnEnter", function(self)
					T.list.ficha = self
					local g = self.data
					if g and g.link then 
						-- a la izquierda del icono, para no tapar el nombre ni el precio
						GameTooltip:SetOwner(self.icoF, "ANCHOR_NONE"); GameTooltip:SetPoint("TOPRIGHT", self.icoF, "TOPLEFT", -8, 4)
						GameTooltip:SetHyperlink(g.link); GameTooltip:Show()
					end
				end)
				r:SetScript("OnLeave", function() T.list.ficha = nil; GameTooltip:Hide() end)
			else
				r.c[i] = W.Text(r, "GameFontHighlightSmall")
				r.c[i]:SetJustifyH(c.just or "LEFT"); r.c[i]:SetHeight(14)
			end
		end
		if opts.build then opts.build(r) end
	end
	local function lay(r)
		for i, c in ipairs(cols) do
			if c.objeto then
				r.icoF:SetPoint("LEFT", c.x + 8, 0)
				local dos = rowH >= 32
				r.name:SetPoint("LEFT", c.x + tamIcono + 18, dos and 7 or 0); r.name:SetWidth(math.max(10, c.w - tamIcono - 26))
				r.sub:SetPoint("LEFT", c.x + tamIcono + 18, -8); r.sub:SetWidth(math.max(10, c.w - tamIcono - 26))
			else
				r.c[i]:SetPoint("LEFT", c.x + 8, 0); r.c[i]:SetWidth(math.max(10, c.w - 16))
			end
		end
	end
	-- reparte el ancho: las columnas fijas el suyo y la flexible lo que queda
	local function Reparto(w)
		local fijo, x = 0, 0
		for _, c in ipairs(cols) do fijo = fijo + (c.width or 0) end
		for i, c in ipairs(cols) do
			c.x, c.w = x, c.width or math.max(80, w - fijo)
			h.cols[i]:SetPoint("TOPLEFT", x, 0); h.cols[i]:SetWidth(c.w)
			x = x + c.w
		end
	end
	Reparto(math.max(1, parent:GetWidth() - 4 - BARRA))

	local L = W.List(parent, name, rowH, build, opts.update, lay)
	L:SetPoint("TOPLEFT", 2, -29); L:SetPoint("BOTTOMRIGHT", -2, 3)
	L:SetScript("OnSizeChanged", function(self, w) Reparto(math.max(1, (w or self:GetWidth()) - BARRA)); self:Recolocar(); self:Refresh() end)
	T.list, T.header = L, h
	T.empty = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	T.empty:SetPoint("TOP", 0, -90); T.empty:SetPoint("LEFT", 40, 0); T.empty:SetPoint("RIGHT", -40, 0); T.empty:Hide()
	return T
end

--- Rellena la parte «objeto» de una fila.
function W.Objeto(r, tex, nombre, calidad, sub, num)
	r.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
	local cr, cg, cb = A.QualityColor(calidad)
	r.borde:SetVertexColor(cr * 0.85, cg * 0.85, cb * 0.85, 1)
	r.name:SetText(nombre or "?"); r.name:SetTextColor(cr, cg, cb)
	r.sub:SetText(sub or "")
	r.num:SetText(num and num > 1 and num or "")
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
		t:SetTexture(1, 0.72, 0.25, 0.85)
		t:SetWidth(bw)
		t:SetPoint("BOTTOMLEFT", (i - 1) * (bw + 1), 0)
		t:SetHeight(1)
		f.bars[i] = t
	end
	function f:SetValues(vals)
		self.vals = vals
		if not vals then self:Hide(); return end
		local mx, mn = 0, math.huge
		for _, v in ipairs(vals) do if v then mx = math.max(mx, v); mn = math.min(mn, v) end end
		self.mn, self.mx = mn, mx
		for i, t in ipairs(self.bars) do
			local v = vals[i]
			if v and mx > 0 then
				local k = (mx == mn) and 0.6 or (0.15 + 0.85 * (v - mn) / (mx - mn))
				t:SetHeight(math.max(1, k * h)); t:SetAlpha(i == #self.bars and 1 or 0.7)
			else
				t:SetHeight(1); t:SetAlpha(0.15)
			end
		end
		self:Show()
	end
	f:EnableMouse(true)
	f:SetScript("OnEnter", function(self)
		if not self.vals or self.mx == 0 then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Precio de los últimos " .. #self.bars .. " días")
		GameTooltip:AddDoubleLine("Más bajo", A.Money(self.mn, true), 0.8, 0.8, 0.8); GameTooltip:AddDoubleLine("Más alto", A.Money(self.mx, true), 0.8, 0.8, 0.8)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", GameTooltip_Hide)
	return f
end

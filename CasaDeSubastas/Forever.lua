--[[ Casa de Subastas - Forever.lua (WoW 3.3.5a)
     Diseño Forever (el de Centinela Forever / DragonUI), igual que el resto de addons de la comunidad:
     marco de metal y fondo de roca, botones rojos de tres piezas, cajas con el marco interior dorado y casillas finas.
     Usa el kit de Centinela Forever; sin él, o con /subastas diseño propio, se queda el diseño de siempre.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local W = A.W
local WHITE = "Interface\\Buttons\\WHITE8X8"
local ROCK = "Interface\\AddOns\\Centinela_Forever\\Textures\\UI\\ui-background-rock"

local function Kit()
	local a = _G.Centinela_Forever
	return a and a.ForeverUI and a.ForeverAtlas and a or nil
end
function A.ForeverOn() return Kit() ~= nil and not (A.db and A.db.forever == false) end
local On = A.ForeverOn

local function Put(t, name)
	local a = Kit()
	local e = a and (a.ForeverAtlas[name] or (a.atlasinfo and a.atlasinfo[name]))
	if e then t:SetTexture(e[1]); t:SetTexCoord(e[4], e[5], e[6], e[7]) end
	return e
end

-- ---------------------------------------------------------------- botones rojos

local function Paint(b, pressed)
	if not b.fvL then return end
	local suf = pressed and "-pressed" or ""
	local h = b:GetHeight() or 22
	local l = Put(b.fvL, "128-redbutton-left" .. suf)
	local r = Put(b.fvR, "128-redbutton-right" .. suf)
	Put(b.fvC, "_128-redbutton-center" .. suf)
	if l and r then
		local s = h / 128
		local lw, rw = l[2] * s, r[2] * s
		local w = b:GetWidth() or 100
		if lw + rw > w then lw, rw = w / 2, w / 2 end
		b.fvL:SetWidth(math.max(1, lw)); b.fvR:SetWidth(math.max(1, rw))
	end
	local off = b:IsEnabled() ~= 1 and b:IsEnabled() ~= true
	for _, t in ipairs({ b.fvL, b.fvR, b.fvC }) do t:SetDesaturated(off and true or false) end
end
local function Red(b)
	if b.fvL then return end
	b.fvL = b:CreateTexture(nil, "BACKGROUND", nil, 2)
	b.fvR = b:CreateTexture(nil, "BACKGROUND", nil, 2)
	b.fvC = b:CreateTexture(nil, "BACKGROUND", nil, 2)
	b.fvL:SetPoint("TOPLEFT"); b.fvL:SetPoint("BOTTOMLEFT")
	b.fvR:SetPoint("TOPRIGHT"); b.fvR:SetPoint("BOTTOMRIGHT")
	b.fvC:SetPoint("TOPLEFT", b.fvL, "TOPRIGHT"); b.fvC:SetPoint("BOTTOMRIGHT", b.fvR, "BOTTOMLEFT")
	Paint(b)
	b:HookScript("OnMouseDown", function(self) Paint(self, self:IsEnabled() == 1) end)
	b:HookScript("OnMouseUp", function(self) Paint(self) end)
	b:HookScript("OnSizeChanged", function(self) Paint(self) end)
	b:HookScript("OnShow", function(self) Paint(self) end)
end

local button = W.Button
function W.Button(parent, text, w, h, kind, name)
	local b = button(parent, text, w, h, kind, name)
	if not On() then return b end
	-- botón común de la comunidad Wargames: rojo para comprar y vender, oscuro para el resto
	local K = Kit().ForeverUI
	if K.CenSkin then
		for _, g in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do local t = b[g](b); if t then t:SetAlpha(0) end end
		if b.bg and b.bg.SetColor then b.bg:SetColor(1, 1, 1, 0) end
		if kind ~= "rojo" then b:SetScript("OnMouseDown", nil); b:SetScript("OnMouseUp", nil) end
		K.CenSkin(b, kind == "rojo" and "red" or "dark", b:GetFontString())
		return b
	end
	if kind == "rojo" then
		local FUI = Kit().ForeverUI
		if FUI.SkinButton then pcall(FUI.SkinButton, b) end
	else
		if b.bg and b.bg.SetColor then b.bg:SetColor(1, 1, 1, 0) end
		-- el oscuro vuelve a pintar su fondo al soltar: se queda transparente
		b:SetScript("OnMouseDown", nil); b:SetScript("OnMouseUp", nil)
		Red(b)
	end
	return b
end

-- ---------------------------------------------------------------- cajas, casillas y pestañas

local inset = W.Inset
function W.Inset(f, alpha)
	local bg = inset(f, alpha)
	if On() and not f.fvInset then
		local NS = _G.Centinela_Forever_NineSlice
		local lay = NS and NS.GetLayout and NS.GetLayout("InsetFrameTemplate")
		if lay then
			local l = CreateFrame("Frame", nil, f)
			l:SetAllPoints(f); l:SetFrameLevel(f:GetFrameLevel() + 1)
			if pcall(NS.ApplyLayout, l, lay) then f.fvInset = l end
		end
		bg:SetVertexColor(0.02, 0.018, 0.016, math.min(0.92, (alpha or 0.85) + 0.05))
	end
	return bg
end

local check = W.Check
function W.Check(parent, name, label, onClick)
	local c = check(parent, name, label, onClick)
	if On() then
		local n, k = c:GetNormalTexture(), c:GetCheckedTexture()
		if n then Put(n, "checkbox-minimal") end
		if k then Put(k, "checkmark-minimal") end
		local p = c:GetPushedTexture(); if p then p:SetAlpha(0) end
	end
	return c
end

local tab = W.Tab
function W.Tab(parent, text, w)
	local t = tab(parent, text, w)
	if not On() then return t end
	t.bg:SetColor(1, 1, 1, 0)
	local K = Kit().ForeverUI
	if K.CenSkin then
		K.CenSkin(t, "dark", t.fs or (t.GetFontString and t:GetFontString()))
		local sel = t.SetSelected
		function t:SetSelected(on) sel(self, on); self.bg:SetColor(1, 1, 1, 0); self:CenStyle(on and "red" or "dark") end
		return t
	end
	Red(t)
	local sel = t.SetSelected
	function t:SetSelected(on)
		sel(self, on)
		self.bg:SetColor(1, 1, 1, 0)
		for _, x in ipairs({ self.fvL, self.fvR, self.fvC }) do x:SetDesaturated(not on) end
	end
	return t
end

-- ---------------------------------------------------------------- la ventana: metal y roca

local metal = W.MetalBorder
function W.MetalBorder(f, thick, layer)
	if not On() then return metal(f, thick, layer) end
	local FUI = Kit().ForeverUI
	-- ventanitas (el filtro): caja de opciones de Forever, sin barra de título
	if (thick or 8) < 7 then
		if FUI.AttachBoxBorder then pcall(FUI.AttachBoxBorder, f, { 0.035, 0.032, 0.03, 0.97 }) else metal(f, thick, layer) end
		return
	end
	local rock = f:CreateTexture(nil, "BORDER", nil, 2)
	rock:SetTexture(ROCK)
	if rock.SetHorizTile then rock:SetHorizTile(true); rock:SetVertTile(true) end
	rock:SetPoint("TOPLEFT", 7, -18); rock:SetPoint("BOTTOMRIGHT", -3, 3)
	local shade = f:CreateTexture(nil, "BORDER", nil, 3)
	shade:SetTexture(WHITE); shade:SetVertexColor(0, 0, 0, 0.4); shade:SetAllPoints(rock)
	local streaks = f:CreateTexture(nil, "BORDER", nil, 4)
	if Put(streaks, "_UI-Frame-TopTileStreaks") then
		if streaks.SetHorizTile then streaks:SetHorizTile(true) end
		streaks:SetPoint("TOPLEFT", 7, -18); streaks:SetPoint("TOPRIGHT", -3, -18); streaks:SetHeight(43)
	end
	local l = CreateFrame("Frame", nil, f)
	l:SetAllPoints(f); l:SetFrameLevel(f:GetFrameLevel() + 6)
	pcall(FUI.ApplyNineSlice, l, "metalframe", "BORDER")
	f.fvMetal = l
end

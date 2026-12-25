--[[ Casa de Subastas - Frame.lua: ventana principal, pestañas, dinero y línea de estado ]]
local _, ns = ...
local A = ns.A
local W = A.W
local M = A.MEDIA

A.views = {}
local TITULOS = { comprar = "Ver subastas", vender = "Vender", subastas = "Mis subastas" }
local ORDEN = { "comprar", "vender", "subastas" }
local NOMBRES = { comprar = "Comprar", vender = "Vender", subastas = "Subastas" }

local WIDTH, HEIGHT = 840, 560

-- (1.1.1) letra y escala de la ventana (Letra.lua, botón «Aa»): CasaDeSubastasDB.letra = { font, letra, escala }
local LT = ns.Letra
LT:Init(function()
	if not A.db then return nil end
	A.db.letra = A.db.letra or {}
	return A.db.letra
end)
LT:Add("CasaDeSubastasFrame", { escala = true })
LT:Add("CasaDeSubastasFiltro")

function A.Build()
	if A.Main then return end
	local f = CreateFrame("Frame", "CasaDeSubastasFrame", UIParent)
	A.Main = f
	f:SetWidth(WIDTH); f:SetHeight(HEIGHT)
	f:SetFrameStrata("MEDIUM")
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:Hide()
	tinsert(UISpecialFrames, "CasaDeSubastasFrame")

	local p = A.db.pos
	if p then f:SetPoint(p[1], UIParent, p[1], p[2], p[3]) else f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -104) end

	-- fondo de piedra repetido
	local bg = f:CreateTexture(nil, "BORDER")
	bg:SetTexture(M .. "fondo")
	bg:SetPoint("TOPLEFT", 4, -4); bg:SetPoint("BOTTOMRIGHT", -4, 4)
	bg:SetTexCoord(0, (WIDTH - 8) / 256, 0, (HEIGHT - 8) / 256)

	-- sombra exterior
	local sh = f:CreateTexture(nil, "BACKGROUND")
	sh:SetTexture(0, 0, 0, 0.45)
	sh:SetPoint("TOPLEFT", -6, 6); sh:SetPoint("BOTTOMRIGHT", 6, -6)

	-- barra de título
	local tb = CreateFrame("Frame", nil, f)
	tb:SetPoint("TOPLEFT", 6, -6); tb:SetPoint("TOPRIGHT", -6, -6); tb:SetHeight(24)
	local tbg = tb:CreateTexture(nil, "BACKGROUND")
	tbg:SetAllPoints(tb); tbg:SetTexture(M .. "cab")
	tb:EnableMouse(true)
	tb:RegisterForDrag("LeftButton")
	tb:SetScript("OnDragStart", function() f:StartMoving() end)
	tb:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		local x, y = f:GetLeft(), f:GetTop() - UIParent:GetHeight()
		A.db.pos = { "TOPLEFT", x, y }
	end)
	local title = tb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("CENTER", 0, 0)
	local logo = tb:CreateTexture(nil, "OVERLAY"); logo:SetTexture(M .. "Logo")
	logo:SetWidth(22); logo:SetHeight(22); logo:SetPoint("RIGHT", title, "LEFT", -6, 0)
	f.title = title

	W.MetalBorder(f, 7)

	-- retrato del personaje con aro dorado
	local pf = CreateFrame("Frame", nil, f)
	pf:SetFrameLevel(f:GetFrameLevel() + 10)
	pf:SetWidth(70); pf:SetHeight(70)
	pf:SetPoint("TOPLEFT", f, "TOPLEFT", -14, 14)
	local portrait = pf:CreateTexture(nil, "ARTWORK")
	portrait:SetWidth(58); portrait:SetHeight(58)
	portrait:SetPoint("CENTER")
	local ring = pf:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(M .. "aro"); ring:SetAllPoints(pf)
	f.portrait = portrait

	-- cerrar
	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", f, "TOPRIGHT", 5, 5)
	close:SetFrameLevel(f:GetFrameLevel() + 10)

	-- vista clásica (Blizzard)
	local clas = W.Button(tb, "Clásica", 104, 20, "oscuro")
	clas:SetPoint("LEFT", tb, "LEFT", 60, 0)
	clas:SetScript("OnClick", function() A.MostrarClasica() end)
	clas:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("Vista clásica")
		GameTooltip:AddLine("Abre la casa de subastas de Blizzard (con Auctionator si lo tienes).", 1, 1, 1, true)
		GameTooltip:AddLine("Desde allí, el botón «Vista moderna» te trae de vuelta.", 0.7, 0.7, 0.7, true)
		GameTooltip:Show()
	end)
	clas:SetScript("OnLeave", GameTooltip_Hide)
	local aa = LT:Button(tb, { acento = { 1, 0.82, 0 }, fondo = { 0.08, 0.07, 0.06 }, panel = { 0.05, 0.045, 0.04 } }, true, "Letra y tamaño de la Casa de Subastas")
	aa:SetPoint("RIGHT", tb, "RIGHT", -26, 0)

	-- zona de contenido
	local content = CreateFrame("Frame", nil, f)
	content:SetPoint("TOPLEFT", 10, -32)
	content:SetPoint("BOTTOMRIGHT", -10, 36)
	f.content = content

	-- pie: dinero y estado
	local moneyBox = CreateFrame("Frame", nil, f)
	moneyBox:SetPoint("BOTTOMLEFT", 10, 9); moneyBox:SetWidth(184); moneyBox:SetHeight(22)
	W.Inset(moneyBox, 0.9)
	local money = moneyBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	money:SetPoint("RIGHT", -6, 0)
	f.money = money

	local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("LEFT", moneyBox, "RIGHT", 12, 0)
	status:SetPoint("RIGHT", f, "RIGHT", -150, 0)
	status:SetJustifyH("LEFT")
	f.status = status

	local db = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	db:SetPoint("BOTTOMRIGHT", -14, 15)
	f.dbText = db

	-- pestañas
	f.tabs = {}
	local prev
	for i, key in ipairs(ORDEN) do
		local t = W.Tab(f, NOMBRES[key], 100)
		if prev then t:SetPoint("TOPLEFT", prev, "TOPRIGHT", 6, 0) else t:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 18, 3) end
		t:SetScript("OnClick", function() PlaySound("igCharacterInfoTab"); A.Select(key) end)
		f.tabs[key] = t
		prev = t
	end

	f:SetScript("OnShow", function(self)
		SetPortraitTexture(self.portrait, "player")
		A.UpdateMoney()
		A.UpdateDBText()
		A.Select(A.current or "comprar")
		PlaySound("AuctionWindowOpen")
	end)
	f:SetScript("OnHide", function()
		if A.Query then A.Query:Cancel() end
		PlaySound("AuctionWindowClose")
		A.AlCerrarVentana()
	end)
	f:SetScript("OnEvent", function(self, event)
		if event == "PLAYER_MONEY" then A.UpdateMoney() end
	end)
	f:RegisterEvent("PLAYER_MONEY")

	-- las vistas se construyen en sus archivos
	for _, key in ipairs(ORDEN) do
		local v = CreateFrame("Frame", nil, content)
		v:SetAllPoints(content)
		v:Hide()
		A.views[key] = v
		if A["Build_" .. key] then A["Build_" .. key](v) end
	end
end

function A.Select(key)
	A.current = key
	A.Main.title:SetText(TITULOS[key] or "")   -- antes de mostrar la vista: Subastas lo cambia a «Mis pujas»
	for k, t in pairs(A.Main.tabs) do t:SetSelected(k == key) end
	for k, v in pairs(A.views) do if k ~= key then v:Hide() end end
	if A.views[key] then A.views[key]:Show() end
end

function A.UpdateMoney()
	if A.Main then A.Main.money:SetText(A.Money(GetMoney())) end
end

function A.SetStatus(txt, color)
	if not A.Main then return end
	A.Main.status:SetText(txt or "")
	if color then A.Main.status:SetTextColor(unpack(color)) else A.Main.status:SetTextColor(1, 1, 1) end
end

function A.UpdateDBText()
	if not A.Main then return end
	local n, t = A.NumObjetosBD(), A.db and A.db.ultimoEscaneo
	if n > 0 then
		local hace = t and math.floor((time() - t) / 3600)
		A.Main.dbText:SetText("Mercado: " .. n .. " precios" .. (hace and (hace < 1 and " · escaneo de hace menos de 1 h" or (" · escaneo de hace " .. hace .. " h")) or ""))
	else
		A.Main.dbText:SetText("|cffffd100Sin precios: haz un escaneo completo|r")
	end
end

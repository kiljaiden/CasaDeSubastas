--[[ Casa de Subastas - Frame.lua: ventana principal, pestañas, dinero y línea de estado
     (2.0) Más grande (1180 × 720), se agranda por la esquina, y con el marco Forever de bronce. ]]
local _, ns = ...
local A = ns.A
local W, F = A.W, A.F
local M = A.MEDIA

A.views = {}
local TITULOS = { comprar = "Casa de subastas", vender = "Vender", subastas = "Mis subastas" }
local ORDEN = { "comprar", "vender", "subastas" }
local NOMBRES = { comprar = "Comprar", vender = "Vender", subastas = "Mis subastas" }

local WIDTH, HEIGHT = 1180, 720
local MINW, MINH, MAXW, MAXH = 960, 580, 1600, 1000

-- (1.1.1) letra y escala de la ventana (Letra.lua, botón «Aa»): CasaDeSubastasDB.letra = { font, letra, escala }
local LT = ns.Letra
LT:Init(function()
	if not A.db then return nil end
	A.db.letra = A.db.letra or {}
	return A.db.letra
end)
LT:Add("CasaDeSubastasFrame", { escala = true })

local function Ayuda(b, titulo, ...)
	local t = { ... }
	b:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine(titulo)
		for _, l in ipairs(t) do GameTooltip:AddLine(l, 1, 1, 1, true) end
		GameTooltip:Show()
	end)
	b:HookScript("OnLeave", GameTooltip_Hide)
end
A.Ayuda = Ayuda

--- Pone el tamaño y el sitio guardados, sin pasarse nunca de la pantalla.
function A.Colocar()
	local f = A.Main
	local k = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
	local pw, ph = UIParent:GetWidth() * k, UIParent:GetHeight() * k
	local mw, mh = math.min(MAXW, pw - 20), math.min(MAXH, ph - 60)   -- 60: título y pestañas
	f:SetMinResize(math.min(MINW, mw), math.min(MINH, mh)); f:SetMaxResize(mw, mh)
	local t, p = A.db.tam, A.db.pos
	f:SetWidth(math.min(mw, t and t[1] or WIDTH)); f:SetHeight(math.min(mh, t and t[2] or HEIGHT))
	f:ClearAllPoints()
	if p and type(p[1]) == "number" then f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", p[1], p[2]) else f:SetPoint("CENTER", 0, 10) end
end

local function Guardar(f)
	local k = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
	A.db.pos = { f:GetLeft(), f:GetTop() - UIParent:GetHeight() * k }   -- en unidades de la ventana, tenga la escala que tenga
	A.db.tam = { math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5) }
end

function A.Build()
	if A.Main then return end
	local f = CreateFrame("Frame", "CasaDeSubastasFrame", UIParent)
	A.Main = f
	f:SetWidth(WIDTH); f:SetHeight(HEIGHT)
	f:SetPoint("CENTER")
	f:SetFrameStrata("HIGH")   -- por encima de las barras de acción y los marcos
	f:SetToplevel(true)
	f:EnableMouse(true)
	f:SetMovable(true); f:SetResizable(true)
	f:SetClampedToScreen(true)
	f:SetClampRectInsets(-14, 6, 14, -32)
	f:Hide()
	tinsert(UISpecialFrames, "CasaDeSubastasFrame")

	F.Fondo(f, "roca", "BACKGROUND", 0.62, 0.56, 0.5, 1, 3)

	-- el marco va en un hijo para quedar por encima del contenido
	local marco = CreateFrame("Frame", nil, f)
	marco:SetAllPoints(f); marco:SetFrameLevel(f:GetFrameLevel() + 6)
	F.Marco(marco, "m", 1, 8, 16, 2, 8)

	-- barra de título
	local tb = CreateFrame("Frame", nil, f)
	tb:SetFrameLevel(f:GetFrameLevel() + 8)
	tb:SetPoint("TOPLEFT", 6, 0); tb:SetPoint("TOPRIGHT", -6, 0); tb:SetHeight(22)
	tb:EnableMouse(true)
	tb:RegisterForDrag("LeftButton")
	tb:SetScript("OnDragStart", function() f:StartMoving() end)
	tb:SetScript("OnDragStop", function() f:StopMovingOrSizing(); Guardar(f); A.Colocar() end)
	local title = tb:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	title:SetPoint("CENTER", 0, 0)
	f.title = title

	-- retrato del personaje con aro dorado
	local pf = CreateFrame("Frame", nil, f)
	pf:SetFrameLevel(f:GetFrameLevel() + 10)
	pf:SetWidth(72); pf:SetHeight(72)
	pf:SetPoint("TOPLEFT", f, "TOPLEFT", -14, 16)
	local portrait = pf:CreateTexture(nil, "ARTWORK")
	portrait:SetWidth(60); portrait:SetHeight(60)
	portrait:SetPoint("CENTER")
	local ring = pf:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(M .. "aro"); ring:SetAllPoints(pf)
	f.portrait = portrait

	local close = F.Cerrar(tb, 24)
	close:SetPoint("RIGHT", tb, "RIGHT", 5, 0)
	close:SetScript("OnClick", function() f:Hide() end)

	local aa = LT:Button(tb, { acento = { 1, 0.82, 0 }, fondo = { 0.08, 0.055, 0.035 }, panel = { 0.05, 0.04, 0.03 } }, true, "Letra y tamaño de la Casa de Subastas")
	aa:SetHeight(18); aa:SetPoint("RIGHT", close, "LEFT", -4, 0)

	-- vista clásica (Blizzard)
	local clas = W.Button(tb, "Vista clásica", 104, 18, "oscuro")
	clas:GetFontString():SetFontObject("GameFontNormalSmall")
	clas:SetPoint("RIGHT", aa, "LEFT", -8, 0)
	clas:SetScript("OnClick", function() A.MostrarClasica() end)
	Ayuda(clas, "Vista clásica", "Abre la casa de subastas de Blizzard (con Auctionator si lo tienes).", "Desde allí, el botón «Vista moderna» te trae de vuelta.")

	-- zona de contenido
	local content = CreateFrame("Frame", nil, f)
	content:SetPoint("TOPLEFT", 16, -30)
	content:SetPoint("BOTTOMRIGHT", -12, 40)
	f.content = content

	-- pie: dinero, estado y precios guardados
	local moneyBox = CreateFrame("Frame", nil, f)
	moneyBox:SetPoint("BOTTOMLEFT", 16, 11); moneyBox:SetWidth(210); moneyBox:SetHeight(24)
	W.Inset(moneyBox, 0.95)
	local money = moneyBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	money:SetPoint("RIGHT", -8, 0)
	f.money = money

	local db = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	db:SetPoint("BOTTOMRIGHT", -30, 16); db:SetJustifyH("RIGHT")
	f.dbText = db

	local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	status:SetPoint("LEFT", moneyBox, "RIGHT", 14, 0)
	status:SetPoint("RIGHT", db, "LEFT", -14, 0)
	status:SetHeight(14)
	status:SetJustifyH("LEFT")
	f.status = status

	-- agrandar por la esquina
	local grip = CreateFrame("Button", nil, f)
	grip:SetFrameLevel(f:GetFrameLevel() + 12)
	grip:SetWidth(16); grip:SetHeight(16); grip:SetPoint("BOTTOMRIGHT", -5, 5)
	grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
	grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
	grip:SetScript("OnMouseDown", function() f:StartSizing("BOTTOMRIGHT") end)
	grip:SetScript("OnMouseUp", function() f:StopMovingOrSizing(); Guardar(f); A.Colocar() end)
	grip:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	grip:SetScript("OnClick", function(_, b) if b == "RightButton" then A.db.tam = nil; A.Colocar() end end)
	Ayuda(grip, "Tamaño de la ventana", "Arrastra para agrandarla: salen más filas.", "Clic derecho: tamaño normal.")

	-- pestañas
	f.tabs = {}
	local prev
	for _, key in ipairs(ORDEN) do
		local t = W.Tab(f, NOMBRES[key])
		if prev then t:SetPoint("TOPLEFT", prev, "TOPRIGHT", 5, 0) else t:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 20, 1) end
		t:SetScript("OnClick", function() PlaySound("igCharacterInfoTab"); A.Select(key) end)
		f.tabs[key] = t
		prev = t
	end

	f:SetScript("OnShow", function(self)
		A.Colocar()
		SetPortraitTexture(self.portrait, "player")
		A.UpdateMoney()
		A.UpdateDBText()
		A.Select(A.current or "comprar")
		PlaySound("AuctionWindowOpen")
	end)
	f:SetScript("OnHide", function(self)
		self:StopMovingOrSizing()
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
	if A.current ~= key and not A.Scan.activo and not A.Query:Busy() then A.SetStatus("") end
	A.current = key
	A.Main.title:SetText(TITULOS[key] or "")   -- antes de mostrar la vista: Mis subastas lo cambia a «Mis pujas»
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
		local txt = hace and (hace < 1 and "hace menos de 1 h" or hace < 48 and "hace " .. hace .. " h" or "hace " .. math.floor(hace / 24) .. " días")
		A.Main.dbText:SetText(n .. " precios guardados" .. (txt and " · escaneo " .. txt or ""))
	else
		A.Main.dbText:SetText("|cffffd100Sin precios: haz un escaneo completo (botón Filtro)|r")
	end
end

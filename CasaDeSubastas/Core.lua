--[[ Casa de Subastas - Core.lua (WoW 3.3.5a)
     Núcleo: datos guardados, dinero, precios (propios; Auctionator solo de respaldo) y cambio entre la vista moderna y la clásica.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local ADDON, ns = ...
local A = {}
ns.A = A
_G.CasaDeSubastas = A

A.MEDIA = "Interface\\AddOns\\CasaDeSubastas\\Media\\"
A.WHITE = "Interface\\Buttons\\WHITE8X8"

local DEFAULTS = {
	clasico = false,       -- abrir la subasta de Blizzard/Auctionator en vez de la moderna
	paginas = 10,          -- páginas (de 50) que lee cada búsqueda
	rebaja = 1,            -- cobre por debajo del más barato al vender
	duracion = 2,          -- 1 = 12 h, 2 = 24 h, 3 = 48 h
	favoritos = {},        -- [clave] = { n = nombre, l = enlace }
	filtro = { minNivel = nil, maxNivel = nil, usables = false, calidades = { true, true, true, true, true, true, true, true }, soloCompra = false },
	pos = nil,             -- { x, y } de la esquina de arriba a la izquierda
	tam = nil,             -- { ancho, alto }
}

local function Merge(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			if type(v) == "table" then dst[k] = {}; Merge(dst[k], v) else dst[k] = v end
		elseif type(v) == "table" and type(dst[k]) == "table" then
			Merge(dst[k], v)
		end
	end
end

-- ---------------------------------------------------------------- dinero

local GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"
local SILVER = "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t"
local COPPER = "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t"

-- 12g 40s 05c con iconos; corto = sin partes a cero por la derecha
function A.Money(c, corto)
	if not c then return "|cff808080—|r" end
	c = math.floor(c + 0.5)
	local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
	local t = {}
	if g > 0 then t[#t + 1] = "|cffffffff" .. g .. "|r" .. GOLD end
	if s > 0 or (g > 0 and not corto) then t[#t + 1] = "|cffffffff" .. s .. "|r" .. SILVER end
	if k > 0 or (not corto) or (g == 0 and s == 0) then t[#t + 1] = "|cffffffff" .. k .. "|r" .. COPPER end
	return table.concat(t, " ")
end

-- ---------------------------------------------------------------- objetos

-- Clave de agrupación: id del objeto + sufijo aleatorio ("de la Ballena"...)
function A.ItemKey(link)
	if not link then return nil end
	local id, suf = link:match("item:(%-?%d+):%-?%d+:%-?%d+:%-?%d+:%-?%d+:%-?%d+:(%-?%d+)")
	if id then return id .. ":" .. suf end
	return link:match("item:(%-?%d+)")
end

function A.ItemId(link)
	return link and tonumber(link:match("item:(%-?%d+)"))
end

A.TIEMPO = { "Corto", "Medio", "Largo", "Muy largo" }
A.TIEMPO_LARGO = { "Corto (menos de 30 min)", "Medio (30 min - 2 h)", "Largo (2 - 12 h)", "Muy largo (más de 12 h)" }

function A.QualityColor(q)
	local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

-- ---------------------------------------------------------------- Auctionator

function A.HayAuctionator()
	return type(_G.Atr_GetAuctionBuyout) == "function"
end

-- Precio de mercado según la base de Auctionator (por unidad)
function A.PrecioMercado(nameOrLink)
	if not nameOrLink then return nil end
	-- (1.1) primero la base propia (Scan.lua); Auctionator solo si no hay dato propio
	local nombre = nameOrLink:match("%[(.-)%]") or nameOrLink
	-- (2.0) segundo valor: true si el precio es de días anteriores, que es con lo que vale comparar lo de hoy
	local own, previo
	if A.PrecioPropio then own, previo = A.PrecioPropio(nombre) end
	if own and previo then return own, true end
	if A.HayAuctionator() then
		local ok, p = pcall(_G.Atr_GetAuctionBuyout, nameOrLink)
		if ok and type(p) == "number" and p > 0 then return p, true end
	end
	return own
end

-- Historial diario de Auctionator: lista de { día, precio } de los últimos "dias" días
function A.Historial(name, dias)
	local own = A.HistorialPropio and A.HistorialPropio(name, dias)
	if own then return own end
	local db = _G.gAtr_ScanDB
	if not name or type(db) ~= "table" or type(_G.Atr_GetScanDay_Today) ~= "function" then return nil end
	local e = db[name]
	if type(e) ~= "table" then return nil end
	local hoy = _G.Atr_GetScanDay_Today()
	local out, hay = {}, false
	for d = hoy - (dias or 14) + 1, hoy do
		local p = e["L" .. d] or e["H" .. d]
		out[#out + 1] = p or false
		if p then hay = true end
	end
	return hay and out or nil
end

function A.NumObjetosBD()
	if A.NumPropios and A.NumPropios() > 0 then return A.NumPropios() end
	local db = _G.gAtr_ScanDB
	if type(db) ~= "table" then return 0 end
	local n = 0
	for _ in pairs(db) do n = n + 1 end
	return n
end

function A.EscaneoCompleto()
	if A.Scan then return A.Scan:Start() end
	if type(_G.Atr_FullScanStart) == "function" and _G.Atr_FullScanFrame then
		_G.Atr_FullScanFrame:Show()
		return true
	end
	return false
end

-- ---------------------------------------------------------------- mensajes

function A.Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Casa de Subastas:|r " .. tostring(msg))
end

-- ---------------------------------------------------------------- vista moderna / clásica

A.abierta = false      -- la casa de subastas está abierta en el servidor
local cambiando = false

-- Oculta la ventana de Blizzard sin cerrar la subasta
local function OcultarBlizzard()
	if not AuctionFrame or not AuctionFrame:IsShown() then return end
	local onHide = AuctionFrame:GetScript("OnHide")
	AuctionFrame:SetScript("OnHide", nil)
	HideUIPanel(AuctionFrame)
	if AuctionFrame:IsShown() then AuctionFrame:Hide() end
	AuctionFrame:SetScript("OnHide", onHide)
end

function A.MostrarModerna()
	if not A.abierta or not A.Main then return end
	OcultarBlizzard()
	A.Main:Show()
end

function A.MostrarClasica()
	if not A.abierta then return end
	cambiando = true
	if A.Main then A.Main:Hide() end
	cambiando = false
	if AuctionFrame then ShowUIPanel(AuctionFrame) end
end

-- La ventana moderna llama a esto al ocultarse
function A.AlCerrarVentana()
	if cambiando then return end
	if A.abierta then CloseAuctionHouse() end
end

-- Botón "Vista moderna" dentro de la ventana de Blizzard
local function BotonEnBlizzard()
	if not AuctionFrame or A.botonModerna then return end
	local b = CreateFrame("Button", "CasaDeSubastasVolverModerna", AuctionFrame, "UIPanelButtonTemplate")
	b:SetWidth(120); b:SetHeight(20)
	b:SetPoint("TOPRIGHT", AuctionFrame, "TOPRIGHT", -40, -14)
	b:SetText("Vista moderna")
	b:SetFrameLevel(AuctionFrame:GetFrameLevel() + 20)
	b:SetScript("OnClick", function() A.MostrarModerna() end)
	A.botonModerna = b
end

-- ---------------------------------------------------------------- eventos

local espera = CreateFrame("Frame")
espera:Hide()
espera:SetScript("OnUpdate", function(self)
	self:Hide()
	BotonEnBlizzard()
	if A.db.clasico then return end
	A.MostrarModerna()
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("AUCTION_HOUSE_SHOW")
ev:RegisterEvent("AUCTION_HOUSE_CLOSED")
ev:RegisterEvent("UI_ERROR_MESSAGE")
ev:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" and arg1 == ADDON then
		CasaDeSubastasDB = CasaDeSubastasDB or {}
		Merge(CasaDeSubastasDB, DEFAULTS)
		A.db = CasaDeSubastasDB
	elseif event == "PLAYER_LOGIN" then
		if A.Build then A.Build() end
	elseif event == "UI_ERROR_MESSAGE" then
		-- (2.0) si el servidor rechaza la compra, la puja o la venta que se acaba de pedir, se dice en la ventana
		if A.pedido and GetTime() - A.pedido < 3 and A.Main and A.Main:IsShown() and arg1 then A.SetStatus(arg1, { 1, 0.4, 0.4 }) end
	elseif event == "AUCTION_HOUSE_SHOW" then
		A.abierta = true
		-- Blizzard carga y muestra su ventana en este mismo evento: se sustituye en el siguiente fotograma
		espera:Show()
	elseif event == "AUCTION_HOUSE_CLOSED" then
		A.abierta = false
		if A.Main and A.Main:IsShown() then A.Main:Hide() end
		if A.Query then A.Query:Cancel() end
	end
end)

SLASH_CASADESUBASTAS1 = "/subastas"
SLASH_CASADESUBASTAS2 = "/cds"
SlashCmdList["CASADESUBASTAS"] = function(msg)
	msg = (msg or ""):lower()
	if msg == "clasica" or msg == "clásica" then
		A.db.clasico = true
		A.Print("se abrirá la casa de subastas clásica. /subastas moderna para volver.")
		if A.abierta then A.MostrarClasica() end
	elseif msg == "moderna" then
		A.db.clasico = false
		A.Print("se abrirá la casa de subastas moderna.")
		if A.abierta then A.MostrarModerna() end
	elseif msg == "tamaño" or msg == "tamano" then
		A.db.tam, A.db.pos = nil, nil
		if A.Main then A.Colocar() end
		A.Print("tamaño y sitio de la ventana, como al principio.")
	elseif msg == "escanear" or msg == "escaneo" then
		A.EscaneoCompleto()
	elseif msg:match("^paginas") then
		local n = tonumber(msg:match("(%d+)"))
		if n and n >= 1 and n <= 50 then A.db.paginas = n end
		A.Print("cada búsqueda lee hasta " .. A.db.paginas .. " páginas (" .. A.db.paginas * 50 .. " subastas).")
	else
		A.Print("/subastas moderna | clasica | escanear | tamaño | paginas <1-50>. Alt+clic en un objeto de tus bolsas lo pone a la venta.")
	end
end

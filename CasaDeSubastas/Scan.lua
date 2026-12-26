--[[ Casa de Subastas - Scan.lua (WoW 3.3.5a)
     Escaneo completo propio y base de precios propia: ya no hace falta Auctionator.
     * Escaneo rápido: el servidor manda toda la casa de una vez (getAll, una vez cada 15 minutos).
     * Si el servidor no lo deja, escaneo por páginas (50 subastas cada una), solo y sin bloquear el juego.
     * Cada búsqueda normal también apunta los precios que ve (Query.lua).
     Precios por unidad, el más barato de cada día, los últimos 14 días.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local S = { activo = false }
A.Scan = S

local DIAS = 14
local POR_FOTOGRAMA = 400
local MASIVO_CADA = 15 * 60

local function Hoy() return math.floor(time() / 86400) end
local function DB()
	A.db.precios = A.db.precios or {}
	return A.db.precios
end

-- apunta un precio por unidad visto hoy (se queda el más barato del día)
function A.Registrar(name, unit)
	if not name or name == "" or not unit or unit <= 0 then return end
	local db, hoy = DB(), Hoy()
	local e = db[name]
	if not e then e = {}; db[name] = e end
	local cur = e[hoy]
	if not cur or unit < cur then e[hoy] = unit end
	e.u = hoy
end

-- quita los días de más de DIAS
local function Podar()
	local lim = Hoy() - DIAS
	for name, e in pairs(DB()) do
		local hay = false
		for k in pairs(e) do
			if type(k) == "number" then
				if k <= lim then e[k] = nil else hay = true end
			end
		end
		if not hay then DB()[name] = nil end
	end
end

-- Precio de mercado propio: el valor central de los mínimos de los últimos 5 días con datos, sin contar hoy.
-- (2.0) Antes era el mínimo de hoy, que incluye lo que se acaba de ver: cada precio se comparaba consigo mismo.
-- Devuelve el precio y true si es de días anteriores; con datos solo de hoy, el de hoy y nil.
function A.PrecioPropio(name)
	local e = name and DB()[name]
	if not e then return nil end
	local hoy, t = Hoy(), {}
	for d = hoy - 1, hoy - DIAS + 1, -1 do
		if e[d] then t[#t + 1] = e[d]; if #t == 5 then break end end
	end
	if #t == 0 then return e[hoy] end
	table.sort(t)
	local m = math.floor(#t / 2)
	return #t % 2 == 1 and t[m + 1] or (t[m] + t[m + 1]) / 2, true
end

function A.HistorialPropio(name, dias)
	local e = name and DB()[name]
	if not e then return nil end
	local hoy, out, hay = Hoy(), {}, false
	for d = hoy - (dias or DIAS) + 1, hoy do
		out[#out + 1] = e[d] or false
		if e[d] then hay = true end
	end
	return hay and out or nil
end

function A.NumPropios()
	local n = 0
	for _ in pairs(DB()) do n = n + 1 end
	return n
end

local function Estado(txt)
	if A.SetStatus then A.SetStatus(txt) end
	S.texto = txt
end

-- ---------------------------------------------------------------- motor

local drv = CreateFrame("Frame")
drv:Hide()

local function Terminar(cancelado)
	S.activo = false
	drv:Hide()
	if cancelado then
		Estado("Escaneo cancelado.")
		if A.UpdateDBText then A.UpdateDBText() end
		return
	end
	Podar()
	A.db.ultimoEscaneo = time()
	A.db.escaneoObjetos = S.vistos or 0
	Estado(string.format("Escaneo completo: %d subastas, %d objetos con precio.", S.leidas or 0, A.NumPropios()))
	A.Print(string.format("escaneo completo terminado: %d subastas leídas.", S.leidas or 0))
	if A.UpdateDBText then A.UpdateDBText() end
end

function S:Cancelar() if self.activo then Terminar(true) end end

function S:Start()
	if not A.abierta then A.Print("abre la casa de subastas para escanear.") return false end
	if self.activo then A.Print("ya hay un escaneo en marcha.") return true end
	if A.Query then A.Query:Cancel() end
	self.activo, self.leidas, self.vistos, self.vistosT = true, 0, 0, {}
	local _, masivo = CanSendAuctionQuery()
	local ultimo = A.db.ultimoMasivo or 0
	if masivo and time() - ultimo >= MASIVO_CADA then
		self.modo, self.estado = "masivo", "enviar"
		Estado("Escaneo completo: pidiendo toda la casa de subastas al servidor...")
	else
		self.modo, self.estado, self.pagina = "paginas", "enviar", 0
		local falta = MASIVO_CADA - (time() - ultimo)
		Estado("Escaneo por páginas" .. (falta > 0 and string.format(" (el rápido se puede en %d min)", math.ceil(falta / 60)) or "") .. "...")
	end
	self.t0 = GetTime()
	drv:Show()
	return true
end

-- lee las filas de la lista desde "desde" hasta "hasta"
local function Leer(desde, hasta)
	for i = desde, hasta do
		local name, _, count, _, _, _, minBid, _, buyout = GetAuctionItemInfo("list", i)
		if name and name ~= "" then
			S.leidas = S.leidas + 1
			if not S.vistosT[name] then S.vistosT[name] = true; S.vistos = S.vistos + 1 end
			if buyout and buyout > 0 then A.Registrar(name, buyout / math.max(1, count or 1)) end
		end
	end
end

drv:SetScript("OnUpdate", function(self, el)
	if not S.activo then self:Hide() return end
	if not A.abierta then Terminar(true) return end
	if S.estado == "enviar" then
		local puede, masivo = CanSendAuctionQuery()
		if S.modo == "masivo" then
			if masivo then
				A.db.ultimoMasivo = time()
				S.huella = A.Query.Huella()
				QueryAuctionItems("", nil, nil, 0, 0, 0, 0, 0, 0, true)
				S.estado, S.enviado = "esperar", GetTime()
			end
		elseif puede then
			S.huella = A.Query.Huella()
			QueryAuctionItems("", "", "", nil, nil, nil, S.pagina, nil, nil, false)
			S.estado, S.enviado = "esperar", GetTime()
		end
	elseif S.estado == "esperar" then
		if GetTime() - S.enviado > (S.modo == "masivo" and 90 or 15) then
			if S.modo == "masivo" then
				-- el servidor no mandó nada: se sigue por páginas
				S.modo, S.estado, S.pagina = "paginas", "enviar", 0
				Estado("El servidor no respondió al escaneo rápido: sigue por páginas...")
			else
				S.estado = "enviar"
			end
		end
	elseif S.estado == "leer" then
		S.espera = (S.espera or 0) - el
		if S.espera > 0 then return end
		-- (2.0) un aviso atrasado no trae la página nueva: antes se leía dos veces la misma y se saltaba otra,
		-- y el escaneo rápido podía darse por terminado con 50 subastas
		if (S.idx or 0) == 0 and GetTime() - S.enviado < (S.modo == "masivo" and 15 or S.pagina > 0 and 2 or 0.6) and A.Query.Huella() == S.huella then
			S.espera = 0.1
			return
		end
		local batch, total = GetNumAuctionItems("list")
		if S.modo == "masivo" then
			S.total = batch
			if batch == 0 then   -- respuesta vacía: no hay nada que guardar, se sigue por páginas
				S.modo, S.estado, S.pagina = "paginas", "enviar", 0
				Estado("El escaneo rápido llegó vacío: sigue por páginas...")
				return
			end
			local hasta = math.min(batch, (S.idx or 0) + POR_FOTOGRAMA)
			Leer((S.idx or 0) + 1, hasta)
			S.idx = hasta
			Estado(string.format("Escaneo completo: leyendo %d de %d...", hasta, batch))
			if hasta >= batch then Terminar(false) end
		else
			Leer(1, batch)
			S.total = total or 0
			local paginas = math.max(1, math.ceil((total or 0) / 50))
			S.pagina = S.pagina + 1
			Estado(string.format("Escaneo por páginas: %d de %d (%d%%)", math.min(S.pagina, paginas), paginas, math.floor(100 * S.pagina / paginas)))
			if S.pagina >= paginas then Terminar(false) else S.estado = "enviar" end
		end
	end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
ev:RegisterEvent("AUCTION_HOUSE_CLOSED")
ev:SetScript("OnEvent", function(_, event)
	if not S.activo then return end
	if event == "AUCTION_HOUSE_CLOSED" then Terminar(true) return end
	if S.estado == "esperar" then
		S.estado, S.idx = "leer", 0
		-- los nombres llegan un instante después: el masivo espera un poco más
		S.espera = S.modo == "masivo" and 1.5 or 0.15
	end
end)

--[[ Casa de Subastas - Query.lua
     Motor de búsquedas: consultas con espera del servidor, varias páginas, varias búsquedas seguidas
     (listas y favoritos), filtros en el cliente y búsqueda de una subasta concreta para comprarla. ]]
local _, ns = ...
local A = ns.A
local Q = { job = nil }
A.Query = Q

local PAGE = 50

-- job = {
--   list = { params1, params2, ... }   params = { name, minNivel, maxNivel, clase, subclase, usables, calidad, exacto, calidades, soloCompra }
--   maxPages = n,
--   onPage(entries, page, total, params) -> devolver "stop" para parar (la página queda cargada en el servidor)
--   onProgress(texto), onDone(cancelado)
-- }

local driver = CreateFrame("Frame")
driver:Hide()
-- (2.0) la rueda de «buscando» sigue al motor: antes, al empezar otra búsqueda, la anterior la escondía
driver:SetScript("OnShow", function() if Q.onBusy then Q.onBusy(true) end end)
driver:SetScript("OnHide", function() if Q.onBusy then Q.onBusy(false) end end)

-- huella de la página cargada: el servidor avisa también cuando solo llegan nombres de vendedores,
-- y ese aviso no trae la página nueva
local function Huella()
	local n, total = GetNumAuctionItems("list")
	local t = { n or 0, total or 0 }
	for i = 1, math.min(n or 0, 50), 7 do
		local name, _, count, _, _, _, minBid, _, buyout = GetAuctionItemInfo("list", i)
		t[#t + 1] = tostring(name) .. ":" .. tostring(count) .. ":" .. tostring(minBid) .. ":" .. tostring(buyout)
	end
	return table.concat(t, ";")
end
Q.Huella = Huella

function Q:Busy() return self.job ~= nil end

function Q:Cancel()
	local j = self.job
	if not j then return end
	self.job = nil
	driver:Hide()
	if j.onDone then j.onDone(true) end
end

function Q:Start(job)
	if A.Scan and A.Scan.activo then A.Scan:Cancelar() end
	self:Cancel()
	job.li = 1
	job.page = 0
	job.state = "send"
	job.maxPages = job.maxPages or (A.db and A.db.paginas) or 10
	self.job = job
	driver.t = 0
	driver:Show()
end

local function Progress(j, txt) if j.onProgress then j.onProgress(txt) end end

local function Send(j)
	local p = j.list[j.li]
	local name = p.name or ""
	if #name > 63 then name = name:sub(1, 63) end
	j.huella = Huella()
	QueryAuctionItems(name, p.minNivel or "", p.maxNivel or "", nil, p.clase, p.subclase, j.page, p.usables and 1 or nil, p.calidad, false)
	j.state = "wait"
	j.sentAt = GetTime()
	j.retries = 0
	local extra = (#j.list > 1) and (" (" .. j.li .. "/" .. #j.list .. ": " .. (p.name ~= "" and p.name or "?") .. ")") or ""
	Progress(j, "Buscando... página " .. (j.page + 1) .. (j.totalPages and (" de " .. j.totalPages) or "") .. extra)
end

local function Finish(j)
	if Q.job == j then Q.job = nil; driver:Hide() end
	if j.onDone then j.onDone(false) end
end

local function NextStep(j)
	local p = j.list[j.li]
	local hayMas = j.total and ((j.page + 1) * PAGE < j.total) and (j.page + 1 < j.maxPages)
	if hayMas then
		j.page = j.page + 1
		j.state = "send"
	elseif j.li < #j.list then
		j.li = j.li + 1
		j.page = 0
		j.total, j.totalPages = nil, nil
		j.state = "send"
	else
		Finish(j)
	end
end

-- Lee la página cargada. Devuelve nil si aún faltan nombres (el cliente no los tiene en caché)
local function ReadPage(j, force)
	local p = j.list[j.li]
	local batch, total = GetNumAuctionItems("list")
	local out, faltan = {}, false
	local sinDueno = false
	local exact = p.exacto and p.name and p.name:lower()
	for i = 1, batch do
		local name, tex, count, quality, canUse, level, minBid, minInc, buyout, bid, highBidder, owner, saleStatus = GetAuctionItemInfo("list", i)
		if not name or name == "" then
			faltan = true
		else
			local ok = true
			if exact and name:lower() ~= exact then ok = false end
			if ok and p.calidades and quality and not p.calidades[quality + 1] then ok = false end
			if ok and p.soloCompra and (not buyout or buyout == 0) then ok = false end
			if buyout and buyout > 0 and A.Registrar then A.Registrar(name, buyout / math.max(1, count or 1)) end
			if ok then
				if not owner then sinDueno = true end
				out[#out + 1] = {
					name = name, tex = tex, count = count or 1, quality = quality or 1, canUse = canUse, level = level,
					minBid = minBid or 0, minInc = minInc or 0, buyout = buyout or 0, bid = bid or 0,
					highBidder = highBidder, owner = owner, link = GetAuctionItemLink("list", i),
					timeLeft = GetAuctionItemTimeLeft("list", i), page = j.page, index = i, params = p,
				}
			end
		end
	end
	if faltan and not force then return nil end
	-- al vender o comprar importa de quién es cada una: se espera un poco a que lleguen los nombres
	if sinDueno and j.duenos and j.retries < 3 then return nil end
	return out, total or 0
end

driver:SetScript("OnUpdate", function(self, el)
	local j = Q.job
	if not j then self:Hide(); return end
	if j.state == "send" then
		if CanSendAuctionQuery() then Send(j) end
	elseif j.state == "read" then
		j.readWait = (j.readWait or 0) - el
		if j.readWait > 0 then return end
		if GetTime() - j.sentAt < ((j.page > 0 or j.li > 1) and 2 or 0.6) and Huella() == j.huella then
			j.readWait = 0.1   -- sigue siendo la página de antes
			return
		end
		local entries, total = ReadPage(j, j.retries >= 6)
		if not entries then
			j.retries = j.retries + 1
			j.readWait = 0.25
			return
		end
		j.total = total
		j.totalPages = math.min(math.ceil(total / PAGE), j.maxPages)
		local r = j.onPage and j.onPage(entries, j.page, total, j.list[j.li])
		if Q.job ~= j then return end -- se canceló o se cambió desde onPage
		if r == "stop" then Finish(j) else NextStep(j) end
	elseif j.state == "wait" then
		if GetTime() - j.sentAt > 12 then -- el servidor no respondió: reintentar
			j.state = "send"
		end
	end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("AUCTION_ITEM_LIST_UPDATE")
ev:SetScript("OnEvent", function()
	local j = Q.job
	if j and j.state == "wait" then
		j.state = "read"
		j.readWait = 0.05
		j.retries = 0
	end
end)

-- ---------------------------------------------------------------- localizar una subasta para comprar o pujar

-- Coincide si es la misma subasta (mismo objeto, cantidad, precios y vendedor)
local function Same(a, b)
	if a.name ~= b.name or a.count ~= b.count or a.buyout ~= b.buyout or a.minBid ~= b.minBid then return false end
	if a.owner and b.owner and a.owner ~= b.owner then return false end
	return true
end

-- Busca la subasta "target" en el servidor. callback(entryActual o nil). La página queda cargada.
function Q:Locate(target, callback, onProgress)
	local found
	self:Start({
		list = { { name = target.name, exacto = true } },
		maxPages = 30,
		duenos = true,
		onProgress = onProgress,
		onPage = function(entries)
			for _, e in ipairs(entries) do
				if Same(e, target) then found = e; return "stop" end
			end
		end,
		onDone = function(cancelled)
			if cancelled then callback(nil, true) else callback(found) end
		end,
	})
end

-- ¿Sigue cargada en el servidor la subasta e (misma página y posición)?
function Q:StillThere(e)
	if self.job then return false end
	local name, _, count, _, _, _, minBid, _, buyout, _, _, owner = GetAuctionItemInfo("list", e.index)
	return name == e.name and count == e.count and buyout == e.buyout and minBid == e.minBid and (not owner or not e.owner or owner == e.owner)
end

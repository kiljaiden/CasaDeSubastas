--[[ Casa de Subastas - Sell.lua: pestaña Vender ]]
local _, ns = ...
local A = ns.A
local W = A.W
local M = A.MEDIA
local Q = A.Query

local S = {}
A.Sell = S
local ui = {}
local item = nil        -- { name, tex, count, quality, vendor, link, key }
local pending = nil     -- enlace del objeto que pusimos nosotros en la casilla

local DUR = { { t = "12 h" }, { t = "24 h" }, { t = "48 h" } }

-- ---------------------------------------------------------------- bolsas

local tip = CreateFrame("GameTooltip", "CasaDeSubastasScanTip", nil, "GameTooltipTemplate")
local function Subastable(bag, slot)
	tip:SetOwner(WorldFrame, "ANCHOR_NONE")
	tip:ClearLines()
	tip:SetBagItem(bag, slot)
	for i = 2, math.min(tip:NumLines(), 6) do
		local fs = _G["CasaDeSubastasScanTipTextLeft" .. i]
		local t = fs and fs:GetText()
		if t == ITEM_SOULBOUND or t == ITEM_BIND_QUEST or t == ITEM_CONJURED or t == ITEM_BIND_ON_PICKUP then
			tip:Hide()
			return false
		end
	end
	tip:Hide()
	return true
end

local function BagItems()
	local out, byKey = {}, {}
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, GetContainerNumSlots(bag) do
			local link = GetContainerItemLink(bag, slot)
			if link then
				local _, count, locked = GetContainerItemInfo(bag, slot)
				local key = A.ItemKey(link)
				local e = byKey[key]
				if e then
					e.count = e.count + (count or 1)
				elseif Subastable(bag, slot) then
					local name, _, quality, _, _, _, _, _, _, tex, vendor = GetItemInfo(link)
					e = { key = key, link = link, name = name or "?", quality = quality or 1, tex = tex, count = count or 1, bag = bag, slot = slot, vendor = vendor }
					e.market = A.PrecioMercado(name)
					byKey[key] = e
					out[#out + 1] = e
				end
			end
		end
	end
	table.sort(out, function(a, b) return (a.market or 0) > (b.market or 0) end)
	return out
end

local function FindInBags(name)
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, GetContainerNumSlots(bag) do
			local link = GetContainerItemLink(bag, slot)
			if link and GetItemInfo(link) == name then return link end
		end
	end
end

function S.LoadBagItem(bag, slot)
	if not A.abierta then return end
	local link = GetContainerItemLink(bag, slot)
	if not link then return end
	ClearCursor()
	pending = link
	PickupContainerItem(bag, slot)
	ClickAuctionSellItemButton()
	ClearCursor()
end

-- ---------------------------------------------------------------- cálculos

local function MaxPila()
	local m = item and select(8, GetItemInfo(item.link or item.name))
	return m or (item and item.count) or 1
end

local function Num(e, def) local n = tonumber(e:GetText()); if not n or n < 1 then return def or 1 end return n end

local function Recalc()
	if not item then
		ui.deposit:SetText(A.Money(0)); ui.total:SetText(A.Money(0)); ui.net:SetText(A.Money(0))
		ui.post:Disable()
		return
	end
	local stack, stacks = Num(ui.stack, item.count), Num(ui.stacks, 1)
	local unit = ui.price:GetCopper()
	local bidUnit = ui.bidSame:GetChecked() and unit or ui.bid:GetCopper()
	local base = CalculateAuctionDeposit(A.db.duracion) or 0
	local dep = item.count > 0 and (base / item.count) * stack * stacks or base
	ui.deposit:SetText(A.Money(dep, true) .. "  |cff808080(aprox.)|r")
	local total = unit * stack * stacks
	ui.total:SetText(A.Money(total, true))
	ui.net:SetText(A.Money(total * 0.95, true))
	local tieneTotal = GetItemCount(item.link or item.name) or 0
	local okCantidad = stack * stacks <= math.max(tieneTotal, item.count)
	local okPila = stack <= MaxPila()   -- (2.0) el servidor rechaza pilas más grandes de lo que admite el objeto
	if unit > 0 and bidUnit > 0 and bidUnit <= unit and okCantidad and okPila then ui.post:Enable() else ui.post:Disable() end
	if not okPila then ui.warn:SetText("|cffff6060La pila de este objeto es de " .. MaxPila() .. " como mucho.|r")
	elseif not okCantidad then ui.warn:SetText("|cffff6060No tienes tantos en las bolsas.|r")
	elseif bidUnit > unit and unit > 0 then ui.warn:SetText("|cffff6060La puja no puede superar el precio de compra.|r")
	else ui.warn:SetText("") end
end

local function SetDuration(d)
	A.db.duracion = d
	for i, b in ipairs(ui.dur) do b:SetElegido(i == d) end
	Recalc()
end

-- ---------------------------------------------------------------- subastas actuales del objeto

local current = {}

local function Suggest()
	if not item then return end
	local me = UnitName("player")
	local best
	for _, e in ipairs(current) do
		if e.buyout > 0 and e.owner ~= me then
			local u = e.buyout / e.count
			if not best or u < best then best = u end
		end
	end
	local price, from
	if best then
		price, from = math.max(1, math.floor(best) - (A.db.rebaja or 1)), "1c por debajo del más barato"
	elseif A.PrecioMercado(item.name) then
		price, from = A.PrecioMercado(item.name), "precio de mercado (no hay otras subastas)"
	elseif item.vendor and item.vendor > 0 then
		price, from = item.vendor * 3, "3 × precio del vendedor (sin datos)"
	end
	if price then
		ui.price:SetCopper(price); ui.tocado = nil
		ui.hint:SetText("Sugerido: " .. from)
	else
		ui.hint:SetText("Sin datos de precio: escríbelo tú.")
	end
end

local function ScanCurrent()
	current = {}
	ui.incompleta = nil
	ui.curList:SetData(current)
	if not item or not A.abierta then return end
	local este = item
	ui.curTitle:SetText("Subastas actuales de " .. item.name .. "  |cff808080(buscando...)|r")
	Q:Start({
		list = { { name = item.name, exacto = true } }, maxPages = 10, duenos = true,
		onProgress = function(t) A.SetStatus(t) end,
		onPage = function(entries)
			if item ~= este then return end
			for _, e in ipairs(entries) do
				if (A.ItemKey(e.link) or e.name) == item.key or not item.key then current[#current + 1] = e end
			end
			table.sort(current, function(a, b)
				local ua = a.buyout > 0 and a.buyout / a.count or math.huge
				local ub = b.buyout > 0 and b.buyout / b.count or math.huge
				return ua < ub
			end)
			ui.curList:SetData(current, true)
		end,
		onDone = function(cancelled)
			if item ~= este then return end   -- ya es otro objeto: no tocar su precio
			if cancelled then ui.incompleta = true; ui.curTitle:SetText("Subastas actuales de " .. item.name .. "  |cff808080(búsqueda interrumpida)|r"); return end
			ui.curTitle:SetText("Subastas actuales de " .. item.name .. "  |cff808080(" .. #current .. ")|r")
			A.SetStatus(#current .. " subastas de " .. item.name .. " en venta.", { 0.6, 1, 0.6 })
			-- (2.0) si el precio ya lo ha escrito el jugador mientras se buscaba, se respeta
			if not ui.tocado then Suggest() else ui.hint:SetText("Se mantiene tu precio.") end
		end,
	})
end

-- ---------------------------------------------------------------- casilla de venta

function S.UpdateSlot()
	local name, tex, count, quality, canUse, vendor = GetAuctionSellItemInfo()
	if not name then
		if item then Q:Cancel() end   -- la búsqueda de precios era para el objeto que ya no está
		item = nil
		ui.slotIcon:SetTexture(nil); ui.borde:SetVertexColor(0.42, 0.29, 0.17)
		ui.slotEmpty:Show()
		ui.itemName:SetText("Arrastra aquí un objeto")
		ui.itemName:SetTextColor(0.6, 0.6, 0.6)
		ui.market:SetText("o haz clic en uno de tus objetos.\nTambién con Alt+clic en las bolsas.")
		ui.spark:Hide()
		ui.count:SetText("")
		current = {}
		ui.curList:SetData(current)
		ui.curTitle:SetText("Subastas actuales")
		Recalc()
		return
	end
	-- el aviso llega varias veces con el mismo objeto: no se empieza de nuevo
	if item and item.name == name and item.count == (count or 1) and not pending then return end
	local link = (pending and GetItemInfo(pending) == name) and pending or FindInBags(name)
	pending = nil
	-- GetAuctionSellItemInfo da el precio del vendedor de toda la pila; aquí todo va por unidad
	vendor = link and select(11, GetItemInfo(link)) or (vendor and vendor / math.max(1, count or 1))
	item = { name = name, tex = tex, count = count or 1, quality = quality or 1, vendor = vendor, link = link, key = A.ItemKey(link) }
	ui.slotIcon:SetTexture(tex)
	ui.slotEmpty:Hide()
	ui.count:SetText((count or 1) > 1 and count or "")
	local r, g, b = A.QualityColor(quality)
	ui.borde:SetVertexColor(r * 0.85, g * 0.85, b * 0.85)
	ui.itemName:SetText(name); ui.itemName:SetTextColor(r, g, b)
	local mp = A.PrecioMercado(name)
	ui.market:SetText("Mercado: " .. A.Money(mp, true) .. (vendor and vendor > 0 and ("\nVendedor: " .. A.Money(vendor, true)) or ""))
	ui.spark:SetValues(A.Historial(name, 14))
	ui.stack:SetText(item.count)
	ui.stacks:SetText(1)
	ui.price:SetCopper(mp or 0); ui.tocado = nil
	ui.hint:SetText("")
	Recalc()
	ScanCurrent()
end

local function Post()
	if not item then return end
	local stack, stacks = Num(ui.stack, item.count), Num(ui.stacks, 1)
	local unit = ui.price:GetCopper()
	local bidUnit = ui.bidSame:GetChecked() and unit or ui.bid:GetCopper()
	local name = item.name -- StartAuction vacía la casilla al momento y eso borra «item»
	A.pedido = GetTime()
	StartAuction(bidUnit * stack, unit * stack, A.db.duracion, stack, stacks)
	A.SetStatus("Publicando " .. stacks .. " × " .. stack .. " " .. name .. " a " .. A.Money(unit, true) .. " la unidad...", { 1, 0.85, 0.3 })
	PlaySound("LOOTWINDOWCOINSOUND")
end

local function Bolsas(sigue)
	local t = BagItems()
	ui.bagList:SetData(t, sigue)
	if #t == 0 then ui.bagEmpty:Show() else ui.bagEmpty:Hide() end
end

-- ---------------------------------------------------------------- construcción

function A.Build_vender(v)
	local IZQ = 336
	local titulo = W.Text(v, "GameFontHighlightSmall")
	titulo:SetPoint("TOPLEFT", 62, -12)
	titulo:SetText("Elige un objeto, revisa el precio y publica. El precio propuesto sale de lo que hay ahora en venta.")

	-- columna izquierda: lo que se vende
	local left = CreateFrame("Frame", nil, v)
	left:SetPoint("TOPLEFT", 0, -38); left:SetPoint("BOTTOMLEFT", 0, 0); left:SetWidth(IZQ)
	W.Inset(left)

	local slot = CreateFrame("Button", nil, left)
	slot:SetWidth(56); slot:SetHeight(56)
	slot:SetPoint("TOPLEFT", 16, -16)
	ui.borde = slot:CreateTexture(nil, "BACKGROUND")
	ui.borde:SetTexture(A.WHITE); ui.borde:SetPoint("TOPLEFT", -2, 2); ui.borde:SetPoint("BOTTOMRIGHT", 2, -2); ui.borde:SetVertexColor(0.42, 0.29, 0.17)
	local sbg = slot:CreateTexture(nil, "BORDER")
	sbg:SetTexture(0.03, 0.025, 0.02, 1); sbg:SetAllPoints(slot)
	ui.slotIcon = slot:CreateTexture(nil, "ARTWORK")
	ui.slotIcon:SetAllPoints(slot); ui.slotIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	ui.slotEmpty = slot:CreateTexture(nil, "ARTWORK")
	ui.slotEmpty:SetTexture(M .. "emblema"); ui.slotEmpty:SetPoint("TOPLEFT", 8, -8); ui.slotEmpty:SetPoint("BOTTOMRIGHT", -8, 8)
	ui.slotEmpty:SetVertexColor(1, 0.82, 0.3, 0.35)
	ui.count = slot:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
	ui.count:SetPoint("BOTTOMRIGHT", -3, 3)
	slot:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
	slot:GetHighlightTexture():SetBlendMode("ADD")
	slot:RegisterForDrag("LeftButton")
	local function drop() if A.abierta then ClickAuctionSellItemButton(); ClearCursor() end end
	slot:SetScript("OnClick", function() if CursorHasItem() then drop() elseif item then ClickAuctionSellItemButton(); ClearCursor() end end)
	slot:SetScript("OnReceiveDrag", drop)
	slot:SetScript("OnDragStart", function() if item then ClickAuctionSellItemButton() end end)
	slot:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if item and item.link then GameTooltip:SetHyperlink(item.link); GameTooltip:AddLine("Clic: quitarlo de la casilla", 0.6, 0.8, 1) else GameTooltip:AddLine("Suelta aquí el objeto que quieres vender") end
		GameTooltip:Show()
	end)
	slot:SetScript("OnLeave", GameTooltip_Hide)

	ui.itemName = W.Text(left, "GameFontNormal")
	ui.itemName:SetPoint("TOPLEFT", slot, "TOPRIGHT", 12, 0); ui.itemName:SetPoint("RIGHT", left, "RIGHT", -12, 0); ui.itemName:SetHeight(14)
	ui.market = W.Text(left, "GameFontHighlightSmall")
	ui.market:SetPoint("TOPLEFT", ui.itemName, "BOTTOMLEFT", 0, -6)
	ui.spark = W.Spark(left, 84, 30, 14)
	ui.spark:SetPoint("BOTTOMRIGHT", left, "TOPRIGHT", -14, -72)

	local X = 16
	local function label(t, yy)
		local fs = W.Text(left, "GameFontNormal"); fs:SetPoint("TOPLEFT", X, yy); fs:SetText(t); return fs
	end
	local function corte(yy)
		local t = left:CreateTexture(nil, "ARTWORK"); t:SetTexture(W.BRONCE[1], W.BRONCE[2], W.BRONCE[3], 0.6)
		t:SetPoint("TOPLEFT", 12, yy); t:SetPoint("TOPRIGHT", -12, yy); t:SetHeight(1)
	end
	local y = -88
	corte(y + 4)
	y = y - 8
	local function cantidad(texto, maximo)
		label(texto, y - 6)
		local e = W.Edit(left, 78, 26, true); e:SetPoint("TOPLEFT", 172, y); e:SetMaxLetters(4)
		local m = W.Button(left, "Máx", 58, 24, "oscuro"); m:SetPoint("LEFT", e, "RIGHT", 10, 0)
		m:SetScript("OnClick", function() if item then e:SetText(maximo()) end end)
		e:SetScript("OnTextChanged", Recalc)
		y = y - 32
		return e
	end
	ui.stack = cantidad("Cantidad por pila", function() return math.min(MaxPila(), GetItemCount(item.link or item.name)) end)
	ui.stacks = cantidad("Número de pilas", function() return math.max(1, math.floor(GetItemCount(item.link or item.name) / Num(ui.stack, 1))) end)
	y = y - 6

	label("Precio de compra por unidad", y)
	ui.price = W.MoneyInput(left, "CasaDeSubastasPrecio", function(_, escrito) if escrito then ui.tocado = true end Recalc() end)
	ui.price:SetPoint("TOPLEFT", X, y - 19)
	ui.hint = W.Text(left, "GameFontDisableSmall")
	ui.hint:SetPoint("TOPLEFT", X, y - 50)
	y = y - 74

	label("Puja inicial", y)
	ui.bidSame = W.Check(left, "CasaDeSubastasPujaIgual", "igual que la compra", function(self)
		if self:GetChecked() then ui.bid:Hide() else ui.bid:Show(); ui.bid:SetCopper(math.floor(ui.price:GetCopper() * 0.95)) end
		Recalc()
	end)
	ui.bidSame:SetPoint("TOPLEFT", 150, y + 4)
	ui.bidSame:SetChecked(true)
	ui.bid = W.MoneyInput(left, "CasaDeSubastasPuja", Recalc)
	ui.bid:SetPoint("TOPLEFT", X, y - 19)
	ui.bid:Hide()
	y = y - 54

	label("Duración", y - 5)
	ui.dur = {}
	for i, d in ipairs(DUR) do
		local b = W.Button(left, d.t, 68, 24, "oscuro")
		b:SetPoint("TOPLEFT", 98 + (i - 1) * 76, y)
		b:SetScript("OnClick", function() SetDuration(i) end)
		ui.dur[i] = b
	end
	y = y - 34
	corte(y)
	y = y - 10

	local function row(t, yy, fuente)
		local l = W.Text(left, "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", X, yy); l:SetText(t)
		local z = W.Text(left, fuente or "GameFontHighlightSmall"); z:SetPoint("TOPRIGHT", -X, yy); z:SetJustifyH("RIGHT")
		return z
	end
	ui.deposit = row("Depósito", y)
	ui.total = row("Precio total de compra", y - 18)
	ui.net = row("Recibes si se vende (−5 %)", y - 36)
	ui.warn = W.Text(left, "GameFontHighlightSmall")
	ui.warn:SetPoint("BOTTOMLEFT", X, 50)

	ui.post = W.Button(left, "Publicar subasta", IZQ - 32, 30, "rojo")
	ui.post:SetPoint("BOTTOM", 0, 14)
	ui.post:SetScript("OnClick", Post)

	-- columna derecha: subastas actuales y tus objetos
	local right = CreateFrame("Frame", nil, v)
	right:SetPoint("TOPLEFT", IZQ + 8, -38); right:SetPoint("BOTTOMRIGHT", 0, 0)

	ui.curTitle = W.Text(right, "GameFontNormal")
	ui.curTitle:SetPoint("TOPLEFT", 6, -4); ui.curTitle:SetText("Subastas actuales")
	local curBox = CreateFrame("Frame", nil, right)
	curBox:SetPoint("TOPLEFT", 0, -22); curBox:SetPoint("TOPRIGHT", 0, -22); curBox:SetHeight(230)
	W.Inset(curBox)
	ui.curList = W.Table(curBox, "CasaDeSubastasVentaActuales", {
		{ text = "Precio por unidad", width = 170 }, { text = "Cantidad", width = 90, just = "CENTER" }, { text = "Precio total", width = 160 },
		{ text = "Vendedor", flex = true }, { text = "Tiempo", width = 90 },
	}, {
		rowH = 23,
		build = function(r)
			r:SetScript("OnClick", function(self)
				local e = self.data
				if not e or e.buyout == 0 then return end
				local u = math.floor(e.buyout / e.count)
				if e.owner ~= UnitName("player") then u = math.max(1, u - (A.db.rebaja or 1)) end
				ui.price:SetCopper(u); ui.tocado = true
				ui.hint:SetText("Precio tomado de la lista.")
			end)
		end,
		update = function(r, e)
			r.c[1]:SetText(e.buyout > 0 and A.Money(e.buyout / e.count, true) or "|cffa0a0a0Solo puja|r")
			r.c[2]:SetText(e.count)
			r.c[3]:SetText(e.buyout > 0 and A.Money(e.buyout, true) or "|cff806a50—|r")
			r.c[4]:SetText(e.owner == UnitName("player") and "|cff40c0ffTú|r" or (e.owner or "|cff808080?|r"))
			r.c[5]:SetText(A.TIEMPO[e.timeLeft or 0] or "")
		end,
	}).list

	local bagTitle = W.Text(right, "GameFontNormal")
	bagTitle:SetPoint("TOPLEFT", curBox, "BOTTOMLEFT", 6, -10); bagTitle:SetText("Tus objetos que se pueden subastar")
	local bagBox = CreateFrame("Frame", nil, right)
	bagBox:SetPoint("TOPLEFT", curBox, "BOTTOMLEFT", 0, -28); bagBox:SetPoint("BOTTOMRIGHT", 0, 0)
	W.Inset(bagBox)
	local TB = W.Table(bagBox, "CasaDeSubastasBolsas", {
		{ text = "Objeto", flex = true, objeto = true }, { text = "Tienes", width = 80, just = "CENTER" },
		{ text = "Mercado por unidad", width = 170, just = "RIGHT" }, { text = "Valor de todo", width = 170, just = "RIGHT" },
	}, {
		rowH = 32,
		build = function(r)
			r:SetScript("OnClick", function(self)
				if not self.data then return end
				if IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(self.data.link) else S.LoadBagItem(self.data.bag, self.data.slot) end
			end)
		end,
		update = function(r, e)
			W.Objeto(r, e.tex, e.name, e.quality)
			r.name:SetPoint("LEFT", 44, 0)
			r.c[2]:SetText(e.count)
			r.c[3]:SetText(e.market and A.Money(e.market, true) or "|cff806a50sin precio|r")
			r.c[4]:SetText(e.market and A.Money(e.market * e.count, true) or "")
		end,
	})
	ui.bagList = TB.list
	TB.empty:SetText("No llevas nada que se pueda subastar."); ui.bagEmpty = TB.empty
	right:SetScript("OnSizeChanged", function(_, _, h) curBox:SetHeight(math.max(120, math.floor(h * 0.42))) end)

	v:RegisterEvent("NEW_AUCTION_UPDATE")
	v:RegisterEvent("BAG_UPDATE")
	v:RegisterEvent("AUCTION_MULTISELL_START")
	v:RegisterEvent("AUCTION_MULTISELL_UPDATE")
	v:RegisterEvent("AUCTION_MULTISELL_FAILURE")
	v:SetScript("OnEvent", function(self, event, a1, a2)
		if event == "NEW_AUCTION_UPDATE" then
			if self:IsVisible() then S.UpdateSlot() end
		elseif event == "BAG_UPDATE" then
			if self:IsVisible() then self.bagDirty = true end
		elseif event == "AUCTION_MULTISELL_START" then
			A.SetStatus("Publicando 0 de " .. (a1 or "?") .. "...", { 1, 0.85, 0.3 })
		elseif event == "AUCTION_MULTISELL_UPDATE" then
			A.SetStatus("Publicando " .. (a1 or "?") .. " de " .. (a2 or "?") .. "...", { 1, 0.85, 0.3 })
			if a1 and a2 and a1 == a2 then A.SetStatus("Subastas publicadas.", { 0.6, 1, 0.6 }) end
		elseif event == "AUCTION_MULTISELL_FAILURE" then
			A.SetStatus("Se detuvo la publicación.", { 1, 0.4, 0.4 })
		end
	end)
	v:SetScript("OnUpdate", function(self, el)
		if self.bagDirty then
			self.bagT = (self.bagT or 0) + el
			if self.bagT > 0.5 then self.bagDirty, self.bagT = nil, 0; Bolsas(true) end
		end
	end)
	v:SetScript("OnShow", function()
		SetDuration(A.db.duracion or 2)
		Bolsas()
		S.UpdateSlot()
		if item and ui.incompleta then ScanCurrent() end   -- se cortó al cambiar de pestaña
	end)
	v:SetScript("OnHide", function() Q:Cancel() end)
end

-- Alt+clic en las bolsas: poner a la venta en la ventana moderna.
-- (2.0) enganchado sin sustituir la función del juego, que «manchaba» el uso de objetos de las bolsas
hooksecurefunc("ContainerFrameItemButton_OnModifiedClick", function(self, button)
	if button == "LeftButton" and IsAltKeyDown() and A.Main and A.Main:IsShown() then
		if A.current ~= "vender" then A.Select("vender") end
		S.LoadBagItem(self:GetParent():GetID(), self:GetID())
	end
end)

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
	if unit > 0 and bidUnit > 0 and bidUnit <= unit and okCantidad then ui.post:Enable() else ui.post:Disable() end
	if not okCantidad then ui.warn:SetText("|cffff6060No tienes tantos en las bolsas.|r")
	elseif bidUnit > unit and unit > 0 then ui.warn:SetText("|cffff6060La puja no puede superar el precio de compra.|r")
	else ui.warn:SetText("") end
end

local function SetDuration(d)
	A.db.duracion = d
	for i, b in ipairs(ui.dur) do
		if i == d then b.bg:SetFile(M .. "cat_sel"); b:GetFontString():SetTextColor(1, 1, 1) else b.bg:SetFile(M .. "oscuro"); b:GetFontString():SetTextColor(1, 0.82, 0) end
	end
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
		ui.price:SetCopper(price)
		ui.hint:SetText("Sugerido: " .. from)
	else
		ui.hint:SetText("Sin datos de precio: escríbelo tú.")
	end
end

local function ScanCurrent()
	current = {}
	ui.curList:SetData(current)
	if not item or not A.abierta then return end
	ui.curTitle:SetText("Subastas actuales de " .. item.name .. "  |cff808080(buscando...)|r")
	Q:Start({
		list = { { name = item.name, exacto = true } }, maxPages = 10,
		onProgress = function(t) A.SetStatus(t) end,
		onPage = function(entries)
			for _, e in ipairs(entries) do
				if not item or (A.ItemKey(e.link) or e.name) == item.key or not item.key then current[#current + 1] = e end
			end
			table.sort(current, function(a, b)
				local ua = a.buyout > 0 and a.buyout / a.count or math.huge
				local ub = b.buyout > 0 and b.buyout / b.count or math.huge
				return ua < ub
			end)
			ui.curList:SetData(current, true)
		end,
		onDone = function(cancelled)
			if not item then return end
			ui.curTitle:SetText("Subastas actuales de " .. item.name .. "  |cff808080(" .. #current .. ")|r")
			if not cancelled then A.SetStatus(#current .. " subastas de " .. item.name .. " en venta.", { 0.6, 1, 0.6 }) end
			Suggest()
		end,
	})
end

-- ---------------------------------------------------------------- casilla de venta

function S.UpdateSlot()
	local name, tex, count, quality, canUse, vendor = GetAuctionSellItemInfo()
	if not name then
		item = nil
		ui.slotIcon:SetTexture(nil)
		ui.slotEmpty:Show()
		ui.itemName:SetText("Arrastra aquí un objeto")
		ui.itemName:SetTextColor(0.6, 0.6, 0.6)
		ui.market:SetText("o haz clic en uno de la lista «Tus objetos» (o Alt+clic en tus bolsas)")
		ui.spark:Hide()
		ui.count:SetText("")
		current = {}
		ui.curList:SetData(current)
		ui.curTitle:SetText("Subastas actuales")
		Recalc()
		return
	end
	local link = (pending and GetItemInfo(pending) == name) and pending or FindInBags(name)
	pending = nil
	item = { name = name, tex = tex, count = count or 1, quality = quality or 1, vendor = vendor, link = link, key = A.ItemKey(link) }
	ui.slotIcon:SetTexture(tex)
	ui.slotEmpty:Hide()
	ui.count:SetText((count or 1) > 1 and count or "")
	local r, g, b = A.QualityColor(quality)
	ui.itemName:SetText(name); ui.itemName:SetTextColor(r, g, b)
	local mp = A.PrecioMercado(name)
	ui.market:SetText("Mercado: " .. A.Money(mp, true) .. (vendor and vendor > 0 and ("   ·   Vendedor: " .. A.Money(vendor, true)) or ""))
	ui.spark:SetValues(A.Historial(name, 14))
	ui.stack:SetText(item.count)
	ui.stacks:SetText(1)
	ui.price:SetCopper(mp or 0)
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
	StartAuction(bidUnit * stack, unit * stack, A.db.duracion, stack, stacks)
	A.SetStatus("Publicando " .. stacks .. " × " .. stack .. " " .. name .. " a " .. A.Money(unit, true) .. " la unidad...", { 1, 0.85, 0.3 })
	PlaySound("LOOTWINDOWCOINSOUND")
end

-- ---------------------------------------------------------------- construcción

function A.Build_vender(v)
	-- columna izquierda
	local left = CreateFrame("Frame", nil, v)
	left:SetPoint("TOPLEFT", 0, 0); left:SetPoint("BOTTOMLEFT", 0, 0); left:SetWidth(300)
	W.Inset(left, 0.7)

	local slot = CreateFrame("Button", nil, left)
	slot:SetWidth(52); slot:SetHeight(52)
	slot:SetPoint("TOPLEFT", 12, -12)
	local sbg = slot:CreateTexture(nil, "BACKGROUND")
	sbg:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled"); sbg:SetPoint("TOPLEFT", -12, 12); sbg:SetPoint("BOTTOMRIGHT", 12, -12)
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
		if item and item.link then GameTooltip:SetHyperlink(item.link) else GameTooltip:AddLine("Suelta aquí el objeto que quieres vender") end
		GameTooltip:Show()
	end)
	slot:SetScript("OnLeave", GameTooltip_Hide)

	ui.itemName = W.Text(left, "GameFontNormal")
	ui.itemName:SetPoint("TOPLEFT", slot, "TOPRIGHT", 10, -2); ui.itemName:SetPoint("RIGHT", left, "RIGHT", -8, 0)
	ui.market = W.Text(left, "GameFontHighlightSmall")
	ui.market:SetPoint("TOPLEFT", ui.itemName, "BOTTOMLEFT", 0, -4); ui.market:SetPoint("RIGHT", left, "RIGHT", -8, 0)
	ui.spark = W.Spark(left, 84, 14, 14)
	ui.spark:SetPoint("TOPLEFT", ui.market, "BOTTOMLEFT", 0, -4)

	local y = -84
	local function label(t, yy)
		local fs = W.Text(left, "GameFontNormalSmall"); fs:SetPoint("TOPLEFT", 12, yy); fs:SetText(t); return fs
	end
	label("Cantidad por pila", y - 6)
	ui.stack = W.Edit(left, 60, 24, true); ui.stack:SetPoint("TOPLEFT", 150, y)
	local m1 = W.Button(left, "Máx", 48, 22, "oscuro"); m1:SetPoint("LEFT", ui.stack, "RIGHT", 6, 0)
	m1:SetScript("OnClick", function()
		if not item then return end
		local _, _, _, _, _, _, _, maxStack = GetItemInfo(item.link or item.name)
		ui.stack:SetText(math.min(maxStack or item.count, GetItemCount(item.link or item.name)))
	end)
	y = y - 30
	label("Número de pilas", y - 6)
	ui.stacks = W.Edit(left, 60, 24, true); ui.stacks:SetPoint("TOPLEFT", 150, y)
	local m2 = W.Button(left, "Máx", 48, 22, "oscuro"); m2:SetPoint("LEFT", ui.stacks, "RIGHT", 6, 0)
	m2:SetScript("OnClick", function()
		if not item then return end
		ui.stacks:SetText(math.max(1, math.floor(GetItemCount(item.link or item.name) / Num(ui.stack, 1))))
	end)
	ui.stack:SetScript("OnTextChanged", Recalc)
	ui.stacks:SetScript("OnTextChanged", Recalc)
	y = y - 38

	label("Precio de compra por unidad", y)
	ui.price = W.MoneyInput(left, "CasaDeSubastasPrecio", Recalc)
	ui.price:SetPoint("TOPLEFT", 12, y - 16)
	ui.hint = W.Text(left, "GameFontDisableSmall")
	ui.hint:SetPoint("TOPLEFT", 12, y - 44)
	y = y - 64

	label("Puja inicial por unidad", y)
	ui.bidSame = W.Check(left, "CasaDeSubastasPujaIgual", "igual que la compra", function(self)
		if self:GetChecked() then ui.bid:Hide() else ui.bid:Show(); ui.bid:SetCopper(math.floor(ui.price:GetCopper() * 0.95)) end
		Recalc()
	end)
	ui.bidSame:SetPoint("TOPLEFT", 150, y + 4)
	ui.bidSame:SetChecked(true)
	ui.bid = W.MoneyInput(left, "CasaDeSubastasPuja", Recalc)
	ui.bid:SetPoint("TOPLEFT", 12, y - 16)
	ui.bid:Hide()
	y = y - 50

	label("Duración", y)
	ui.dur = {}
	for i, d in ipairs(DUR) do
		local b = W.Button(left, d.t, 86, 22, "oscuro")
		b:SetPoint("TOPLEFT", 12 + (i - 1) * 92, y - 16)
		b:SetScript("OnClick", function() SetDuration(i) end)
		ui.dur[i] = b
	end
	y = y - 50

	local function row(t, yy)
		local l = W.Text(left, "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", 12, yy); l:SetText(t)
		local r = W.Text(left, "GameFontHighlightSmall"); r:SetPoint("TOPRIGHT", -12, yy); r:SetJustifyH("RIGHT")
		return r
	end
	ui.deposit = row("Depósito", y)
	ui.total = row("Precio total de compra", y - 18)
	ui.net = row("Recibirás si se vende (−5%)", y - 36)
	ui.warn = W.Text(left, "GameFontHighlightSmall")
	ui.warn:SetPoint("BOTTOMLEFT", 12, 46)

	ui.post = W.Button(left, "Publicar subasta", 276, 28, "rojo")
	ui.post:SetPoint("BOTTOM", 0, 12)
	ui.post:SetScript("OnClick", Post)

	-- columna derecha: subastas actuales
	local right = CreateFrame("Frame", nil, v)
	right:SetPoint("TOPLEFT", 308, 0); right:SetPoint("BOTTOMRIGHT", 0, 0)

	ui.curTitle = W.Text(right, "GameFontNormal")
	ui.curTitle:SetPoint("TOPLEFT", 4, -4); ui.curTitle:SetText("Subastas actuales")
	local curBox = CreateFrame("Frame", nil, right)
	curBox:SetPoint("TOPLEFT", 0, -22); curBox:SetPoint("TOPRIGHT", 0, -22); curBox:SetHeight(218)
	W.Inset(curBox, 0.75)
	local cols = { { text = "Precio por unidad", width = 160 }, { text = "Cantidad", width = 80 }, { text = "Vendedor", width = 150 }, { text = "Tiempo" } }
	local h = W.Header(curBox, cols)
	h:SetPoint("TOPLEFT", 1, -1); h:SetPoint("TOPRIGHT", -1, -1)
	ui.curList = W.List(curBox, "CasaDeSubastasVentaActuales", 20, 9,
		function(r)
			r.c = {}
			local x = 8
			for i, c in ipairs(cols) do
				local fs = W.Text(r, "GameFontHighlightSmall"); fs:SetPoint("LEFT", x, 0)
				if c.width then fs:SetWidth(c.width - 12) end
				r.c[i] = fs; x = x + (c.width or 0)
			end
			r:SetScript("OnClick", function(self)
				local e = self.data
				if not e or e.buyout == 0 then return end
				local u = math.floor(e.buyout / e.count)
				if e.owner ~= UnitName("player") then u = math.max(1, u - (A.db.rebaja or 1)) end
				ui.price:SetCopper(u)
				ui.hint:SetText("Precio tomado de la lista.")
			end)
		end,
		function(r, e)
			r.c[1]:SetText(e.buyout > 0 and A.Money(e.buyout / e.count, true) or "|cffa0a0a0Solo puja|r")
			r.c[2]:SetText(e.count)
			r.c[3]:SetText(e.owner == UnitName("player") and "|cff40c0ffTú|r" or (e.owner or "?"))
			r.c[4]:SetText(A.TIEMPO[e.timeLeft or 0] or "")
		end)
	ui.curList:SetPoint("TOPLEFT", 2, -27); ui.curList:SetPoint("BOTTOMRIGHT", -2, 4)

	-- columna derecha: tus objetos
	local bagTitle = W.Text(right, "GameFontNormal")
	bagTitle:SetPoint("TOPLEFT", curBox, "BOTTOMLEFT", 4, -10); bagTitle:SetText("Tus objetos que se pueden subastar")
	local bagBox = CreateFrame("Frame", nil, right)
	bagBox:SetPoint("TOPLEFT", curBox, "BOTTOMLEFT", 0, -28); bagBox:SetPoint("BOTTOMRIGHT", 0, 0)
	W.Inset(bagBox, 0.75)
	ui.bagList = W.List(bagBox, "CasaDeSubastasBolsas", 30, 7,
		function(r)
			r.icon = r:CreateTexture(nil, "ARTWORK")
			r.icon:SetWidth(24); r.icon:SetHeight(24); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			r.name = W.Text(r, "GameFontNormal"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.name:SetWidth(230)
			r.count = W.Text(r, "GameFontHighlightSmall"); r.count:SetPoint("LEFT", 280, 0)
			r.price = W.Text(r, "GameFontHighlightSmall"); r.price:SetPoint("RIGHT", -8, 0); r.price:SetJustifyH("RIGHT")
			r:SetScript("OnClick", function(self) if self.data then S.LoadBagItem(self.data.bag, self.data.slot) end end)
			r:SetScript("OnEnter", function(self)
				if self.data then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.data.link); GameTooltip:Show() end
			end)
			r:SetScript("OnLeave", GameTooltip_Hide)
		end,
		function(r, e)
			r.icon:SetTexture(e.tex)
			r.name:SetText(e.name); r.name:SetTextColor(A.QualityColor(e.quality))
			r.count:SetText("×" .. e.count)
			r.price:SetText(e.market and A.Money(e.market, true) or "|cff808080sin precio|r")
		end)
	ui.bagList:SetPoint("TOPLEFT", 2, -4); ui.bagList:SetPoint("BOTTOMRIGHT", -2, 4)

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
			if self.bagT > 0.5 then self.bagDirty, self.bagT = nil, 0; ui.bagList:SetData(BagItems(), true) end
		end
	end)
	v:SetScript("OnShow", function()
		SetDuration(A.db.duracion or 2)
		ui.bagList:SetData(BagItems())
		S.UpdateSlot()
	end)
end

-- Alt+clic en las bolsas: poner a la venta en la ventana moderna
do
	local orig = ContainerFrameItemButton_OnModifiedClick
	ContainerFrameItemButton_OnModifiedClick = function(self, button, ...)
		if A.Main and A.Main:IsShown() and IsAltKeyDown() and button == "LeftButton" then
			if A.current ~= "vender" then A.Select("vender") end
			S.LoadBagItem(self:GetParent():GetID(), self:GetID())
			return
		end
		return orig(self, button, ...)
	end
end

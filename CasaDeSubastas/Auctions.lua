--[[ Casa de Subastas - Auctions.lua: pestaña Subastas (mis subastas y mis pujas) ]]
local _, ns = ...
local A = ns.A
local W = A.W

local ui = {}
local modo = "owner"   -- "owner" = mis subastas, "bidder" = mis pujas

local function Read(which)
	local out = {}
	local n = GetNumAuctionItems(which)
	for i = 1, n do
		local name, tex, count, quality, canUse, level, minBid, minInc, buyout, bid, highBidder, owner, saleStatus = GetAuctionItemInfo(which, i)
		if name then
			out[#out + 1] = {
				modo = which, index = i, name = name, tex = tex, count = count or 1, quality = quality or 1, minBid = minBid or 0, minInc = minInc or 0,
				buyout = buyout or 0, bid = bid or 0, highBidder = highBidder, owner = owner, sold = (saleStatus == 1),
				link = GetAuctionItemLink(which, i), timeLeft = GetAuctionItemTimeLeft(which, i),
			}
		end
	end
	return out
end

-- ¿sigue en su sitio la subasta elegida? (la lista del servidor puede haberse movido)
local function Sigue(e)
	local name, _, count, _, _, _, _, _, buyout = GetAuctionItemInfo(modo, e.index)
	if name == e.name and count == e.count and (buyout or 0) == e.buyout then return true end
	A.SetStatus("La lista ha cambiado: elige la subasta otra vez.", { 1, 0.5, 0.3 })
	ui.Pedir()
	return false
end

local function UpdateButtons()
	local e = ui.list.selected
	if modo == "owner" then
		ui.cancel:Show(); ui.buyNow:Hide(); ui.bidMore:Hide()
		if e and not e.sold then ui.cancel:Enable() else ui.cancel:Disable() end
	else
		ui.cancel:Hide(); ui.buyNow:Show(); ui.bidMore:Show()
		if e and e.buyout > 0 then ui.buyNow:Enable() else ui.buyNow:Disable() end
		if e and not e.highBidder then ui.bidMore:Enable() else ui.bidMore:Disable() end
	end
end

local function Refresh()
	local data = Read(modo)
	-- la lista se rehace con cada aviso del servidor: se conserva lo elegido
	local s = ui.list.selected
	ui.list.selected = nil
	if s and s.modo == modo then
		for _, e in ipairs(data) do
			if e.link == s.link and e.count == s.count and e.buyout == s.buyout and e.minBid == s.minBid and (e.index == s.index or not ui.list.selected) then ui.list.selected = e end
		end
	end
	ui.list:SetData(data, true)
	local total, vendidas = 0, 0
	for _, e in ipairs(data) do
		if modo == "bidder" then
			if e.highBidder then total = total + e.bid end   -- solo está retenido el oro de las que vas ganando
		elseif e.sold then vendidas = vendidas + 1
		else total = total + (e.buyout > 0 and e.buyout or e.bid > 0 and e.bid or e.minBid) end
	end
	if modo == "owner" then
		ui.summary:SetText(#data .. " subastas · valor " .. A.Money(total, true) .. (vendidas > 0 and (" · |cff40ff40" .. vendidas .. (vendidas == 1 and " vendida|r" or " vendidas|r")) or ""))
		ui.empty:SetText("No tienes subastas publicadas.")
	else
		ui.summary:SetText(#data .. " pujas · comprometido " .. A.Money(total, true))
		ui.empty:SetText("No tienes pujas activas.")
	end
	if #data == 0 then ui.empty:Show() else ui.empty:Hide() end
	UpdateButtons()
end

local function Ask()
	if not A.abierta then return end
	if modo == "owner" then GetOwnerAuctionItems() else GetBidderAuctionItems() end
	Refresh()
end

ui.Pedir = Ask

local function SetMode(m)
	modo = m
	ui.bOwner:SetElegido(m == "owner")
	ui.bBidder:SetElegido(m == "bidder")
	A.Main.title:SetText(m == "owner" and "Mis subastas" or "Mis pujas")
	ui.header.cols[5].fs:SetText(m == "owner" and "Estado" or "Vas ganando")
	Ask()
end

function A.Build_subastas(v)
	ui.bOwner = W.Button(v, "Mis subastas", 130, 28, "oscuro")
	ui.bOwner:SetPoint("TOPLEFT", 62, -3)
	ui.bOwner:SetScript("OnClick", function() SetMode("owner") end)
	ui.bBidder = W.Button(v, "Mis pujas", 130, 28, "oscuro")
	ui.bBidder:SetPoint("LEFT", ui.bOwner, "RIGHT", 10, 0)
	ui.bBidder:SetScript("OnClick", function() SetMode("bidder") end)
	local upd = W.Button(v, "Actualizar", 120, 28, "oscuro")
	upd:SetPoint("TOPRIGHT", 0, -3)
	upd:SetScript("OnClick", Ask)
	ui.summary = W.Text(v, "GameFontHighlightSmall")
	ui.summary:SetPoint("RIGHT", upd, "LEFT", -12, 0)
	ui.summary:SetJustifyH("RIGHT")

	local box = CreateFrame("Frame", nil, v)
	box:SetPoint("TOPLEFT", 0, -38); box:SetPoint("BOTTOMRIGHT", 0, 40)
	W.Inset(box)
	local T = W.Table(box, "CasaDeSubastasMias", {
		{ text = "Objeto", flex = true, objeto = true }, { text = "Cantidad", width = 80, just = "CENTER" }, { text = "Puja", width = 140 }, { text = "Compra", width = 140 },
		{ text = "Estado", width = 110 }, { text = "Tiempo", width = 170 },
	}, {
		rowH = 38,
		build = function(r)
			r:SetScript("OnClick", function(self)
				if not self.data then return end
				if IsModifiedClick("CHATLINK") and self.data.link then ChatEdit_InsertLink(self.data.link); return end
				ui.list:Select(self.data); UpdateButtons()
			end)
		end,
		update = function(r, e)
			W.Objeto(r, e.tex, e.name, e.quality)
			local mp, previo = A.PrecioMercado(e.name)
			if mp and previo and e.buyout > 0 then
				local pct = math.floor(((e.buyout / e.count) / mp - 1) * 100 + 0.5)
				local col = pct > 5 and "|cffff6040" or (pct < -5 and "|cff40ff40" or "|cffc0c0c0")
				r.sub:SetText("Mercado " .. A.Money(mp, true) .. "  " .. col .. (pct > 0 and "+" or "") .. pct .. "%|r")
			else
				r.sub:SetText(mp and "Mercado " .. A.Money(mp, true) or "")
			end
			r.c[2]:SetText(e.count)
			r.c[3]:SetText(e.bid > 0 and A.Money(e.bid, true) or ("|cff808080" .. A.Money(e.minBid, true) .. "|r"))
			r.c[4]:SetText(e.buyout > 0 and A.Money(e.buyout, true) or "|cff808080—|r")
			if modo == "owner" then
				if e.sold then r.c[5]:SetText("|cff40ff40Vendida|r")
				elseif e.bid > 0 then r.c[5]:SetText("|cffffd100Con pujas|r")
				else r.c[5]:SetText("|cffc0c0c0En venta|r") end
			else
				r.c[5]:SetText(e.highBidder and "|cff40ff40Sí|r" or "|cffff6040Superada|r")
			end
			r.c[6]:SetText(e.sold and "" or (A.TIEMPO_LARGO[e.timeLeft or 0] or ""))
		end,
	})
	ui.list, ui.header, ui.empty = T.list, T.header, T.empty

	ui.cancel = W.Button(v, "Cancelar subasta", 180, 28, "rojo")
	ui.cancel:SetPoint("BOTTOMRIGHT", 0, 4)
	ui.cancel:SetScript("OnClick", function()
		local e = ui.list.selected
		if not e or not Sigue(e) then return end
		A.pedido = GetTime()
		CancelAuction(e.index)
		A.SetStatus("Subasta cancelada: " .. e.name .. (e.bid > 0 and " (se devuelve la puja al comprador)" or ""), { 1, 0.85, 0.3 })
		ui.list.selected = nil
		UpdateButtons()
	end)
	ui.buyNow = W.Button(v, "Comprar ya", 160, 28, "rojo")
	ui.buyNow:SetPoint("BOTTOMRIGHT", 0, 4)
	ui.buyNow:SetScript("OnClick", function()
		local e = ui.list.selected
		if not e or e.buyout == 0 or not Sigue(e) then return end
		if e.buyout > GetMoney() then A.SetStatus("No tienes dinero suficiente.", { 1, 0.4, 0.4 }); return end
		A.pedido = GetTime()
		PlaceAuctionBid("bidder", e.index, e.buyout)
		A.SetStatus("Comprado: " .. e.name .. " por " .. A.Money(e.buyout), { 0.6, 1, 0.6 })
	end)
	ui.bidMore = W.Button(v, "Pujar de nuevo", 150, 28, "oscuro")
	ui.bidMore:SetPoint("RIGHT", ui.buyNow, "LEFT", -10, 0)
	ui.bidMore:SetScript("OnClick", function()
		local e = ui.list.selected
		if not e or not Sigue(e) then return end
		local amount = (e.bid > 0 and e.bid + e.minInc) or e.minBid
		if e.buyout > 0 and amount >= e.buyout then amount = e.buyout end
		if amount > GetMoney() then A.SetStatus("No tienes dinero suficiente.", { 1, 0.4, 0.4 }); return end
		A.pedido = GetTime()
		PlaceAuctionBid("bidder", e.index, amount)
		A.SetStatus("Nueva puja de " .. A.Money(amount) .. " por " .. e.name, { 0.6, 1, 0.6 })
	end)
	local help = W.Text(v, "GameFontDisableSmall")
	help:SetPoint("BOTTOMLEFT", 6, 12)
	help:SetText("Mayús+clic: enlazar en el chat · El estado se actualiza solo al vender o pujar")

	v:RegisterEvent("AUCTION_OWNED_LIST_UPDATE")
	v:RegisterEvent("AUCTION_BIDDER_LIST_UPDATE")
	v:SetScript("OnEvent", function(self, event)
		if not self:IsVisible() then return end
		if (event == "AUCTION_OWNED_LIST_UPDATE" and modo == "owner") or (event == "AUCTION_BIDDER_LIST_UPDATE" and modo == "bidder") then Refresh() end
	end)
	v:SetScript("OnShow", function() SetMode(modo) end)
end

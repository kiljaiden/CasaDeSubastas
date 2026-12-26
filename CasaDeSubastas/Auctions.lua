--[[ Casa de Subastas - Auctions.lua: pestaña Subastas (mis subastas y mis pujas) ]]
local _, ns = ...
local A = ns.A
local W = A.W
local M = A.MEDIA

local ui = {}
local modo = "owner"   -- "owner" = mis subastas, "bidder" = mis pujas

local function Read(which)
	local out = {}
	local n = GetNumAuctionItems(which)
	for i = 1, n do
		local name, tex, count, quality, canUse, level, minBid, minInc, buyout, bid, highBidder, owner, saleStatus = GetAuctionItemInfo(which, i)
		if name then
			out[#out + 1] = {
				index = i, name = name, tex = tex, count = count or 1, quality = quality or 1, minBid = minBid or 0, minInc = minInc or 0,
				buyout = buyout or 0, bid = bid or 0, highBidder = highBidder, owner = owner, sold = (saleStatus == 1),
				link = GetAuctionItemLink(which, i), timeLeft = GetAuctionItemTimeLeft(which, i),
			}
		end
	end
	return out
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
	ui.list.selected = nil
	ui.list:SetData(data, true)
	local total = 0
	for _, e in ipairs(data) do if not e.sold then total = total + (e.buyout > 0 and e.buyout or e.bid > 0 and e.bid or e.minBid) end end
	if modo == "owner" then
		ui.summary:SetText(#data .. " subastas · valor de compra " .. A.Money(total, true))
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

local function SetMode(m)
	modo = m
	ui.bOwner.bg:SetFile(M .. (m == "owner" and "cat_sel" or "oscuro"))
	ui.bBidder.bg:SetFile(M .. (m == "bidder" and "cat_sel" or "oscuro"))
	A.Main.title:SetText(m == "owner" and "Mis subastas" or "Mis pujas")
	ui.header.cols[5].fs:SetText(m == "owner" and "Estado" or "Vas ganando")
	Ask()
end

function A.Build_subastas(v)
	ui.bOwner = W.Button(v, "Mis subastas", 130, 24, "oscuro")
	ui.bOwner:SetPoint("TOPLEFT", 0, -4)
	ui.bOwner:SetScript("OnClick", function() SetMode("owner") end)
	ui.bBidder = W.Button(v, "Mis pujas", 130, 24, "oscuro")
	ui.bBidder:SetPoint("LEFT", ui.bOwner, "RIGHT", 6, 0)
	ui.bBidder:SetScript("OnClick", function() SetMode("bidder") end)
	local upd = W.Button(v, "Actualizar", 110, 24, "oscuro")
	upd:SetPoint("TOPRIGHT", 0, -4)
	upd:SetScript("OnClick", Ask)
	ui.summary = W.Text(v, "GameFontHighlightSmall")
	ui.summary:SetPoint("RIGHT", upd, "LEFT", -12, 0)
	ui.summary:SetJustifyH("RIGHT")

	local box = CreateFrame("Frame", nil, v)
	box:SetPoint("TOPLEFT", 0, -36); box:SetPoint("BOTTOMRIGHT", 0, 34)
	W.Inset(box, 0.75)
	local cols = {
		{ text = "Objeto", width = 300 }, { text = "Cantidad", width = 76 }, { text = "Puja", width = 130 }, { text = "Compra", width = 130 },
		{ text = "Estado", width = 110 }, { text = "Tiempo" },
	}
	ui.header = W.Header(box, cols)
	ui.header:SetPoint("TOPLEFT", 1, -1); ui.header:SetPoint("TOPRIGHT", -1, -1)
	ui.list = W.List(box, "CasaDeSubastasMias", 32, 12,
		function(r)
			r.icon = r:CreateTexture(nil, "ARTWORK")
			r.icon:SetWidth(26); r.icon:SetHeight(26); r.icon:SetPoint("LEFT", 6, 0); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
			r.name = W.Text(r, "GameFontNormal"); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 5); r.name:SetWidth(258)
			r.mkt = W.Text(r, "GameFontDisableSmall"); r.mkt:SetPoint("LEFT", r.icon, "RIGHT", 8, -8); r.mkt:SetWidth(258)
			r.c = {}
			local x = 300
			for i = 2, #cols do
				local fs = W.Text(r, "GameFontHighlightSmall"); fs:SetPoint("LEFT", x + 8, 0)
				if cols[i].width then fs:SetWidth(cols[i].width - 12) end
				r.c[i] = fs; x = x + (cols[i].width or 0)
			end
			r:SetScript("OnClick", function(self, button)
				if not self.data then return end
				if IsModifiedClick("CHATLINK") and self.data.link then ChatEdit_InsertLink(self.data.link); return end
				ui.list:Select(self.data); UpdateButtons()
			end)
			r:SetScript("OnEnter", function(self)
				if self.data and self.data.link then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.data.link); GameTooltip:Show() end
			end)
			r:SetScript("OnLeave", GameTooltip_Hide)
		end,
		function(r, e)
			r.icon:SetTexture(e.tex)
			r.name:SetText(e.name); r.name:SetTextColor(A.QualityColor(e.quality))
			local mp = A.PrecioMercado(e.name)
			if mp and e.buyout > 0 then
				local pct = math.floor(((e.buyout / e.count) / mp - 1) * 100 + 0.5)
				local col = pct > 5 and "|cffff6040" or (pct < -5 and "|cff40ff40" or "|cffc0c0c0")
				r.mkt:SetText("Mercado " .. A.Money(mp, true) .. "  " .. col .. (pct > 0 and "+" or "") .. pct .. "%|r")
			else
				r.mkt:SetText("")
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
		end)
	ui.list:SetPoint("TOPLEFT", 2, -27); ui.list:SetPoint("BOTTOMRIGHT", -2, 4)
	ui.empty = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	ui.empty:SetPoint("TOP", 0, -80)

	ui.cancel = W.Button(v, "Cancelar subasta", 170, 26, "rojo")
	ui.cancel:SetPoint("BOTTOMRIGHT", 0, 2)
	ui.cancel:SetScript("OnClick", function()
		local e = ui.list.selected
		if not e then return end
		CancelAuction(e.index)
		A.SetStatus("Subasta cancelada: " .. e.name .. (e.bid > 0 and " (se devuelve la puja al comprador)" or ""), { 1, 0.85, 0.3 })
		ui.list.selected = nil
		UpdateButtons()
	end)
	ui.buyNow = W.Button(v, "Comprar ya", 150, 26, "rojo")
	ui.buyNow:SetPoint("BOTTOMRIGHT", 0, 2)
	ui.buyNow:SetScript("OnClick", function()
		local e = ui.list.selected
		if not e or e.buyout == 0 then return end
		if e.buyout > GetMoney() then A.SetStatus("No tienes dinero suficiente.", { 1, 0.4, 0.4 }); return end
		PlaceAuctionBid("bidder", e.index, e.buyout)
		A.SetStatus("Comprado: " .. e.name .. " por " .. A.Money(e.buyout), { 0.6, 1, 0.6 })
	end)
	ui.bidMore = W.Button(v, "Pujar de nuevo", 140, 26, "oscuro")
	ui.bidMore:SetPoint("RIGHT", ui.buyNow, "LEFT", -6, 0)
	ui.bidMore:SetScript("OnClick", function()
		local e = ui.list.selected
		if not e then return end
		local amount = (e.bid > 0 and e.bid + e.minInc) or e.minBid
		if e.buyout > 0 and amount >= e.buyout then amount = e.buyout end
		if amount > GetMoney() then A.SetStatus("No tienes dinero suficiente.", { 1, 0.4, 0.4 }); return end
		PlaceAuctionBid("bidder", e.index, amount)
		A.SetStatus("Nueva puja de " .. A.Money(amount) .. " por " .. e.name, { 0.6, 1, 0.6 })
	end)
	local help = W.Text(v, "GameFontDisableSmall")
	help:SetPoint("BOTTOMLEFT", 4, 10)
	help:SetText("Mayús+clic: enlazar en el chat · El estado se actualiza solo al vender o pujar")

	v:RegisterEvent("AUCTION_OWNED_LIST_UPDATE")
	v:RegisterEvent("AUCTION_BIDDER_LIST_UPDATE")
	v:SetScript("OnEvent", function(self, event)
		if not self:IsVisible() then return end
		if (event == "AUCTION_OWNED_LIST_UPDATE" and modo == "owner") or (event == "AUCTION_BIDDER_LIST_UPDATE" and modo == "bidder") then Refresh() end
	end)
	v:SetScript("OnShow", function() SetMode(modo) end)
end

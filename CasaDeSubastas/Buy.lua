--[[ Casa de Subastas - Buy.lua: pestaña Comprar (categorías, buscador, filtros, resultados, favoritos y detalle) ]]
local _, ns = ...
local A = ns.A
local W = A.W
local M = A.MEDIA
local Q = A.Query

local B = {}
A.Buy = B

local RAREZAS = {
	{ q = 0, t = "Pobre" }, { q = 1, t = "Común" }, { q = 2, t = "Poco común" }, { q = 3, t = "Raro" },
	{ q = 4, t = "Épico" }, { q = 5, t = "Legendario" }, { q = 6, t = "Artefacto" }, { q = 7, t = "Reliquia" },
}

local TIP = "Consejo: haz clic derecho en un objeto para convertirlo en favorito.\nLos favoritos aparecen al instante, con su precio guardado, al pulsar la estrella."

-- ---------------------------------------------------------------- estado

local cats, expanded, selCat = nil, {}, nil      -- selCat = { clase, subclase }
local groups, byKey = {}, {}
local sortKey, sortAsc = "precio", true
local ui = {}

local function Unit(e) return (e.buyout and e.buyout > 0) and (e.buyout / e.count) or nil end

-- ---------------------------------------------------------------- categorías

local function LoadCats()
	if cats then return end
	cats = {}
	local classes = { GetAuctionItemClasses() }
	for i, name in ipairs(classes) do
		cats[#cats + 1] = { name = name, clase = i, subs = { GetAuctionItemSubClasses(i) } }
	end
end

local function CatRows()
	LoadCats()
	local rows = {}
	for _, c in ipairs(cats) do
		rows[#rows + 1] = { name = c.name, clase = c.clase, nivel = 0, tieneSubs = #c.subs > 0 }
		if expanded[c.clase] then
			for j, s in ipairs(c.subs) do rows[#rows + 1] = { name = s, clase = c.clase, subclase = j, nivel = 1 } end
		end
	end
	return rows
end

local function IsSelectedCat(d)
	return selCat and selCat.clase == d.clase and selCat.subclase == d.subclase
end

-- ---------------------------------------------------------------- filtros

local function FiltroActivo()
	local f = A.db.filtro
	if f.minNivel or f.maxNivel or f.usables or f.soloCompra then return true end
	for i = 1, #RAREZAS do if not f.calidades[i] then return true end end
	return false
end

local function Params(name)
	local f = A.db.filtro
	return {
		name = name or "", minNivel = f.minNivel, maxNivel = f.maxNivel,
		clase = selCat and selCat.clase, subclase = selCat and selCat.subclase,
		usables = f.usables, calidades = f.calidades, soloCompra = f.soloCompra,
	}
end

-- ---------------------------------------------------------------- resultados

local function SortGroups()
	local k, asc = sortKey, sortAsc
	table.sort(groups, function(a, b)
		local va, vb
		if k == "nombre" then va, vb = a.name or "", b.name or ""
		elseif k == "disponible" then va, vb = a.avail or 0, b.avail or 0
		else
			va, vb = a.minUnit, b.minUnit
			if not va and not vb then return (a.name or "") < (b.name or "") end
			if not va then return false end
			if not vb then return true end
		end
		if va == vb then return (a.name or "") < (b.name or "") end
		if asc then return va < vb else return va > vb end
	end)
	ui.header:SetSort(sortKey, sortAsc)
end

local function ShowGroups(keepScroll)
	SortGroups()
	ui.list:SetData(groups, keepScroll)
	if #groups == 0 then ui.empty:Show() else ui.empty:Hide() end
end

local function ResetResults()
	groups, byKey = {}, {}
	ui.list.selected = nil
end

local function AddEntries(entries)
	for _, e in ipairs(entries) do
		local key = A.ItemKey(e.link) or e.name
		local g = byKey[key]
		if not g or g.fromDB then
			if g and g.fromDB then
				g.fromDB, g.auctions, g.avail, g.minUnit = nil, {}, 0, nil
			else
				g = { key = key, name = e.name, link = e.link, tex = e.tex, quality = e.quality, level = e.level, auctions = {}, avail = 0 }
				byKey[key] = g
				groups[#groups + 1] = g
			end
		end
		g.auctions[#g.auctions + 1] = e
		g.avail = g.avail + e.count
		local u = Unit(e)
		if u and (not g.minUnit or u < g.minUnit) then g.minUnit = u end
	end
end

function B.Search(list, maxPages, texto)
	if not A.abierta then A.SetStatus("La casa de subastas está cerrada.", { 1, 0.4, 0.4 }); return end
	B.CloseDetail()
	ui.filterPanel:Hide()
	ResetResults()
	ShowGroups()
	ui.empty:SetText("Buscando...")
	ui.spinner:Show()
	Q:Start({
		list = list,
		maxPages = maxPages,
		onProgress = function(t) A.SetStatus(t) end,
		onPage = function(entries)
			AddEntries(entries)
			ShowGroups(true)
		end,
		onDone = function(cancelled)
			ui.spinner:Hide()
			if cancelled then A.SetStatus("Búsqueda cancelada.", { 0.8, 0.8, 0.8 }); return end
			local n = 0
			for _, g in ipairs(groups) do n = n + #g.auctions end
			A.SetStatus(n .. " subastas de " .. #groups .. " objetos" .. (texto and (" · " .. texto) or ""), { 0.6, 1, 0.6 })
			ui.empty:SetText("No se encontraron subastas.")
			ShowGroups(true)
		end,
	})
end

local function DoSearch()
	local txt = ui.search:GetText()
	ui.search:ClearFocus()
	B.Search({ Params(txt) })
end

-- Favoritos: precios de Auctionator al instante y búsqueda real de cada uno
local function ShowFavorites()
	B.CloseDetail()
	Q:Cancel()
	ResetResults()
	local list = {}
	for key, fav in pairs(A.db.favoritos) do
		local name, link, quality, level, _, _, _, _, _, tex = GetItemInfo(fav.l or fav.n)
		local g = { key = key, name = fav.n, link = link or fav.l, tex = tex, quality = quality or 1, level = level, auctions = {}, avail = 0,
			minUnit = A.PrecioMercado(fav.n), fromDB = true }
		byKey[key] = g
		groups[#groups + 1] = g
		list[#list + 1] = { name = fav.n, exacto = true }
	end
	ShowGroups()
	if #list == 0 then
		ui.empty:SetText("Aún no tienes favoritos.\nHaz clic derecho en un objeto de la lista para añadirlo.")
		ui.empty:Show()
		return
	end
	A.SetStatus("Favoritos: precios guardados. Buscando los actuales...")
	if A.abierta then
		ui.spinner:Show()
		Q:Start({
			list = list, maxPages = 3,
			onProgress = function(t) A.SetStatus(t) end,
			onPage = function(entries) AddEntries(entries); ShowGroups(true) end,
			onDone = function(cancelled)
				ui.spinner:Hide()
				if not cancelled then A.SetStatus("Favoritos actualizados.", { 0.6, 1, 0.6 }) end
				ShowGroups(true)
			end,
		})
	end
end

local function ToggleFavorite(g)
	if not g or not g.key then return end
	if A.db.favoritos[g.key] then
		A.db.favoritos[g.key] = nil
		A.Print(g.name .. " ya no es favorito.")
	else
		A.db.favoritos[g.key] = { n = g.name, l = g.link }
		A.Print(g.name .. " añadido a favoritos.")
	end
	ui.list:Refresh()
end

-- ---------------------------------------------------------------- detalle de un objeto

local detail = {}
local ready = nil   -- subasta localizada y lista para confirmar

local function DetailRows(g)
	local t = {}
	for _, e in ipairs(g.auctions) do t[#t + 1] = e end
	table.sort(t, function(a, b)
		local ua, ub = Unit(a), Unit(b)
		if ua and ub then if ua == ub then return a.count < b.count end return ua < ub end
		if ua then return true end
		if ub then return false end
		return a.minBid < b.minBid
	end)
	return t
end

local function NextBid(e)
	if e.bid and e.bid > 0 then return e.bid + (e.minInc or 0) end
	return e.minBid
end

local function UpdateDetailButtons()
	local e = detail.list.selected
	ready = (ready and ready.entry == e) and ready or nil
	if not e then
		detail.buy:Disable(); detail.bidBtn:Disable()
		detail.buy:SetText("Comprar"); detail.bidBtn:SetText("Pujar")
		detail.info:SetText("Selecciona una subasta de la lista.")
		return
	end
	local u = Unit(e)
	detail.info:SetText(e.count .. " × " .. (e.name or "") .. "   ·   " .. (e.buyout > 0 and ("compra " .. A.Money(e.buyout)) or "solo puja") ..
		"   ·   puja mínima " .. A.Money(NextBid(e)))
	if e.buyout > 0 and not (e.owner and e.owner == UnitName("player")) then detail.buy:Enable() else detail.buy:Disable() end
	if not (e.owner and e.owner == UnitName("player")) and not e.highBidder then detail.bidBtn:Enable() else detail.bidBtn:Disable() end
	if ready and ready.action == "buy" then detail.buy:SetText("Confirmar compra") else detail.buy:SetText("Comprar") end
	if ready and ready.action == "bid" then detail.bidBtn:SetText("Confirmar puja") else detail.bidBtn:SetText("Pujar") end
end

local function RefreshDetail()
	local g = detail.group
	if not g then return end
	detail.rows = DetailRows(g)
	detail.list:SetData(detail.rows, true)
	detail.sub:SetText((#g.auctions) .. " subastas · " .. (g.avail or 0) .. " disponibles")
	UpdateDetailButtons()
end

local function RemoveEntry(e)
	local g = detail.group
	if not g then return end
	for i, x in ipairs(g.auctions) do
		if x == e then table.remove(g.auctions, i); break end
	end
	g.avail = 0; g.minUnit = nil
	for _, x in ipairs(g.auctions) do
		g.avail = g.avail + x.count
		local u = Unit(x)
		if u and (not g.minUnit or u < g.minUnit) then g.minUnit = u end
	end
	detail.list.selected = nil
	ready = nil
	RefreshDetail()
end

-- Primer clic: localiza la subasta en el servidor. Segundo clic: compra o puja.
local function Act(action)
	local e = detail.list.selected
	if not e then return end
	local amount = (action == "buy") and e.buyout or NextBid(e)
	if amount > GetMoney() then A.SetStatus("No tienes dinero suficiente.", { 1, 0.4, 0.4 }); return end
	if ready and ready.entry == e and ready.action == action and Q:StillThere(e) then
		PlaceAuctionBid("list", e.index, amount)
		A.SetStatus((action == "buy" and "Comprado: " or "Puja hecha: ") .. e.count .. " × " .. e.name .. " por " .. A.Money(amount), { 0.6, 1, 0.6 })
		PlaySound("LOOTWINDOWCOINSOUND")
		if action == "buy" then RemoveEntry(e) else e.bid = amount; e.highBidder = true; ready = nil; RefreshDetail() end
		return
	end
	ready = nil
	if Q:StillThere(e) then
		ready = { entry = e, action = action }
		UpdateDetailButtons()
		A.SetStatus("Subasta lista. Pulsa «" .. (action == "buy" and "Confirmar compra" or "Confirmar puja") .. "» (" .. A.Money(amount) .. ").", { 1, 0.85, 0.3 })
		return
	end
	detail.buy:Disable(); detail.bidBtn:Disable()
	Q:Locate(e, function(found, cancelled)
		if cancelled then UpdateDetailButtons(); return end
		if found then
			e.index, e.page = found.index, found.page
			ready = { entry = e, action = action }
			UpdateDetailButtons()
			A.SetStatus("Subasta localizada. Pulsa «" .. (action == "buy" and "Confirmar compra" or "Confirmar puja") .. "» (" .. A.Money(amount) .. ").", { 1, 0.85, 0.3 })
		else
			A.SetStatus("Esa subasta ya no está (vendida, cancelada o caducada).", { 1, 0.5, 0.3 })
			RemoveEntry(e)
		end
	end, function(t) A.SetStatus("Localizando la subasta... " .. t:gsub("^Buscando%.%.%. ", "")) end)
end

function B.OpenDetail(g)
	detail.group = g
	ready = nil
	detail.list.selected = nil
	detail.icon:SetTexture(g.tex)
	local r, gg, b = A.QualityColor(g.quality)
	detail.name:SetText(g.name or "")
	detail.name:SetTextColor(r, gg, b)
	local mp = A.PrecioMercado(g.name)
	detail.market:SetText("Mercado: " .. A.Money(mp, true) .. "     Más barato ahora: " .. A.Money(g.minUnit, true))
	detail.spark:SetValues(A.Historial(g.name, 14))
	ui.results:Hide()
	detail.frame:Show()
	RefreshDetail()
	if g.fromDB or #g.auctions == 0 then B.RefreshItem() end
end

function B.CloseDetail()
	if detail.frame then detail.frame:Hide() end
	if ui.results then ui.results:Show() end
	ready = nil
end

-- Vuelve a buscar solo este objeto
function B.RefreshItem()
	local g = detail.group
	if not g or not A.abierta then return end
	g.auctions, g.avail, g.minUnit, g.fromDB = {}, 0, nil, nil
	RefreshDetail()
	ui.spinner:Show()
	Q:Start({
		list = { { name = g.name, exacto = true } }, maxPages = 20,
		onProgress = function(t) A.SetStatus(t) end,
		onPage = function(entries)
			for _, e in ipairs(entries) do
				if (A.ItemKey(e.link) or e.name) == g.key then
					g.auctions[#g.auctions + 1] = e
					g.avail = g.avail + e.count
					local u = Unit(e)
					if u and (not g.minUnit or u < g.minUnit) then g.minUnit = u end
				end
			end
			RefreshDetail()
		end,
		onDone = function()
			ui.spinner:Hide()
			A.SetStatus(#g.auctions .. " subastas de " .. g.name, { 0.6, 1, 0.6 })
			detail.market:SetText("Mercado: " .. A.Money(A.PrecioMercado(g.name), true) .. "     Más barato ahora: " .. A.Money(g.minUnit, true))
			RefreshDetail()
		end,
	})
end

-- ---------------------------------------------------------------- construcción

local function BuildFilterPanel(v, anchor)
	local p = CreateFrame("Frame", "CasaDeSubastasFiltro", v)
	p:SetFrameStrata("DIALOG")
	p:SetWidth(200); p:SetHeight(340)
	p:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
	p:EnableMouse(true)
	p:Hide()
	local bg = p:CreateTexture(nil, "BACKGROUND")
	bg:SetTexture(0.03, 0.035, 0.07, 0.97); bg:SetAllPoints(p)
	W.MetalBorder(p, 4)

	local y = -12
	local function label(t)
		local fs = W.Text(p, "GameFontNormalSmall")
		fs:SetPoint("TOPLEFT", 12, y); fs:SetText(t)
		y = y - 16
		return fs
	end
	label("Rango de niveles")
	local f = A.db.filtro
	local minE = W.Edit(p, 46, 22, true); minE:SetPoint("TOPLEFT", 12, y); minE:SetMaxLetters(2)
	local dash = W.Text(p, "GameFontHighlight"); dash:SetPoint("LEFT", minE, "RIGHT", 4, 0); dash:SetText("-")
	local maxE = W.Edit(p, 46, 22, true); maxE:SetPoint("LEFT", dash, "RIGHT", 4, 0); maxE:SetMaxLetters(2)
	minE:SetScript("OnTextChanged", function(self) f.minNivel = tonumber(self:GetText()); B.UpdateReset() end)
	maxE:SetScript("OnTextChanged", function(self) f.maxNivel = tonumber(self:GetText()); B.UpdateReset() end)
	minE:SetScript("OnEnterPressed", DoSearch); maxE:SetScript("OnEnterPressed", DoSearch)
	ui.minE, ui.maxE = minE, maxE
	y = y - 30

	local checks = {}
	local function check(key, text)
		local c = W.Check(p, "CasaDeSubastasFiltro_" .. key, text, function(self) f[key] = self:GetChecked() and true or false; B.UpdateReset() end)
		c:SetPoint("TOPLEFT", 8, y)
		checks[key] = c
		y = y - 20
	end
	check("usables", "Solo utilizables")
	check("soloCompra", "Solo con precio de compra")
	y = y - 6
	label("Rareza")
	ui.qChecks = {}
	for i, r in ipairs(RAREZAS) do
		local c = W.Check(p, "CasaDeSubastasFiltro_Q" .. i, r.t, function(self) f.calidades[i] = self:GetChecked() and true or false; B.UpdateReset() end)
		c:SetPoint("TOPLEFT", 8, y)
		local cr, cg, cb = A.QualityColor(r.q)
		c.label:SetTextColor(cr, cg, cb)
		ui.qChecks[i] = c
		y = y - 18
	end
	y = y - 8
	local scan = W.Button(p, "Escaneo completo", 176, 22, "oscuro")
	scan:SetPoint("TOPLEFT", 12, y)
	scan:SetScript("OnClick", function()
		p:Hide()
		A.EscaneoCompleto()
	end)
	scan:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine("Escaneo completo")
		GameTooltip:AddLine("Lee toda la casa de subastas y guarda los precios (el rápido, una vez cada 15 minutos; si no, por páginas). Así los favoritos, la venta y los consejos de precio usan datos al día.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	scan:SetScript("OnLeave", GameTooltip_Hide)
	p:SetHeight(-y + 34)

	p:SetScript("OnShow", function()
		minE:SetText(f.minNivel and tostring(f.minNivel) or "")
		maxE:SetText(f.maxNivel and tostring(f.maxNivel) or "")
		checks.usables:SetChecked(f.usables)
		checks.soloCompra:SetChecked(f.soloCompra)
		for i, c in ipairs(ui.qChecks) do c:SetChecked(f.calidades[i]) end
	end)
	return p
end

function B.UpdateReset()
	if FiltroActivo() then ui.reset:Show() else ui.reset:Hide() end
end

local function BuildCategoryRow(r)
	r.cat = W.Slice3(r, M .. "cat", 10, 16 / 256, "BORDER")
	r.text = W.Text(r, "GameFontNormal")
	r.text:SetPoint("LEFT", 10, 1); r.text:SetPoint("RIGHT", -18, 1)
	r.arrow = r:CreateTexture(nil, "OVERLAY")
	r.arrow:SetTexture(M .. "flecha"); r.arrow:SetWidth(10); r.arrow:SetHeight(10)
	r.arrow:SetPoint("RIGHT", -8, 0)
	r:SetScript("OnClick", function(self)
		local d = self.data
		if not d then return end
		if d.nivel == 0 then
			local was = expanded[d.clase]
			expanded = {}
			expanded[d.clase] = not was or not IsSelectedCat(d)
			if IsSelectedCat(d) and was then selCat = nil else selCat = { clase = d.clase } end
		else
			if IsSelectedCat(d) then selCat = { clase = d.clase } else selCat = { clase = d.clase, subclase = d.subclase } end
		end
		PlaySound("igMainMenuOptionCheckBoxOn")
		ui.cats:SetData(CatRows(), true)
		DoSearch()
	end)
end

local function UpdateCategoryRow(r, d)
	local sel = IsSelectedCat(d)
	r.cat:SetFile(M .. (sel and "cat_sel" or "cat"))
	r.text:SetText(d.name)
	r.sel:Hide()
	if d.nivel == 0 then
		r.text:SetPoint("LEFT", 10, 1)
		r.text:SetFontObject(GameFontNormal)
		r.cat:SetColor(1, 1, 1)
		if d.tieneSubs then
			r.arrow:Show()
			-- abierta: flecha girada hacia abajo
			if expanded[d.clase] then r.arrow:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0) else r.arrow:SetTexCoord(0, 1, 0, 1) end
		else
			r.arrow:Hide()
		end
	else
		r.text:SetPoint("LEFT", 22, 1)
		r.text:SetFontObject(GameFontHighlightSmall)
		r.cat:SetColor(0.75, 0.75, 0.75)
		r.arrow:Hide()
	end
	if sel then r.text:SetTextColor(1, 1, 1) elseif d.nivel == 0 then r.text:SetTextColor(1, 0.82, 0) end
end

local function BuildResultRow(r)
	r.price = W.Text(r, "GameFontHighlight")
	r.price:SetPoint("LEFT", 8, 6); r.price:SetWidth(150)
	r.db = W.Text(r, "GameFontDisableSmall")
	r.db:SetPoint("LEFT", 8, -8); r.db:SetWidth(150)
	r.iconBtn = CreateFrame("Frame", nil, r)
	r.iconBtn:SetWidth(30); r.iconBtn:SetHeight(30)
	r.iconBtn:SetPoint("LEFT", 158, 0)
	r.icon = r.iconBtn:CreateTexture(nil, "ARTWORK")
	r.icon:SetAllPoints(r.iconBtn); r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.iconBorder = r.iconBtn:CreateTexture(nil, "OVERLAY")
	r.iconBorder:SetTexture(A.WHITE); r.iconBorder:SetPoint("TOPLEFT", -1, 1); r.iconBorder:SetPoint("BOTTOMRIGHT", 1, -1)
	r.iconBorder:SetDrawLayer("BACKGROUND")
	r.name = W.Text(r, "GameFontNormal")
	r.name:SetPoint("LEFT", r.iconBtn, "RIGHT", 8, 6); r.name:SetPoint("RIGHT", r, "RIGHT", -120, 6)
	r.info = W.Text(r, "GameFontDisableSmall")
	r.info:SetPoint("LEFT", r.iconBtn, "RIGHT", 8, -8); r.info:SetPoint("RIGHT", r, "RIGHT", -120, -8)
	r.star = r:CreateTexture(nil, "OVERLAY")
	r.star:SetTexture(M .. "estrella_on"); r.star:SetWidth(14); r.star:SetHeight(14)
	r.star:SetPoint("TOPLEFT", r.iconBtn, "TOPLEFT", -5, 5)
	r.avail = W.Text(r, "GameFontHighlight")
	r.avail:SetPoint("RIGHT", -12, 0); r.avail:SetJustifyH("RIGHT")
	r:SetScript("OnClick", function(self, button)
		local g = self.data
		if not g then return end
		if button == "RightButton" then ToggleFavorite(g); return end
		if IsModifiedClick("CHATLINK") and g.link then ChatEdit_InsertLink(g.link); return end
		if IsModifiedClick("DRESSUP") and g.link then DressUpItemLink(g.link); return end
		B.OpenDetail(g)
	end)
	r:SetScript("OnEnter", function(self)
		local g = self.data
		if g and g.link then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetHyperlink(g.link)
			GameTooltip:Show()
		end
	end)
	r:SetScript("OnLeave", GameTooltip_Hide)
end

local function UpdateResultRow(r, g)
	r.icon:SetTexture(g.tex or "Interface\\Icons\\INV_Misc_QuestionMark")
	local cr, cg, cb = A.QualityColor(g.quality)
	r.iconBorder:SetVertexColor(cr * 0.8, cg * 0.8, cb * 0.8, 1)
	r.name:SetText(g.name or "?")
	r.name:SetTextColor(cr, cg, cb)
	if g.minUnit then r.price:SetText(A.Money(g.minUnit, true)) else r.price:SetText("|cffa0a0a0Solo puja|r") end
	local mp = A.PrecioMercado(g.name)
	if g.fromDB then
		r.db:SetText("según el mercado")
		r.avail:SetText("|cff808080—|r")
		r.info:SetText(g.level and ("Nivel " .. g.level) or "")
	else
		local txt = ""
		if mp and g.minUnit then
			local pct = math.floor((g.minUnit / mp - 1) * 100 + 0.5)
			if pct <= -5 then txt = "|cff40ff40" .. pct .. "% vs. mercado|r"
			elseif pct >= 5 then txt = "|cffff6040+" .. pct .. "% vs. mercado|r"
			else txt = "precio normal" end
		end
		r.db:SetText(txt)
		r.avail:SetText(g.avail or 0)
		local n = #g.auctions
		r.info:SetText((g.level and g.level > 0 and ("Nivel " .. g.level .. " · ") or "") .. n .. (n == 1 and " subasta" or " subastas"))
	end
	if A.db.favoritos[g.key] then r.star:Show() else r.star:Hide() end
end

local function BuildDetail(parent)
	local d = CreateFrame("Frame", nil, parent)
	d:SetAllPoints(parent)
	d:Hide()
	detail.frame = d

	local back = W.Button(d, "< Volver", 84, 24, "oscuro")
	back:SetPoint("TOPLEFT", 4, -4)
	back:SetScript("OnClick", function() B.CloseDetail() end)

	local ib = CreateFrame("Button", nil, d)
	ib:SetWidth(40); ib:SetHeight(40)
	ib:SetPoint("TOPLEFT", back, "TOPRIGHT", 12, 6)
	detail.icon = ib:CreateTexture(nil, "ARTWORK")
	detail.icon:SetAllPoints(ib); detail.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	ib:SetScript("OnEnter", function(self)
		if detail.group and detail.group.link then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(detail.group.link); GameTooltip:Show() end
	end)
	ib:SetScript("OnLeave", GameTooltip_Hide)
	ib:SetScript("OnClick", function() if detail.group and detail.group.link and IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(detail.group.link) end end)

	detail.name = W.Text(d, "GameFontNormalLarge")
	detail.name:SetPoint("TOPLEFT", ib, "TOPRIGHT", 10, -2)
	detail.sub = W.Text(d, "GameFontDisableSmall")
	detail.sub:SetPoint("TOPLEFT", detail.name, "BOTTOMLEFT", 0, -4)
	detail.market = W.Text(d, "GameFontHighlightSmall")
	detail.market:SetPoint("TOPRIGHT", d, "TOPRIGHT", -110, -6)
	detail.market:SetJustifyH("RIGHT")
	local sl = W.Text(d, "GameFontDisableSmall")
	sl:SetPoint("TOPRIGHT", d, "TOPRIGHT", -110, -24); sl:SetText("Últimos 14 días")
	detail.spark = W.Spark(d, 96, 26, 14)
	detail.spark:SetPoint("TOPRIGHT", d, "TOPRIGHT", -6, -6)

	local refresh = W.Button(d, "Actualizar", 96, 20, "oscuro")
	refresh:SetPoint("TOPRIGHT", d, "TOPRIGHT", -6, -36)
	refresh:SetScript("OnClick", function() B.RefreshItem() end)

	local box = CreateFrame("Frame", nil, d)
	box:SetPoint("TOPLEFT", 0, -60); box:SetPoint("BOTTOMRIGHT", 0, 36)
	W.Inset(box, 0.75)
	local cols = {
		{ text = "Precio por unidad", width = 150 }, { text = "Cantidad", width = 80 }, { text = "Precio total", width = 150 },
		{ text = "Vendedor", width = 150 }, { text = "Tiempo" },
	}
	local h = W.Header(box, cols)
	h:SetPoint("TOPLEFT", 1, -1); h:SetPoint("TOPRIGHT", -1, -1)
	local list = W.List(box, "CasaDeSubastasDetalle", 22, 14,
		function(r)
			r.c = {}
			local x = 8
			for i, c in ipairs(cols) do
				local fs = W.Text(r, "GameFontHighlightSmall")
				fs:SetPoint("LEFT", x, 0)
				if c.width then fs:SetWidth(c.width - 12) end
				r.c[i] = fs
				x = x + (c.width or 0)
			end
			r:SetScript("OnClick", function(self)
				if self.data then detail.list:Select(self.data); ready = nil; UpdateDetailButtons() end
			end)
			r:SetScript("OnDoubleClick", function(self) if self.data then detail.list:Select(self.data); Act("buy") end end)
		end,
		function(r, e)
			local u = Unit(e)
			r.c[1]:SetText(u and A.Money(u, true) or "|cffa0a0a0Solo puja|r")
			r.c[2]:SetText(e.count)
			r.c[3]:SetText(e.buyout > 0 and A.Money(e.buyout, true) or ("puja " .. A.Money(NextBid(e), true)))
			local mine = e.owner and e.owner == UnitName("player")
			r.c[4]:SetText(mine and "|cff40c0ffTú|r" or (e.owner or "|cff808080?|r"))
			r.c[5]:SetText((A.TIEMPO[e.timeLeft or 0] or "") .. (e.highBidder and "  |cff40ff40(vas ganando)|r" or ""))
		end)
	list:SetPoint("TOPLEFT", 4, -27); list:SetPoint("BOTTOMRIGHT", -2, 4)
	detail.list = list

	detail.info = W.Text(d, "GameFontHighlightSmall")
	detail.info:SetPoint("BOTTOMLEFT", 6, 12)
	detail.buy = W.Button(d, "Comprar", 150, 24, "rojo")
	detail.buy:SetPoint("BOTTOMRIGHT", -2, 4)
	detail.buy:SetScript("OnClick", function() Act("buy") end)
	detail.bidBtn = W.Button(d, "Pujar", 120, 24, "oscuro")
	detail.bidBtn:SetPoint("RIGHT", detail.buy, "LEFT", -6, 0)
	detail.bidBtn:SetScript("OnClick", function() Act("bid") end)
	UpdateDetailButtons()
end

function A.Build_comprar(v)
	-- barra superior
	local fav = W.IconButton(v, 30, M .. "estrella", 20)
	fav:SetPoint("TOPLEFT", 190, -4)
	fav:SetScript("OnClick", ShowFavorites)
	fav:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("Favoritos")
		GameTooltip:AddLine("Muestra tus favoritos con su precio guardado y busca los actuales.", 1, 1, 1, true); GameTooltip:Show()
	end)
	fav:SetScript("OnLeave", GameTooltip_Hide)

	local search = W.Search(v, 300, 26, "Buscar")
	search:SetPoint("LEFT", fav, "RIGHT", 8, 0)
	search:SetScript("OnEnterPressed", DoSearch)
	ui.search = search

	local go = W.Button(v, "Buscar", 150, 24, "rojo")
	go:SetPoint("TOPRIGHT", -2, -6)
	go:SetScript("OnClick", DoSearch)

	local filt = W.Button(v, "Filtro", 110, 24, "oscuro")
	filt:SetPoint("RIGHT", go, "LEFT", -24, 0)
	local arrow = filt:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture(M .. "flecha"); arrow:SetWidth(10); arrow:SetHeight(10); arrow:SetPoint("RIGHT", -8, 0)
	local reset = W.IconButton(v, 20, M .. "xroja", 20)
	reset.bg[1]:Hide(); reset.bg[2]:Hide(); reset.bg[3]:Hide()
	reset:SetPoint("CENTER", filt, "TOPRIGHT", -2, -1)
	reset:SetFrameLevel(filt:GetFrameLevel() + 3)
	reset:SetScript("OnClick", function()
		local f = A.db.filtro
		f.minNivel, f.maxNivel, f.usables, f.soloCompra = nil, nil, false, false
		for i = 1, #RAREZAS do f.calidades[i] = true end
		if ui.filterPanel:IsShown() then ui.filterPanel:Hide(); ui.filterPanel:Show() end
		B.UpdateReset()
	end)
	ui.reset = reset
	ui.filterPanel = BuildFilterPanel(v, filt)
	filt:SetScript("OnClick", function() if ui.filterPanel:IsShown() then ui.filterPanel:Hide() else ui.filterPanel:Show() end end)
	B.UpdateReset()

	-- categorías
	local catBox = CreateFrame("Frame", nil, v)
	catBox:SetPoint("TOPLEFT", 0, -40); catBox:SetPoint("BOTTOMLEFT", 0, 0); catBox:SetWidth(184)
	W.Inset(catBox, 0.6)
	local emb = catBox:CreateTexture(nil, "BORDER")
	emb:SetTexture(M .. "emblema"); emb:SetWidth(128); emb:SetHeight(128)
	emb:SetPoint("BOTTOM", -10, 14); emb:SetVertexColor(0.55, 0.5, 0.4, 0.12)
	local catList = W.List(catBox, "CasaDeSubastasCategorias", 25, 17, BuildCategoryRow, UpdateCategoryRow)
	catList:SetPoint("TOPLEFT", 4, -4); catList:SetPoint("BOTTOMRIGHT", 0, 4)
	ui.cats = catList

	-- resultados
	local res = CreateFrame("Frame", nil, v)
	res:SetPoint("TOPLEFT", 192, -40); res:SetPoint("BOTTOMRIGHT", 0, 0)
	local results = CreateFrame("Frame", nil, res)
	results:SetAllPoints(res)
	W.Inset(results, 0.75)
	ui.results = results
	local cols = { { text = "Precio", width = 166, key = "precio" }, { text = "Nombre", width = 340, key = "nombre" }, { text = "Disponible", key = "disponible" } }
	local header = W.Header(results, cols, function(key)
		if sortKey == key then sortAsc = not sortAsc else sortKey, sortAsc = key, (key ~= "disponible") end
		ShowGroups(true)
	end)
	header:SetPoint("TOPLEFT", 1, -1); header:SetPoint("TOPRIGHT", -1, -1)
	ui.header = header
	local list = W.List(results, "CasaDeSubastasResultados", 38, 11, BuildResultRow, UpdateResultRow)
	list:SetPoint("TOPLEFT", 2, -27); list:SetPoint("BOTTOMRIGHT", -2, 4)
	ui.list = list
	local empty = results:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	empty:SetPoint("TOP", 0, -70); empty:SetWidth(520)
	empty:SetText(TIP)
	ui.empty = empty

	-- indicador de carga
	local sp = CreateFrame("Frame", nil, results)
	sp:SetWidth(28); sp:SetHeight(28); sp:SetPoint("TOPRIGHT", -30, -30)
	local spt = sp:CreateTexture(nil, "OVERLAY")
	spt:SetTexture(M .. "emblema"); spt:SetAllPoints(sp); spt:SetVertexColor(1, 0.82, 0.3, 0.8)
	local ag = sp:CreateAnimationGroup()
	local rot = ag:CreateAnimation("Rotation")
	rot:SetDegrees(-360); rot:SetDuration(1.4)
	ag:SetLooping("REPEAT")
	sp:SetScript("OnShow", function() ag:Play() end)
	sp:SetScript("OnHide", function() ag:Stop() end)
	sp:Hide()
	ui.spinner = sp

	BuildDetail(res)

	v:SetScript("OnShow", function()
		ui.cats:SetData(CatRows(), true)
		ShowGroups(true)
		if #groups == 0 then ui.empty:SetText(TIP) end
	end)
	v:SetScript("OnHide", function() ui.filterPanel:Hide() end)
end

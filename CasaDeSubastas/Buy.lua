--[[ Casa de Subastas - Buy.lua: pestaña Comprar (categorías, buscador, filtros, resultados, favoritos y detalle) ]]
local _, ns = ...
local A = ns.A
local W, F = A.W, A.F
local M = A.MEDIA
local Q = A.Query

local B = {}
A.Buy = B

local RAREZAS = {
	{ q = 0, t = "Pobre" }, { q = 1, t = "Común" }, { q = 2, t = "Poco común" }, { q = 3, t = "Raro" },
	{ q = 4, t = "Épico" }, { q = 5, t = "Legendario" }, { q = 6, t = "Artefacto" }, { q = 7, t = "Reliquia" },
}

local TIP = "Escribe un nombre o elige una categoría de la izquierda.\n\n|cffc0b090Clic derecho en un objeto lo hace favorito: con la estrella ves todos tus favoritos con su precio.|r"

-- ---------------------------------------------------------------- estado

local cats, expanded, selCat = nil, {}, nil      -- selCat = { clase, subclase }
local groups, byKey = {}, {}
local sortKey, sortAsc = "precio", true
local ui = {}
local detail = {}                                -- piezas de la vista de un objeto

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
	for _, g in ipairs(groups) do
		local previo
		g.mercado, previo = A.PrecioMercado(g.name)
		g.dif = previo and not g.fromDB and g.minUnit and (g.minUnit / g.mercado - 1) * 100 or nil
	end
	table.sort(groups, function(a, b)
		local va, vb
		if k == "nombre" then va, vb = a.name or "", b.name or ""
		elseif k == "disponible" then va, vb = a.avail or 0, b.avail or 0
		elseif k == "nivel" then va, vb = a.level or 0, b.level or 0
		else
			if k == "dif" then va, vb = a.dif, b.dif else va, vb = a.minUnit, b.minUnit end
			if not va and not vb then return (a.name or "") < (b.name or "") end
			if not va then return false end
			if not vb then return true end
		end
		if va == vb then return (a.name or "") < (b.name or "") end
		if asc then return va < vb else return va > vb end
	end)
	ui.tabla:SetSort(sortKey, sortAsc)
end

local function ShowGroups(keepScroll)
	SortGroups()
	ui.list:SetData(groups, keepScroll)
	if #groups == 0 then ui.empty:Show() else ui.empty:Hide() end
	ui.emblema[#groups == 0 and "Show" or "Hide"](ui.emblema)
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
	Q:Start({
		list = list,
		maxPages = maxPages,
		onProgress = function(t) A.SetStatus(t) end,
		onPage = function(entries)
			AddEntries(entries)
			ShowGroups(true)
		end,
		onDone = function(cancelled)
			if cancelled then
				A.SetStatus("Búsqueda cancelada.", { 0.8, 0.8, 0.8 })
				ui.empty:SetText(TIP)
				return
			end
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
		Q:Start({
			list = list, maxPages = 3,
			onProgress = function(t) A.SetStatus(t) end,
			onPage = function(entries) AddEntries(entries); ShowGroups(true) end,
			onDone = function(cancelled)
				if cancelled then return end   -- la lista ya puede ser de otra búsqueda
				A.SetStatus("Favoritos actualizados.", { 0.6, 1, 0.6 })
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
	if detail.group == g then B.PintaEstrella() end
end

-- ---------------------------------------------------------------- detalle de un objeto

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
	local n = (e.bid and e.bid > 0) and e.bid + (e.minInc or 0) or e.minBid
	if e.buyout > 0 and n > e.buyout then n = e.buyout end   -- nunca por encima del precio de compra
	return n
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
		A.pedido = GetTime()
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
	detail.borde:SetVertexColor(r * 0.85, gg * 0.85, b * 0.85, 1)
	B.PintaEstrella()
	local mp = A.PrecioMercado(g.name)
	detail.market:SetText("Mercado: " .. A.Money(mp, true) .. "\nMás barato: " .. A.Money(g.minUnit, true))
	detail.spark:SetValues(A.Historial(g.name, 14))
	ui.filterPanel:Hide()
	ui.results:Hide()
	detail.frame:Show()
	RefreshDetail()
	if g.fromDB or #g.auctions == 0 then B.RefreshItem() end
end

function B.CloseDetail()
	ready = nil
	if not detail.frame:IsShown() then return end
	detail.frame:Hide()
	ui.results:Show()
	ShowGroups(true)   -- lo comprado o actualizado en el detalle cambia el precio y la cantidad de la lista
end

-- Vuelve a buscar solo este objeto
function B.RefreshItem()
	local g = detail.group
	if not g or not A.abierta then return end
	g.auctions, g.avail, g.minUnit, g.fromDB = {}, 0, nil, nil
	detail.list.selected = nil
	RefreshDetail()
	Q:Start({
		list = { { name = g.name, exacto = true } }, maxPages = 20, duenos = true,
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
			if detail.group == g then RefreshDetail() end
		end,
		onDone = function(cancelled)
			if cancelled or detail.group ~= g then return end
			A.SetStatus(#g.auctions .. " subastas de " .. g.name, { 0.6, 1, 0.6 })
			detail.market:SetText("Mercado: " .. A.Money(A.PrecioMercado(g.name), true) .. "\nMás barato: " .. A.Money(g.minUnit, true))
			RefreshDetail()
		end,
	})
end

-- ---------------------------------------------------------------- construcción

local function BuildFilterPanel(v, anchor)
	local p = CreateFrame("Frame", "CasaDeSubastasFiltro", v)
	p:SetFrameStrata("DIALOG")
	p:SetWidth(236)
	p:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4)
	p:EnableMouse(true)
	p:Hide()
	W.Ventanita(p)

	local X, y = 24, -24
	local function label(t)
		local fs = W.Text(p, "GameFontNormal")
		fs:SetPoint("TOPLEFT", X, y); fs:SetText(t)
		y = y - 20
	end
	label("Nivel necesario")
	local f = A.db.filtro
	local minE = W.Edit(p, 62, 26, true); minE:SetPoint("TOPLEFT", X, y); minE:SetMaxLetters(2)
	local dash = W.Text(p, "GameFontHighlight"); dash:SetPoint("LEFT", minE, "RIGHT", 8, 0); dash:SetText("a")
	local maxE = W.Edit(p, 62, 26, true); maxE:SetPoint("LEFT", dash, "RIGHT", 8, 0); maxE:SetMaxLetters(2)
	minE:SetScript("OnTextChanged", function(self) f.minNivel = tonumber(self:GetText()); B.UpdateReset() end)
	maxE:SetScript("OnTextChanged", function(self) f.maxNivel = tonumber(self:GetText()); B.UpdateReset() end)
	minE:SetScript("OnEnterPressed", DoSearch); maxE:SetScript("OnEnterPressed", DoSearch)
	minE:SetScript("OnTabPressed", function() maxE:SetFocus() end); maxE:SetScript("OnTabPressed", function() minE:SetFocus() end)
	y = y - 36

	local checks, qChecks = {}, {}
	local function check(key, text)
		local c = W.Check(p, "CasaDeSubastasFiltro_" .. key, text, function(self) f[key] = self:GetChecked() and true or false; B.UpdateReset() end)
		c:SetPoint("TOPLEFT", X, y)
		checks[key] = c
		y = y - 23
	end
	check("usables", "Solo lo que puedo usar")
	check("soloCompra", "Solo con precio de compra")
	y = y - 8
	label("Calidad")
	for i, q in ipairs(RAREZAS) do
		local c = W.Check(p, "CasaDeSubastasFiltro_Q" .. i, q.t, function(self) f.calidades[i] = self:GetChecked() and true or false; B.UpdateReset() end)
		c:SetPoint("TOPLEFT", X + ((i - 1) % 2) * 96, y)
		c.label:SetTextColor(A.QualityColor(q.q))
		c:SetHitRectInsets(0, -70, 0, 0)
		qChecks[i] = c
		if i % 2 == 0 then y = y - 23 end
	end
	y = y - 10
	local limpiar = W.Button(p, "Quitar filtros", 188, 24, "oscuro")
	limpiar:SetPoint("TOPLEFT", X, y); limpiar:SetScript("OnClick", B.QuitarFiltros)
	y = y - 30
	local scan = W.Button(p, "Escaneo completo", 188, 24, "rojo")
	scan:SetPoint("TOPLEFT", X, y)
	scan:SetScript("OnClick", function() p:Hide(); A.EscaneoCompleto() end)
	A.Ayuda(scan, "Escaneo completo", "Lee toda la casa de subastas y guarda los precios (el rápido, una vez cada 15 minutos; si no, por páginas). Así los favoritos, la venta y los consejos de precio usan datos al día.")
	p:SetHeight(-y + 48)

	p:SetScript("OnShow", function()
		minE:SetText(f.minNivel and tostring(f.minNivel) or "")
		maxE:SetText(f.maxNivel and tostring(f.maxNivel) or "")
		checks.usables:SetChecked(f.usables)
		checks.soloCompra:SetChecked(f.soloCompra)
		for i, c in ipairs(qChecks) do c:SetChecked(f.calidades[i]) end
	end)
	return p
end

function B.QuitarFiltros()
	local f = A.db.filtro
	f.minNivel, f.maxNivel, f.usables, f.soloCompra = nil, nil, false, false
	for i = 1, #RAREZAS do f.calidades[i] = true end
	if ui.filterPanel:IsShown() then ui.filterPanel:Hide(); ui.filterPanel:Show() end
	B.UpdateReset()
end

function B.UpdateReset()
	if not ui.reset then return end
	if FiltroActivo() then ui.reset:Show() else ui.reset:Hide() end
	ui.filt:SetElegido(FiltroActivo())
end

local function BuildCategoryRow(r)
	r.zebra:Hide()
	r.cat = r:CreateTexture(nil, "BACKGROUND")
	F.Put(r.cat, "cat"); r.cat:SetPoint("TOPLEFT", 0, 1); r.cat:SetPoint("BOTTOMRIGHT", 0, -1)
	r.text = W.Text(r, "GameFontNormal")
	r.text:SetHeight(14)
	r.signo = r:CreateTexture(nil, "ARTWORK")
	r.signo:SetWidth(18); r.signo:SetHeight(18)
	r.signo:SetPoint("RIGHT", -8, 0)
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
		-- (2.0) al quitar la categoría y sin nada escrito no se pide la casa entera
		if selCat or ui.search:GetText() ~= "" then DoSearch() end
	end)
end

local function UpdateCategoryRow(r, d)
	local sel = IsSelectedCat(d)
	r.text:SetText(d.name)
	r.text:ClearAllPoints(); r.text:SetPoint("LEFT", d.nivel == 0 and 14 or 28, 0); r.text:SetPoint("RIGHT", -28, 0)
	if d.nivel == 0 then
		r.text:SetFontObject(GameFontNormal)
		r.cat:Show()
		if d.tieneSubs then F.Put(r.signo, expanded[d.clase] and "menos" or "mas"); r.signo:Show() else r.signo:Hide() end
	else
		r.text:SetFontObject(GameFontHighlightSmall)
		r.cat:Hide(); r.signo:Hide()
	end
	if sel then ui.cats.selected = d end
	if sel then r.text:SetTextColor(1, 1, 1) elseif d.nivel == 0 then r.text:SetTextColor(1, 0.82, 0) else r.text:SetTextColor(0.85, 0.8, 0.72) end
end

local function BuildResultRow(r)
	r:SetScript("OnClick", function(self, button)
		local g = self.data
		if not g then return end
		if button == "RightButton" then ToggleFavorite(g); return end
		if IsModifiedClick("CHATLINK") and g.link then ChatEdit_InsertLink(g.link); return end
		if IsModifiedClick("DRESSUP") and g.link then DressUpItemLink(g.link); return end
		PlaySound("igMainMenuOptionCheckBoxOn")
		B.OpenDetail(g)
	end)
end

local function UpdateResultRow(r, g)
	local n = #g.auctions
	W.Objeto(r, g.tex, g.name, g.quality, g.fromDB and "precio guardado" or (n .. (n == 1 and " subasta" or " subastas")))
	r.c[1]:SetText(g.minUnit and A.Money(g.minUnit, true) or "|cffa0a0a0Solo puja|r")
	r.c[3]:SetText(g.level and g.level > 0 and g.level or "|cff806a50—|r")
	r.c[4]:SetText(A.Dif(g.dif))
	r.c[5]:SetText(g.fromDB and "|cff806a50—|r" or (g.avail or 0))
	if A.db.favoritos[g.key] then r.star:Show() else r.star:Hide() end
end

--- «−12 %» en verde (más barato que el mercado), «+30 %» en rojo.
function A.Dif(d)
	if not d then return "|cff806a50—|r" end
	local p = math.floor(d + 0.5)
	if p <= -5 then return "|cff40ff40" .. p .. " %|r" elseif p >= 5 then return "|cffff7050+" .. (p > 999 and ">999" or p) .. " %|r" end
	return "|cffc0c0c0normal|r"
end

function B.PintaEstrella()
	local g = detail.group
	detail.fav.icon:SetTexture(M .. (g and A.db.favoritos[g.key] and "estrella_on" or "estrella"))
end

local function BuildDetail(parent)
	local d = CreateFrame("Frame", nil, parent)
	d:SetAllPoints(parent)
	d:Hide()
	detail.frame = d

	-- tarjeta del objeto
	local card = CreateFrame("Frame", nil, d)
	card:SetPoint("TOPLEFT"); card:SetPoint("TOPRIGHT"); card:SetHeight(72)
	W.Inset(card, 0.92)
	local back = W.Button(card, "Volver", 84, 26, "oscuro")
	back:SetPoint("LEFT", 14, 0)
	back:SetScript("OnClick", function() B.CloseDetail() end)

	local ib = CreateFrame("Button", nil, card)
	ib:SetWidth(46); ib:SetHeight(46)
	ib:SetPoint("LEFT", back, "RIGHT", 16, 0)
	detail.borde = ib:CreateTexture(nil, "BACKGROUND")
	detail.borde:SetTexture(A.WHITE); detail.borde:SetPoint("TOPLEFT", -1, 1); detail.borde:SetPoint("BOTTOMRIGHT", 1, -1)
	detail.icon = ib:CreateTexture(nil, "ARTWORK")
	detail.icon:SetAllPoints(ib); detail.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	ib:SetScript("OnEnter", function(self)
		if detail.group and detail.group.link then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(detail.group.link); GameTooltip:Show() end
	end)
	ib:SetScript("OnLeave", GameTooltip_Hide)
	ib:SetScript("OnClick", function()
		local l = detail.group and detail.group.link
		if l and IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(l) elseif l and IsModifiedClick("DRESSUP") then DressUpItemLink(l) end
	end)

	local refresh = W.Button(card, "Actualizar", 104, 26, "oscuro")
	refresh:SetPoint("RIGHT", -14, 0)
	refresh:SetScript("OnClick", function() B.RefreshItem() end)
	detail.fav = W.IconButton(card, 26, M .. "estrella", 18)
	detail.fav:SetPoint("RIGHT", refresh, "LEFT", -10, 0)
	detail.fav:SetScript("OnClick", function() ToggleFavorite(detail.group) end)
	A.Ayuda(detail.fav, "Favorito", "Añade o quita este objeto de tus favoritos.")
	detail.spark = W.Spark(card, 96, 34, 14)
	detail.spark:SetPoint("RIGHT", detail.fav, "LEFT", -16, 0)
	detail.market = W.Text(card, "GameFontHighlightSmall")
	detail.market:SetPoint("RIGHT", detail.spark, "LEFT", -16, 0)
	detail.market:SetJustifyH("RIGHT")

	detail.name = W.Text(card, "GameFontNormalLarge")
	detail.name:SetPoint("TOPLEFT", ib, "TOPRIGHT", 12, -5); detail.name:SetPoint("RIGHT", detail.market, "LEFT", -10, 0)
	detail.name:SetHeight(18)
	detail.sub = W.Text(card, "GameFontDisableSmall")
	detail.sub:SetPoint("TOPLEFT", detail.name, "BOTTOMLEFT", 0, -4)

	local box = CreateFrame("Frame", nil, d)
	box:SetPoint("TOPLEFT", 0, -78); box:SetPoint("BOTTOMRIGHT", 0, 40)
	W.Inset(box)
	local T = W.Table(box, "CasaDeSubastasDetalle", {
		{ text = "Precio por unidad", width = 150 }, { text = "Cantidad", width = 80, just = "CENTER" }, { text = "Precio total", width = 150 },
		{ text = "Puja mínima", width = 150 }, { text = "Vendedor", flex = true }, { text = "Tiempo", width = 90 },
	}, {
		rowH = 25,
		build = function(r)
			r:SetScript("OnClick", function(self)
				if self.data then detail.list:Select(self.data); ready = nil; UpdateDetailButtons() end
			end)
			r:SetScript("OnDoubleClick", function(self) if self.data then detail.list:Select(self.data); Act("buy") end end)
		end,
		update = function(r, e)
			local u = Unit(e)
			r.c[1]:SetText(u and A.Money(u, true) or "|cffa0a0a0Solo puja|r")
			r.c[2]:SetText(e.count)
			r.c[3]:SetText(e.buyout > 0 and A.Money(e.buyout, true) or "|cff806a50—|r")
			r.c[4]:SetText(e.highBidder and "|cff40ff40vas ganando|r" or A.Money(NextBid(e), true))
			local mine = e.owner and e.owner == UnitName("player")
			r.c[5]:SetText(mine and "|cff40c0ffTú|r" or (e.owner or "|cff808080?|r"))
			r.c[6]:SetText(A.TIEMPO[e.timeLeft or 0] or "")
		end,
	})
	detail.list = T.list

	detail.buy = W.Button(d, "Comprar", 170, 28, "rojo")
	detail.buy:SetPoint("BOTTOMRIGHT", 0, 4)
	detail.buy:SetScript("OnClick", function() Act("buy") end)
	detail.bidBtn = W.Button(d, "Pujar", 150, 28, "oscuro")
	detail.bidBtn:SetPoint("RIGHT", detail.buy, "LEFT", -10, 0)
	detail.bidBtn:SetScript("OnClick", function() Act("bid") end)
	detail.info = W.Text(d, "GameFontHighlightSmall")
	detail.info:SetPoint("BOTTOMLEFT", 6, 12); detail.info:SetPoint("RIGHT", detail.bidBtn, "LEFT", -10, 0); detail.info:SetHeight(14)
	UpdateDetailButtons()
end

function A.Build_comprar(v)
	local IZQ = 212   -- ancho de las categorías

	-- barra superior
	local fav = W.IconButton(v, 28, M .. "estrella", 20)
	fav:SetPoint("TOPLEFT", IZQ + 10, -3)
	fav:SetScript("OnClick", ShowFavorites)
	A.Ayuda(fav, "Favoritos", "Muestra tus favoritos con su precio guardado y busca los actuales.")

	local go = W.Button(v, "Buscar", 150, 28, "rojo")
	go:SetPoint("TOPRIGHT", 0, -3)
	go:SetScript("OnClick", function() if Q:Busy() then Q:Cancel() else DoSearch() end end)

	local filt = W.Button(v, "Filtro", 120, 28, "oscuro")
	filt:SetPoint("RIGHT", go, "LEFT", -12, 0)
	local arrow = filt:CreateTexture(nil, "OVERLAY")
	F.Put(arrow, "baja", true); arrow:SetPoint("RIGHT", -10, 0)
	ui.filt = filt
	local reset = F.Cerrar(filt, 20)
	reset:SetPoint("CENTER", filt, "TOPRIGHT", -2, -2)
	reset:SetFrameLevel(filt:GetFrameLevel() + 3)
	reset:SetScript("OnClick", B.QuitarFiltros)
	A.Ayuda(reset, "Quitar filtros")
	ui.reset = reset
	ui.filterPanel = BuildFilterPanel(v, filt)
	filt:SetScript("OnClick", function() if ui.filterPanel:IsShown() then ui.filterPanel:Hide() else ui.filterPanel:Show() end end)
	B.UpdateReset()

	local search = W.Search(v, 300, 28, "Nombre del objeto")
	search:SetPoint("LEFT", fav, "RIGHT", 10, 0); search:SetPoint("RIGHT", filt, "LEFT", -12, 0)
	search:SetScript("OnEnterPressed", DoSearch)
	ui.search = search

	-- categorías
	local catBox = CreateFrame("Frame", nil, v)
	catBox:SetPoint("TOPLEFT", 0, -38); catBox:SetPoint("BOTTOMLEFT", 0, 0); catBox:SetWidth(IZQ)
	W.Inset(catBox, 0.92)
	local catList = W.List(catBox, "CasaDeSubastasCategorias", 28, BuildCategoryRow, UpdateCategoryRow)
	catList:SetPoint("TOPLEFT", 5, -6); catList:SetPoint("BOTTOMRIGHT", -2, 5)
	ui.cats = catList

	-- resultados
	local res = CreateFrame("Frame", nil, v)
	res:SetPoint("TOPLEFT", IZQ + 8, -38); res:SetPoint("BOTTOMRIGHT", 0, 0)
	local results = CreateFrame("Frame", nil, res)
	results:SetAllPoints(res)
	W.Inset(results)
	ui.results = results
	local emb = results:CreateTexture(nil, "BORDER")
	emb:SetTexture(M .. "emblema"); emb:SetWidth(220); emb:SetHeight(220)
	emb:SetPoint("CENTER", 0, -50); emb:SetVertexColor(0.75, 0.55, 0.35, 0.16)
	ui.emblema = emb
	local T = W.Table(results, "CasaDeSubastasResultados", {
		{ text = "Precio por unidad", width = 152, key = "precio" }, { text = "Objeto", flex = true, objeto = true, key = "nombre" },
		{ text = "Nivel", width = 74, key = "nivel", just = "CENTER" }, { text = "Frente al mercado", width = 130, key = "dif", just = "CENTER" },
		{ text = "Disponible", width = 104, key = "disponible", just = "RIGHT" },
	}, {
		rowH = 40, build = BuildResultRow, update = UpdateResultRow,
		onSort = function(key)
			if sortKey == key then sortAsc = not sortAsc else sortKey, sortAsc = key, (key ~= "disponible" and key ~= "nivel") end
			ShowGroups(true)
		end,
	})
	ui.tabla, ui.list, ui.empty = T, T.list, T.empty
	ui.empty:SetText(TIP)

	-- rueda de «buscando»: junto al buscador, se ve también en el detalle
	local sp = CreateFrame("Frame", nil, v)
	sp:SetFrameLevel(search:GetFrameLevel() + 3)
	sp:SetWidth(20); sp:SetHeight(20); sp:SetPoint("RIGHT", search, "RIGHT", -24, 0)
	local spt = sp:CreateTexture(nil, "OVERLAY")
	spt:SetTexture(M .. "emblema"); spt:SetAllPoints(sp); spt:SetVertexColor(1, 0.82, 0.3, 0.9)
	local ag = sp:CreateAnimationGroup()
	local rot = ag:CreateAnimation("Rotation")
	rot:SetDegrees(-360); rot:SetDuration(1.4)
	ag:SetLooping("REPEAT")
	sp:SetScript("OnShow", function() ag:Play() end)
	sp:SetScript("OnHide", function() ag:Stop() end)
	sp:Hide()
	Q.onBusy = function(si)
		if si then sp:Show() else sp:Hide() end
		go:SetText(si and "Detener" or "Buscar")
		if not si then A.UpdateDBText() end   -- cada búsqueda apunta precios
	end

	BuildDetail(res)

	v:SetScript("OnShow", function()
		ui.cats:SetData(CatRows(), true)
		if not detail.frame:IsShown() then ShowGroups(true) end
	end)
	v:SetScript("OnHide", function() ui.filterPanel:Hide() end)
end

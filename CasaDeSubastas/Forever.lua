--[[ Casa de Subastas - Forever.lua (WoW 3.3.5a)
     Arte y piezas del diseño Forever: marco de bronce, rombos en las ventanitas, botones rojos y oscuros, casillas y
     barra de desplazamiento. (2.0) El arte va dentro del addon (Media\Forever): no hace falta ningún otro addon.
     Procedencia y licencia de esas láminas: Media\Forever\AVISO.txt.
     Creado por Don Arequipa - Líder de la Comunidad Wargames. ]]
local _, ns = ...
local A = ns.A
local F = {}
A.F = F
local DIR = A.MEDIA .. "Forever\\"
F.DIR = DIR

-- nombre = { lámina, ancho, alto, izquierda, derecha, arriba, abajo } (en píxeles de la lámina)
local HOJAS = { m = { "chrome-frame", 1024, 512 }, d = { "chrome-dialog", 512, 512 }, o = { "chrome-options", 1024, 256 },
	b = { "chrome-buttons", 512, 512 }, c = { "controls-basic", 128, 256 }, k = { "controls-dropdown", 512, 512 }, p = { "pestanas", 64, 256 } }
local AT = {
	-- marco de la ventana
	mL = { "m", 95, 128, 4, 194, 4, 260 }, mR = { "m", 95, 128, 202, 392, 4, 260 }, mB = { "m", 128, 100, 400, 656, 4, 204 }, mT = { "m", 128, 95, 202, 458, 268, 458 },
	mBL = { "m", 95, 100, 664, 854, 4, 204 }, mBR = { "m", 95, 100, 4, 194, 268, 468 }, mTL = { "m", 95, 95, 466, 656, 268, 458 }, mTR = { "m", 95, 95, 664, 854, 268, 458 },
	-- marco con rombos
	dL = { "d", 64, 64, 4, 132, 4, 132 }, dR = { "d", 64, 64, 140, 268, 4, 132 }, dB = { "d", 64, 64, 276, 404, 4, 132 }, dT = { "d", 64, 64, 4, 132, 140, 268 },
	dBL = { "d", 64, 64, 140, 268, 140, 268 }, dBR = { "d", 64, 64, 276, 404, 140, 268 }, dTL = { "d", 64, 64, 4, 132, 276, 404 }, dTR = { "d", 64, 64, 140, 268, 276, 404 },
	-- listas de categorías
	cat = { "o", 195, 25, 574, 769, 8, 33 }, activa = { "o", 187, 21, 398, 585, 180, 201 }, encima = { "o", 187, 21, 594, 781, 180, 201 },
	mas = { "o", 22, 22, 790, 812, 180, 202 }, mas2 = { "o", 22, 22, 820, 842, 180, 202 }, menos = { "o", 22, 22, 850, 872, 180, 202 }, menos2 = { "o", 22, 22, 880, 902, 180, 202 },
	-- botones rojos: izquierda, centro y derecha
	rL = { "b", 114, 128, 76, 133, 220, 284 }, rR = { "b", 292, 128, 232, 378, 4, 68 }, rC = { "b", 64, 128, 274, 306, 220, 284 },
	rLp = { "b", 114, 128, 208, 265, 220, 284 }, rRp = { "b", 292, 128, 158, 304, 76, 140 }, rCp = { "b", 64, 128, 354, 386, 220, 284 },
	rLd = { "b", 114, 128, 142, 199, 220, 284 }, rRd = { "b", 292, 128, 4, 150, 76, 140 }, rCd = { "b", 64, 128, 314, 346, 220, 284 },
	rH = { "b", 441, 128, 4, 224, 4, 68 },
	cerrar = { "b", 32, 32, 312, 376, 76, 140 }, cerrar2 = { "b", 32, 32, 4, 68, 148, 212 },
	-- botones oscuros
	oL = { "k", 12, 39, 410, 434, 94, 172 }, oC = { "k", 2, 39, 28, 32, 180, 258 }, oR = { "k", 12, 39, 442, 466, 94, 172 },
	oLh = { "k", 12, 39, 154, 178, 94, 172 }, oCh = { "k", 2, 39, 486, 490, 94, 172 }, oRh = { "k", 12, 39, 186, 210, 94, 172 },
	oLp = { "k", 12, 39, 282, 306, 94, 172 }, oCp = { "k", 2, 39, 4, 8, 180, 258 }, oRp = { "k", 12, 39, 314, 338, 94, 172 },
	oLd = { "k", 12, 39, 90, 114, 94, 172 }, oCd = { "k", 2, 39, 474, 478, 94, 172 }, oRd = { "k", 12, 39, 122, 146, 94, 172 },
	flecha = { "k", 12, 5, 168, 192, 326, 336 },
	-- cajas de texto, casillas y barra de desplazamiento
	eL = { "c", 8, 20, 4, 20, 4, 44 }, eC = { "c", 2, 20, 52, 56, 4, 44 }, eR = { "c", 8, 20, 28, 44, 4, 44 },
	lupa = { "c", 12, 12, 80, 104, 52, 76 }, borrar = { "c", 10, 10, 4, 24, 90, 110 },
	casilla = { "c", 30, 29, 64, 94, 4, 33 }, marca = { "c", 30, 29, 4, 34, 52, 81 },
	sT = { "c", 8, 8, 68, 76, 164, 172 }, sC = { "c", 8, 2, 84, 92, 164, 166 }, sB = { "c", 8, 8, 52, 60, 164, 172 },
	tT = { "c", 8, 8, 4, 12, 164, 172 }, tC = { "c", 8, 2, 100, 108, 164, 166 }, tB = { "c", 8, 8, 82, 90, 144, 152 },
	sube = { "c", 17, 11, 4, 21, 144, 155 }, sube2 = { "c", 17, 11, 56, 73, 144, 155 }, baja = { "c", 17, 11, 32, 49, 118, 129 }, baja2 = { "c", 17, 11, 84, 101, 118, 129 },
	-- pestañas
	pL = { "p", 35, 36, 1, 36, 209, 245 }, pR = { "p", 37, 36, 1, 38, 171, 207 }, pC = { "p", 1, 36, 0, 1, 45, 81 },
	pLs = { "p", 35, 42, 1, 36, 127, 169 }, pRs = { "p", 37, 42, 1, 38, 83, 125 }, pCs = { "p", 1, 42, 0, 1, 1, 43 },
}

--- Pone una pieza del atlas en una textura (tam: también su tamaño natural). Devuelve su ancho y alto.
function F.Put(t, n, tam)
	local e = AT[n]
	local h = HOJAS[e[1]]
	t:SetTexture(DIR .. h[1])
	t:SetTexCoord(e[4] / h[2], e[5] / h[2], e[6] / h[3], e[7] / h[3])
	if tam then t:SetWidth(e[2] * (tam == true and 1 or tam)); t:SetHeight(e[3] * (tam == true and 1 or tam)) end
	return e[2], e[3]
end
local Put = F.Put

--- Marco de nueve piezas: esquinas fijas y lados estirados. dx1, dy1, dx2, dy2 = cuánto sobresale.
function F.Marco(f, pre, esc, dx1, dy1, dx2, dy2, capa)
	local function esquina(n, p, x, y) local t = f:CreateTexture(nil, capa or "BORDER"); Put(t, pre .. n, esc); t:SetPoint(p, f, p, x, y); return t end
	local tl, tr = esquina("TL", "TOPLEFT", -dx1, dy1), esquina("TR", "TOPRIGHT", dx2, dy1)
	local bl, br = esquina("BL", "BOTTOMLEFT", -dx1, -dy2), esquina("BR", "BOTTOMRIGHT", dx2, -dy2)
	local function lado(n, a, pa, b, pb, alto)
		local t = f:CreateTexture(nil, capa or "BORDER")
		local w, h = Put(t, pre .. n)
		if alto then t:SetHeight(h * esc) else t:SetWidth(w * esc) end
		t:SetPoint(pa[1], a, pa[2]); t:SetPoint(pb[1], b, pb[2])
	end
	lado("T", tl, { "TOPLEFT", "TOPRIGHT" }, tr, { "TOPRIGHT", "TOPLEFT" }, true)
	lado("B", bl, { "BOTTOMLEFT", "BOTTOMRIGHT" }, br, { "BOTTOMRIGHT", "BOTTOMLEFT" }, true)
	lado("L", tl, { "TOPLEFT", "BOTTOMLEFT" }, bl, { "BOTTOMLEFT", "TOPLEFT" })
	lado("R", tr, { "TOPRIGHT", "BOTTOMRIGHT" }, br, { "BOTTOMRIGHT", "TOPRIGHT" })
end

--- Fondo de una lámina sin deformarla: se recorta según la forma del marco y se rehace al cambiar de tamaño.
function F.Fondo(f, file, capa, r, g, b, a, margen)
	local t = f:CreateTexture(nil, capa or "BACKGROUND")
	t:SetTexture(DIR .. file); t:SetVertexColor(r, g, b, a or 1)
	margen = margen or 0
	t:SetPoint("TOPLEFT", margen, -margen); t:SetPoint("BOTTOMRIGHT", -margen, margen)
	local function forma()
		local w, h = f:GetWidth(), f:GetHeight()
		if w < 1 or h < 1 then return end
		if w >= h then t:SetTexCoord(0, 1, 0, h / w) else t:SetTexCoord(0, w / h, 0, 1) end
	end
	f:HookScript("OnSizeChanged", forma); forma()
	return t
end

-- ---------------------------------------------------------------- botones

local function Pinta(b)
	local v = b.fv
	local on = b:IsEnabled() == 1 or b:IsEnabled() == true
	local est = not on and "d" or v.abajo and "p" or ""
	local h = b:GetHeight()
	if h < 1 then return end
	local w, k, fuera = b:GetWidth()
	if v.estilo == "rojo" then
		k = h * 1.12 / 128; fuera = h * 0.06
		local lw = Put(v.l, "rL" .. est); local rw = Put(v.r, "rR" .. est); Put(v.c, "rC" .. est)
		lw, rw = lw * k, rw * k
		local lim = w * 0.5
		-- la pieza derecha es larga: si no cabe se enseña solo su extremo, sin aplastarla
		if rw > lim then
			local e = AT["rR" .. est]; local px = (e[5] - e[4]) * lim / rw
			v.r:SetTexCoord((e[5] - px) / 512, e[5] / 512, e[6] / 512, e[7] / 512); rw = lim
		end
		if lw > lim then lw = lim end
		v.l:SetWidth(lw); v.r:SetWidth(rw)
	else
		if on and est == "" and v.encima then est = "h" end
		k = h / 25; fuera = 7 * k
		Put(v.l, "oL" .. est); Put(v.r, "oR" .. est); Put(v.c, "oC" .. est)
		v.l:SetWidth(12 * k); v.r:SetWidth(12 * k)
	end
	v.l:ClearAllPoints(); v.l:SetPoint("TOPLEFT", -fuera, fuera); v.l:SetPoint("BOTTOMLEFT", -fuera, -fuera)
	v.r:ClearAllPoints(); v.r:SetPoint("TOPRIGHT", fuera, fuera); v.r:SetPoint("BOTTOMRIGHT", fuera, -fuera)
	if v.estilo == "rojo" and on and v.encima then v.h:Show() else v.h:Hide() end
	local fs = b:GetFontString()
	if fs then
		if not on then fs:SetTextColor(0.5, 0.5, 0.5) elseif v.encima or v.elegido then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(1, 0.82, 0) end
	end
	if b.icon then b.icon:SetDesaturated(not on) end
end

--- Viste un botón. estilo: "rojo" u "oscuro". b:SetEstilo(estilo) lo cambia; b:SetElegido(v) lo marca (rojo).
function F.Boton(b, estilo)
	local v = { estilo = estilo or "oscuro", base = estilo or "oscuro" }
	b.fv = v
	v.l, v.r, v.c, v.h = b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "BACKGROUND"), b:CreateTexture(nil, "BORDER")
	v.c:SetPoint("TOPLEFT", v.l, "TOPRIGHT"); v.c:SetPoint("BOTTOMRIGHT", v.r, "BOTTOMLEFT")
	Put(v.h, "rH"); v.h:SetAllPoints(b); v.h:SetBlendMode("ADD"); v.h:Hide()
	local en, dis = b.Enable, b.Disable
	function b:Enable() en(self); Pinta(self) end
	function b:Disable() dis(self); v.abajo = nil; Pinta(self) end
	function b:SetEstilo(e) v.estilo = e; Pinta(self) end
	function b:SetElegido(on) v.elegido = on; v.estilo = on and "rojo" or v.base; Pinta(self) end
	b:HookScript("OnEnter", function(self) v.encima = true; Pinta(self) end)
	b:HookScript("OnLeave", function(self) v.encima = nil; v.abajo = nil; Pinta(self) end)
	b:HookScript("OnMouseDown", function(self) if self:IsEnabled() == 1 then v.abajo = true; Pinta(self) end end)
	b:HookScript("OnMouseUp", function(self) v.abajo = nil; Pinta(self) end)
	b:HookScript("OnHide", function() v.encima, v.abajo = nil, nil end)
	b:HookScript("OnShow", Pinta)
	b:HookScript("OnSizeChanged", Pinta)
	Pinta(b)
	return b
end

function F.Cerrar(parent, tam)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(tam); b:SetHeight(tam)
	local function pieza(poner, leer, n) b[poner](b, DIR .. "chrome-buttons"); Put(b[leer](b), n) end
	pieza("SetNormalTexture", "GetNormalTexture", "cerrar"); pieza("SetPushedTexture", "GetPushedTexture", "cerrar2")
	pieza("SetHighlightTexture", "GetHighlightTexture", "cerrar"); b:GetHighlightTexture():SetBlendMode("ADD"); b:GetHighlightTexture():SetAlpha(0.35)
	return b
end

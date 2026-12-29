--!strict
-- Monta o Kiro com as peças do kit e o faz nadar por um caminho.
local Config = require(script.Parent.Config)
local Kit = require(script.Parent.Kit)
local Criatura = {}
Criatura.__index = Criatura

local PASSO = 4.9 -- studs entre segmentos na escala 1
local NUCA = Vector3.new(0, 0, 10) -- ponto da cabeça que segue o caminho
local QUEIXO = Vector3.new(0, -2.4, 3.5) -- dobradiça da mandíbula
local C = Config.Cores
local VISUAL: { [string]: any } = { -- { cor, neon? }
	Cabeca_Pele = { C.Pele }, Cabeca_Veias = { C.Claro, true }, Cabeca_Crina = { C.Crina, true }, Cabeca_Crina2 = { C.Pele2 },
	Cabeca_Mechas = { C.Clara }, Olhos = { C.Olhos, true }, Olhos_Miolo = { Color3.fromRGB(255, 190, 180), true }, Olhos_Sulco = { C.Escuro },
	Nucleo = { Color3.fromRGB(225, 245, 255), true }, Dentes = { C.Marfim }, Boca = { C.Escuro }, Bigodes = { C.Crina, true },
	Chifres = { C.Clara }, Chifres_Veias = { C.Claro, true },
	Mandibula_Pele = { C.Pele }, Mandibula_Dentes = { C.Marfim }, Mandibula_Barba = { C.Crina, true }, Mandibula_Lingua = { C.Lingua },
	Segmento_Pele = { C.Pele }, Segmento_Escamas = { C.Pele2 }, Segmento_Ventre = { C.Clara }, Segmento_Crina = { C.Crina, true }, Segmento_Veias = { C.Claro, true },
	Cauda_Pele = { C.Pele }, Cauda_Crina = { C.Crina, true }, Cauda_Mechas = { C.Clara },
}

-- ---------- caminho (Catmull-Rom com tabela de comprimento) ----------
local Caminho = {}
Caminho.__index = Caminho
function Criatura.caminho(p: { Vector3 })
	local am: { Vector3 }, ac: { number }, marcos: { number } = {}, {}, {}
	local total = 0
	for i = 1, #p - 1 do
		local a, b, c, d = p[math.max(i - 1, 1)], p[i], p[i + 1], p[math.min(i + 2, #p)]
		marcos[i] = total
		for k = 0, 11 do
			local t = k / 12
			local q = ((b * 2) + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t ^ 2 + (b * 3 - a - c * 3 + d) * t ^ 3) * 0.5
			if #am > 0 then
				total += (q - am[#am]).Magnitude
			end
			if k == 0 then
				marcos[i] = total
			end
			table.insert(am, q)
			table.insert(ac, total)
		end
	end
	total += (p[#p] - am[#am]).Magnitude
	table.insert(am, p[#p])
	table.insert(ac, total)
	marcos[#p] = total
	return setmetatable({ am = am, ac = ac, total = total, marcos = marcos }, Caminho)
end
function Caminho.em(self: any, s: number): Vector3
	local am, ac = self.am, self.ac
	if s <= 0 then
		return am[1] + (am[2] - am[1]).Unit * s
	elseif s >= self.total then
		return am[#am] + (am[#am] - am[#am - 1]).Unit * (s - self.total)
	end
	local lo, hi = 1, #ac
	while hi - lo > 1 do
		local m = (lo + hi) // 2
		if ac[m] <= s then lo = m else hi = m end
	end
	return am[lo]:Lerp(am[hi], (s - ac[lo]) / math.max(ac[hi] - ac[lo], 1e-4))
end

-- ---------- montagem ----------
function Criatura.nova(pasta: Instance, moldes: any)
	local E = Config.EscalaCriatura
	-- Model próprio: o Highlight só funciona em Model/peça e assim não contorna os raios
	local corpo = Instance.new("Model")
	corpo.Name = "Dragao"
	corpo.Parent = pasta
	local self = setmetatable({
		pasta = pasta, itens = {} :: { any }, pecas = {} :: { BasePart }, cfs = {} :: { CFrame }, E = E,
		boca = 0, posSeg = {} :: { Vector3 }, cabeca = CFrame.identity, visivel = {} :: { [any]: boolean },
	}, Criatura)
	local function por(nome: string, grupo: string, pivo: Vector3, k: number, indice: number?)
		local m = moldes[nome]
		local v = VISUAL[nome]
		local p = m.peca:Clone()
		p.Color = v[1]
		p.Material = if v[2] then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Reflectance = if v[2] then 0 else 0.06
		p.Size = Kit.tamanho(m, E * k)
		p.Transparency = 1
		p.Parent = corpo
		table.insert(self.itens, { p = p, grupo = grupo, i = indice, rel = CFrame.new((m.pos - pivo) * E * k) * m.rot })
		table.insert(self.pecas, p)
		return p
	end
	for _, n in { "Cabeca_Pele", "Cabeca_Veias", "Cabeca_Crina", "Cabeca_Crina2", "Cabeca_Mechas", "Olhos", "Olhos_Miolo", "Olhos_Sulco", "Nucleo", "Dentes", "Boca", "Bigodes", "Chifres", "Chifres_Veias" } do
		local p = por(n, "cabeca", NUCA, 1)
		if n == "Olhos" then self.olhos = p elseif n == "Cabeca_Pele" then self.nucleo = p end
	end
	for _, n in { "Mandibula_Pele", "Mandibula_Dentes", "Mandibula_Barba", "Mandibula_Lingua" } do
		por(n, "mandibula", QUEIXO, 1)
	end
	-- pescoço fino, meio grosso, cauda fina
	self.dist = {}
	local d, N = 1.5 * E, Config.Segmentos
	for i = 1, N do
		local f = (i - 1) / (N - 1)
		local k = if f < 0.3 then 0.98 + 0.14 * (f / 0.3) else 1.12 - 0.6 * ((f - 0.3) / 0.7) ^ 1.4
		d += PASSO * E * k * 0.5
		self.dist[i] = d
		d += PASSO * E * k * 0.5
		for _, n in { "Segmento_Pele", "Segmento_Escamas", "Segmento_Ventre", "Segmento_Crina", "Segmento_Veias" } do
			por(n, "corpo", Vector3.new(0, 0, 26), k, i)
		end
	end
	self.dist[N + 1] = d
	for _, n in { "Cauda_Pele", "Cauda_Crina", "Cauda_Mechas" } do
		por(n, "corpo", Vector3.new(0, 0, 36), 0.54, N + 1)
	end
	self.comprimento = d + 24 * E
	-- contorno e brilho azul por cima de tudo: dá a leitura de "feito de raio"
	local h = Instance.new("Highlight")
	h.FillColor, h.FillTransparency = C.Plasma, 0.78
	h.OutlineColor, h.OutlineTransparency = C.Claro, 0.25
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Parent = corpo
	self.contorno = h
	return self
end

-- s = posição da cabeça no caminho; ondas = força do serpentear;
-- mira = ponto para onde a cabeça olha (peso 0..1); some abaixo de chaoY e acima de tetoY
function Criatura.posar(self: any, cam: any, s: number, t: number, op: any)
	local function ponto(dist: number): Vector3
		local x = s - dist
		local p = cam:em(x)
		local dir = cam:em(x + 1) - cam:em(x - 1)
		local lado = dir:Cross(Vector3.yAxis)
		lado = if lado.Magnitude > 0.05 then lado.Unit else Vector3.xAxis
		local forca = (op.ondas or 0) * math.clamp(dist / 70, 0, 1)
		return p + lado * math.sin(dist * 0.05 - t * 4) * forca + Vector3.yAxis * math.cos(dist * 0.06 - t * 3) * forca * 0.6
	end
	local function quadro(dist: number): CFrame
		local p, f = ponto(dist), ponto(dist - 3) - ponto(dist + 3)
		local cima = if math.abs(f.Unit.Y) > 0.97 then op.cima or Vector3.xAxis else Vector3.yAxis
		return CFrame.lookAt(p, p + f, cima)
	end
	local cab = quadro(0)
	if op.mira and op.peso > 0 then
		cab = cab:Lerp(CFrame.lookAt(cab.Position, op.mira), op.peso)
	end
	cab *= CFrame.Angles(op.inclina or 0, 0, op.rola or 0)
	self.cabeca = cab
	local E, boca = self.E, self.boca
	local quadros = {
		cabeca = cab,
		mandibula = cab * CFrame.new((QUEIXO - NUCA) * E) * CFrame.Angles(-boca * 0.6, 0, 0),
	}
	local corpo = {}
	for i, dist in self.dist do
		corpo[i] = quadro(dist)
		self.posSeg[i] = corpo[i].Position
	end
	for i, it in self.itens do
		local q = if it.i then corpo[it.i] else quadros[it.grupo]
		self.cfs[i] = q * it.rel
		local y = q.Position.Y
		local ver = y > op.chaoY - 16 and y < op.tetoY
		if self.visivel[it] ~= ver then
			self.visivel[it] = ver
			it.p.Transparency = if ver then 0 else 1
		end
	end
	workspace:BulkMoveTo(self.pecas, self.cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- ponto da boca, útil para sair efeito dela
function Criatura.focinho(self: any): Vector3
	return self.cabeca:PointToWorldSpace((Vector3.new(0, -2, -14) - NUCA) * self.E)
end

return Criatura

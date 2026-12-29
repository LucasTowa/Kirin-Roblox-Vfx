--!strict
-- A coreografia: carga -> nuvens -> surgimento -> rugido -> olhar -> mergulho -> impacto.
-- Tudo depende só do tempo `t`, então dá para pausar, atrasar ou sincronizar.
local Config = require(script.Parent.Config)
local Criatura = require(script.Parent.Criatura)
local Efeitos = require(script.Parent.Efeitos)
local Tela = require(script.Parent.Tela)
local Cena = {}
Cena.__index = Cena
local T, C, UP = Config.Tempo, Config.Cores, Vector3.yAxis

local function f01(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function suave(x: number): number
	return x * x * (3 - 2 * x)
end
local function sai(x: number): number
	return 1 - (1 - x) ^ 3
end
local function rnd(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- op: moldes, pasta, origem (CFrame do conjurador), alvo (Vector3), camera?, telaPai?, luz?, protagonista, tocarSom?
function Cena.nova(op: any)
	local alvo: Vector3 = op.alvo
	local chaoC = op.origem.Position
	local f = (alvo - chaoC) * Vector3.new(1, 0, 1)
	f = if f.Magnitude > 1 then f.Unit else Vector3.new(0, 0, -1)
	local r = f:Cross(UP)
	local self = setmetatable({ op = op, alvo = alvo, eu = chaoC, f = f, r = r, feitos = {}, prox = {}, trem = 0, anterior = 0 }, Cena)
	self.fx = Efeitos.novo(op.pasta, op.moldes)
	self.bicho = Criatura.nova(op.pasta, op.moldes)
	-- caminho: desce em espiral de dentro da nuvem, encara o conjurador e mergulha no alvo
	self.eixo = alvo + f * 118 + r * 62
	local pts: { Vector3 } = {}
	for i = 0, 10 do
		local th = math.pi - (10 - i) / 10 * math.pi * 2.6
		table.insert(pts, self.eixo + (r * math.cos(th) + f * math.sin(th)) * 62 + UP * (108 + (10 - i) * 15))
	end
	table.insert(pts, alvo + f * 88 + UP * 98)
	local iPaira = #pts
	table.insert(pts, alvo + f * 46 + UP * 84)
	table.insert(pts, alvo + f * 14 + UP * 40)
	table.insert(pts, alvo)
	local iAlvo = #pts
	table.insert(pts, alvo - f * 6 - UP * 60)
	table.insert(pts, alvo - f * 6 - UP * 160)
	self.cam = Criatura.caminho(pts)
	self.sPaira, self.sAlvo = self.cam.marcos[iPaira], self.cam.marcos[iAlvo] - 22 * Config.EscalaCriatura
	self.nuvens = {}
	local mol = op.moldes.VFX_Nuvem
	for i = 1, 46 do
		local p = mol.peca:Clone()
		p.Color, p.Material, p.Transparency = C.Nuvem, Enum.Material.SmoothPlastic, 1
		p.Parent = op.pasta
		self.nuvens[i] = {
			p = p, ang = i * 2.399, raio = 22 + 112 * math.sqrt(i / 46), y = 186 + rnd(-9, 9) + 16 * (i / 46), k = rnd(2.4, 4.4), vel = rnd(0.35, 0.6), brilho = 0,
		}
	end
	-- névoa de partículas costura os gomos da nuvem
	for i = 1, 46, 5 do
		local e = self.fx:particulas(self.nuvens[i].p, "fumaca", C.Nuvem, 46, 7)
		e.Speed = NumberRange.new(4, 12)
	end
	-- luz que acompanha a cabeça
	self.luz = Instance.new("PointLight")
	self.luz.Color, self.luz.Range, self.luz.Brightness = C.Plasma, 60, 0
	self.luz.Parent = self.bicho.nucleo
	self.faisca = self.fx:particulas(self.bicho.nucleo, "faisca", C.Claro, 2.6, 0)
	if op.telaPai then
		self.tela = Tela.nova(op.telaPai, op.luz)
	end
	return self
end

function Cena.uma(self: any, nome: string, t: number, quando: number): boolean
	if t >= quando and not self.feitos[nome] then
		self.feitos[nome] = true
		return true
	end
	return false
end
function Cena.cada(self: any, nome: string, t: number, a: number, b: number, intervalo: number): boolean
	if t < a or t > b or t < (self.prox[nome] or 0) then
		return false
	end
	self.prox[nome] = t + intervalo
	return true
end
function Cena.som(self: any, nome: string)
	if self.op.tocarSom then
		self.op.tocarSom(nome, self.alvo)
	end
end

function Cena.nuvemRaio(self: any): Vector3
	local n = self.nuvens[math.random(1, #self.nuvens)]
	n.brilho = 1
	return n.p.CFrame.Position
end

function Cena.anel(self: any, cf: CFrame, de: number, ate: number, dur: number, cor: Color3, alt: number?)
	self.fx:malha({
		nome = "VFX_Anel", cor = cor, dur = dur, cf = cf,
		escala = function(a) local k = de + (ate - de) * sai(a); return Vector3.new(k, (alt or 1) * k * (1 - a * 0.7), k) end,
		transp = function(a) return 0.25 + 0.75 * a ^ 1.3 end,
		giro = function(a) return CFrame.Angles(0, a * 1.5, 0) end,
	})
end

function Cena.explodir(self: any)
	local fx, a = self.fx, self.alvo
	self:som("Impacto")
	self.trem = 5
	-- estrela de impacto em três camadas
	for i, c in { C.Destaque, C.Plasma, Color3.new(0.9, 0.97, 1) } do
		local k = 6.4 - i * 1.25
		fx:malha({
			nome = "VFX_Explosao", cor = c, dur = 0.55 + 0.1 * (3 - i), cf = CFrame.new(a + UP * 6) * CFrame.Angles(i, i * 2, 0),
			escala = function(x) return k * sai(math.min(1, x * 2.2)) * (1 - math.max(0, x - 0.45) * 1.5) end,
			transp = function(x) return math.max(0, x - 0.4) / 0.6 end,
			giro = function(x) return CFrame.Angles(0, x * 0.9, x * 0.4) end,
		})
	end
	-- domo de energia
	for i, c in { C.Plasma, C.Destaque } do
		local d = fx:bloco(Enum.PartType.Ball, c, 0.5)
		fx:anim(0.9 + i * 0.2, function(x)
			local s = (70 + i * 34) * sai(x)
			d.Size, d.CFrame, d.Transparency = Vector3.one * math.max(s, 0.1), CFrame.new(a), 0.45 + 0.55 * x
		end, { d })
	end
	-- coluna que sobe ao céu e afina
	for i, c in { C.Plasma, Color3.new(0.9, 0.97, 1) } do
		local col = fx:bloco(Enum.PartType.Cylinder, c, 0)
		fx:anim(1.7, function(x)
			local w = (if i == 1 then 30 else 17) * (if x < 0.12 then x / 0.12 else (1 - (x - 0.12) / 0.88) ^ 1.6) * (1 + 0.12 * math.sin(x * 90))
			col.Size, col.CFrame = Vector3.new(230, math.max(w, 0.05), math.max(w, 0.05)), CFrame.new(a + UP * 110) * CFrame.Angles(0, 0, math.pi / 2)
			col.Transparency = if i == 1 then 0.45 + 0.55 * x else x ^ 3
		end, { col })
	end
	for i, ate in { 5.5, 9, 13 } do
		self:anel(CFrame.new(a + UP * (1 + i)), 0.6, ate, 0.7 + i * 0.22, if i == 2 then C.Destaque else C.Claro, 2.2)
	end
	self:anel(CFrame.new(a + UP * 42) * CFrame.Angles(0.15, 0, 0.1), 0.6, 4.6, 0.8, C.Destaque, 1)
	for i = 0, 1 do
		fx:malha({
			nome = "VFX_Espiral", cor = if i == 0 then C.Destaque else C.Plasma, dur = 1.5, cf = CFrame.new(a + UP * 30),
			escala = function(x) local k = 1.5 + i * 1.1 + 2.2 * sai(x); return Vector3.new(k, 2.7 * sai(math.min(1, x * 2.5)), k) end,
			transp = function(x) return x ^ 2 end,
			giro = function(x) return CFrame.Angles(0, -x * 9 + i * 0.8, 0) end,
		})
	end
	-- chão
	fx:malha({
		nome = "VFX_Cratera", cor = C.Rocha, material = Enum.Material.Slate, dur = 3.2, cf = function(x)
			return CFrame.new(a + UP * (3.6 - 13 * math.max(0, x - 0.8) / 0.2))
		end,
		escala = function(x) local k = 1.9 * sai(math.min(1, x * 12)); return Vector3.new(k, k * 1.3, k) end,
	})
	fx:malha({
		nome = "VFX_Rachadura", cor = C.Plasma, dur = 3.2, cf = CFrame.new(a + UP * 0.3),
		escala = function(x) local k = 3.6 * sai(math.min(1, x * 9)); return Vector3.new(k, 1.4, k) end,
		transp = function(x) return math.max(0, x - 0.35) / 0.65 end,
	})
	fx:rochas(a + UP * 2, 34, 62, C.Rocha)
	for i = 1, 16 do
		local ang = i / 16 * math.pi * 2
		local d = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local dist, k = rnd(48, 74), rnd(1.3, 2.4)
		fx:malha({
			nome = "VFX_Nuvem", cor = C.Nuvem:Lerp(C.Rocha, 0.5), material = Enum.Material.SmoothPlastic, dur = rnd(1.6, 2.3),
			cf = function(x) return CFrame.new(a + d * dist * sai(x) + UP * (3 + 14 * x)) * CFrame.Angles(0, ang + x, 0) end,
			escala = function(x) return k * sai(math.min(1, x * 4)) * (1 - x ^ 3) end,
			transp = function(x) return 0.45 + 0.55 * x ^ 1.2 end,
		})
		if i % 2 == 0 then
			fx:raio(a + UP * 4, a + d * rnd(45, 85) + UP * rnd(0, 34), { larg = 2.2, desvio = 9, n = 8, cor = if i % 4 == 0 then C.Destaque else C.Plasma, vida = rnd(0.25, 0.5), ramos = 1 })
		end
	end
	local base = fx:bloco(Enum.PartType.Block, C.Claro, 1)
	base.Size, base.CFrame = Vector3.new(16, 1, 16), CFrame.new(a + UP * 2)
	local luz = Instance.new("PointLight")
	luz.Color, luz.Range = C.Plasma, 60
	luz.Parent = base
	fx:particulas(base, "faisca", C.Claro, 4, 0):Emit(140)
	fx:particulas(base, "fumaca", C.Nuvem, 26, 0):Emit(45)
	fx:anim(3, function(x) luz.Brightness = 14 * (1 - x) ^ 2 end, { base })
end

function Cena.camera(self: any, t: number): (CFrame, number, number, number)
	local eu, a, f, r, cab = self.eu, self.alvo, self.f, self.r, self.bicho.cabeca
	local pos: Vector3, olha: Vector3, fov: number, rola = nil :: any, nil :: any, 60, 0
	if t < 1.45 then -- órbita baixa na frente do conjurador
		local x = suave(t / 1.45)
		local ang = 0.5 + 1.0 * x
		pos = eu + (f * math.cos(ang) + r * math.sin(ang)) * (15 - 3 * x) + UP * (1.5 - 1.5 * x)
		olha, fov, rola = eu + UP * (2 + 1.8 * x), 58, 0.08
	elseif t < T.Rugido - 0.25 then -- plano aberto: a serpente rasga as nuvens
		local x = f01(t, 1.45, T.Rugido - 0.25)
		pos = a - f * (20 - 20 * x) - r * (72 - 20 * x) + UP * (26 + 18 * x)
		olha, fov, rola = (self.eixo + UP * 165):Lerp(cab.Position, 0.35 + 0.5 * suave(x)), 74, -0.06
	elseif t < T.Olhar then -- de baixo, de frente: rugido
		local x = f01(t, T.Rugido - 0.25, T.Olhar)
		pos = a + f * (2 + 8 * x) - r * (24 - 8 * x) + UP * (88 - 5 * x)
		olha, fov = cab.Position + UP * 3, 66 - 8 * sai(x)
	elseif t < T.Mergulho then -- close nos olhos
		local x = f01(t, T.Olhar, T.Mergulho)
		pos = cab:PointToWorldSpace(Vector3.new(-19 + 3 * x, 4, -39 + 3 * x))
		olha, fov, rola = cab:PointToWorldSpace(Vector3.new(-3, 2.5, -20)), 46 - 8 * x, 0.16
	elseif t < T.Impacto then -- do chão, vendo ela cair
		local x = f01(t, T.Mergulho, T.Impacto)
		pos = a - f * (34 + 14 * x) - r * 34 + UP * 5
		olha, fov, rola = cab.Position:Lerp(a + UP * 16, x ^ 3), 70 + 22 * x, 0.1 * x
	else -- recuo com a explosão
		local x = sai(f01(t, T.Impacto, T.Volta))
		local ang = 0.55 + 0.45 * x
		pos = a - (f * math.cos(ang) + r * math.sin(ang)) * (92 + 46 * x) + UP * (14 + 30 * x)
		olha, fov = a + UP * (30 - 8 * x), 82 - 14 * x
	end
	return CFrame.lookAt(pos, olha) * CFrame.Angles(0, 0, rola), fov, 0.5, 0.5
end

-- devolve false quando a cena termina
function Cena.passo(self: any, t: number): boolean
	local dt = math.clamp(t - self.anterior, 0, 0.1)
	self.anterior = t
	local fx, b, a, eu, f, r = self.fx, self.bicho, self.alvo, self.eu, self.f, self.r
	fx:passo(t)

	-- nuvens girando
	local abre = suave(f01(t, 0.1, 1.5)) * (1 - suave(f01(t, T.Impacto + 0.9, T.Fim - 0.3)))
	for _, n in self.nuvens do
		n.brilho = math.max(0, n.brilho - dt * 5)
		local ang = n.ang + t * n.vel
		n.p.CFrame = CFrame.new(self.eixo + Vector3.new(math.cos(ang) * n.raio, n.y, math.sin(ang) * n.raio)) * CFrame.Angles(0, -ang, 0) * self.op.moldes.VFX_Nuvem.rot
		n.p.Size = self.op.moldes.VFX_Nuvem.tam * math.max(n.k * abre, 0.01)
		n.p.Transparency = if abre < 0.02 then 1 else 0.04
		n.p.Color = C.Nuvem:Lerp(C.Claro, n.brilho * 0.75)
	end

	-- 1) carga
	if self:uma("carga", t, 0.05) then
		self:som("Carga")
		fx:malha({
			nome = "VFX_Rachadura", cor = C.Plasma, dur = 2.4, cf = CFrame.new(eu - UP * 2.8),
			escala = function(x) local k = 0.9 * sai(math.min(1, x * 3)); return Vector3.new(k, 0.4, k) end,
			transp = function(x) return math.max(0, x - 0.6) / 0.4 end,
		})
		for i = 0, 1 do
			fx:malha({
				nome = "VFX_Espiral", cor = if i == 0 then C.Destaque else C.Plasma, dur = 1.6, cf = CFrame.new(eu + UP * 2),
				escala = function(x) local k = (0.55 + i * 0.3) * (1 - 0.45 * x) * math.min(1, x * 6); return Vector3.new(k, 0.5 * sai(x), k) end,
				transp = function(x) return 0.3 + 0.7 * x ^ 3 end,
				giro = function(x) return CFrame.Angles(0, x * (10 - i * 3), 0) end,
			})
		end
	end
	if self:cada("raioCarga", t, 0.15, 1.4, 0.07) then
		local ang, d = rnd(0, 6.28), rnd(9, 26)
		local p = eu + Vector3.new(math.cos(ang) * d, -3, math.sin(ang) * d)
		fx:raio(p + Vector3.new(rnd(-20, 20), 95, rnd(-20, 20)), p, { larg = 0.9, desvio = 7, n = 11, cor = if math.random() < 0.3 then C.Destaque else C.Plasma, vida = 0.22, ramos = 1 })
		self:anel(CFrame.new(p + UP * 0.3), 0.05, 0.5, 0.3, C.Claro)
		self.trem = math.max(self.trem, 0.35)
	end
	-- raio final que sai da mão e abre o céu
	if self:uma("abre", t, T.Surge) then
		fx:raio(self.eixo + UP * 190, eu + UP * 6, { larg = 2, desvio = 18, n = 16, cor = C.Plasma, vida = 0.4, ramos = 3 })
		self:anel(CFrame.new(self.eixo + UP * 176), 2, 13, 0.9, C.Plasma)
		self.trem = 1.4
	end
	if self:cada("raioNuvem", t, 0.7, T.Impacto + 0.6, 0.09) then
		local p, q = self:nuvemRaio(), self:nuvemRaio()
		fx:raio(p - UP * 14, q - UP * 14, { larg = 2.2, desvio = 16, n = 9, ramos = 1, cor = if math.random() < 0.4 then C.Destaque else C.Plasma, vida = 0.22 })
	end

	-- 2) posição da criatura no caminho
	local s: number
	local recuo = 14 * suave(f01(t, T.Olhar - 0.1, T.Mergulho))
	local paira = self.sPaira + 10 * suave(f01(t, T.Rugido, T.Olhar)) - recuo
	local vel = 560
	if t < T.Rugido then
		s = self.sPaira * sai(f01(t, T.Surge, T.Rugido))
	elseif t < T.Mergulho then
		s = paira
	elseif t < T.Impacto then
		s = paira + (self.sAlvo - paira) * f01(t, T.Mergulho, T.Impacto) ^ 2.4
	else
		s = self.sAlvo + vel * (t - T.Impacto)
	end
	local rugindo = suave(f01(t, T.Rugido - 0.15, T.Rugido + 0.12)) * (1 - suave(f01(t, T.Olhar - 0.3, T.Olhar)))
	local caindo = suave(f01(t, T.Mergulho, T.Mergulho + 0.25))
	b.boca = 0.06 + 0.94 * rugindo + 0.75 * caindo + 0.05 * rugindo * math.sin(t * 70)
	b:posar(self.cam, s, t, {
		ondas = 9 * (1 - caindo), cima = f, chaoY = a.Y, tetoY = if t < T.Surge then -1e9 else a.Y + 205,
		mira = a - r * 14 + UP * 80, peso = 0.85 * suave(f01(t, T.Rugido - 0.5, T.Rugido)) * (1 - caindo),
		inclina = 0.1 * rugindo - 0.12 * suave(f01(t, T.Olhar - 0.1, T.Olhar + 0.2)) * (1 - caindo), rola = 5 * caindo * f01(t, T.Mergulho, T.Impacto) ^ 2,
	})
	local viva = t > T.Surge and s - b.comprimento < self.cam.marcos[#self.cam.marcos]
	self.luz.Brightness = if viva then 6 + 6 * rugindo else 0
	self.faisca.Rate = if viva and t < T.Impacto then 70 else 0
	if self.olhar == nil and t >= T.Olhar then
		self.olhar = true
		b.olhos.Color = Color3.fromRGB(255, 70, 60)
	end
	-- arcos elétricos pulando pelo corpo
	if viva and t < T.Impacto + 0.5 and self:cada("arco", t, T.Surge, T.Impacto + 0.5, 0.018) then
		local i = math.random(1, #b.posSeg - 9)
		local p, q = b.posSeg[i], b.posSeg[i + math.random(4, 9)]
		if p.Y > a.Y and q.Y > a.Y and p.Y < a.Y + 195 then
			local o = Vector3.new(rnd(-1, 1), rnd(-0.4, 1), rnd(-1, 1)).Unit * 10
			fx:raio(p + o, q + o, { larg = 1.5, desvio = 9, n = 7, ramos = 1, cor = if math.random() < 0.35 then C.Destaque else C.Plasma, vida = 0.16 })
		end
	end

	-- 3) rugido
	if self:uma("rugido", t, T.Rugido) then
		self:som("Rugido")
		self.trem = 2.6
	end
	if self:cada("onda", t, T.Rugido, T.Olhar - 0.25, 0.14) then
		local boca = b:focinho()
		local dir = b.cabeca.LookVector
		self:anel(CFrame.lookAt(boca, boca + dir) * CFrame.Angles(math.pi / 2, 0, 0), 0.4, 6, 0.42, C.Claro)
		local p = b.cabeca.Position
		for _ = 1, 6 do
			fx:raio(p, p + Vector3.new(rnd(-1, 1), rnd(-0.7, 1), rnd(-1, 1)).Unit * rnd(50, 85), { larg = 1.8, desvio = 12, n = 9, cor = if math.random() < 0.35 then C.Destaque else C.Plasma, vida = 0.22, ramos = 2 })
		end
		self.trem = math.max(self.trem, 1.6)
	end

	-- tempestade: raios verticais em volta enquanto ele ruge e encara
	if self:cada("tempestade", t, T.Rugido - 0.6, T.Mergulho, 0.07) then
		local p = self:nuvemRaio()
		local q = Vector3.new(p.X + rnd(-30, 30), a.Y, p.Z + rnd(-30, 30))
		fx:raio(p, q, { larg = rnd(1.6, 3), desvio = 16, n = 12, ramos = 2, cor = if math.random() < 0.3 then C.Destaque else C.Plasma, vida = 0.24 })
	end

	-- 4) mergulho
	if self:uma("mergulho", t, T.Mergulho) then
		self:som("Mergulho")
		-- aviso no chão: o anel fecha até o impacto
		self:anel(CFrame.new(a + UP * 0.6), Config.RaioDano / 10, 0.5, T.Impacto - T.Mergulho, C.Destaque)
	end
	if self:cada("cone", t, T.Mergulho + 0.12, T.Impacto - 0.03, 0.075) then
		local p, dir = b.cabeca.Position, b.cabeca.LookVector
		self:anel(CFrame.lookAt(p, p + dir) * CFrame.Angles(math.pi / 2, 0, 0), 1.4, 4.6, 0.4, C.Plasma)
		fx:raio(b:focinho(), a + Vector3.new(rnd(-30, 30), 0, rnd(-30, 30)), { larg = 1.5, desvio = 9, n = 8, cor = C.Plasma, vida = 0.18, ramos = 1 })
		self.trem = math.max(self.trem, 0.8)
	end
	-- rastro: o caminho por onde ele passou continua descarregando
	if self:cada("rastro", t, T.Mergulho + 0.1, T.Impacto + 0.35, 0.04) then
		local topo = a + f * rnd(30, 95) + r * rnd(-25, 25) + UP * rnd(80, 185)
		fx:raio(topo, a + Vector3.new(rnd(-14, 14), 0, rnd(-14, 14)), { larg = rnd(1.4, 3), desvio = 16, n = 12, ramos = 2, cor = if math.random() < 0.3 then C.Destaque else C.Plasma, vida = 0.26 })
	end
	-- depois do impacto o céu inteiro cai no mesmo ponto
	if self:cada("pilar", t, T.Impacto + 0.02, T.Impacto + 1.5, 0.06) then
		local ang, k = rnd(0, 6.28), 1 - f01(t, T.Impacto + 0.6, T.Impacto + 1.5)
		local lado = Vector3.new(math.cos(ang), 0, math.sin(ang))
		fx:raio(a + lado * rnd(5, 45) + UP * 190, a + lado * rnd(0, 26), { larg = 1 + 2.6 * k, desvio = 18, n = 13, ramos = 2, cor = if math.random() < 0.3 then C.Destaque else C.Plasma, vida = 0.24 })
	end

	-- 5) impacto e resto de eletricidade
	if self:uma("impacto", t, T.Impacto) then
		self:explodir()
	end
	if self:cada("resto", t, T.Impacto + 0.1, T.Volta, 0.05 + 0.12 * f01(t, T.Impacto, T.Volta)) then
		local ang, d = rnd(0, 6.28), rnd(6, 44)
		local p = a + Vector3.new(math.cos(ang) * d, 1, math.sin(ang) * d)
		local k = 1 - 0.6 * f01(t, T.Impacto, T.Volta)
		fx:raio(p, p + Vector3.new(rnd(-22, 22), rnd(6, 40) * k, rnd(-22, 22)), { larg = 1.3 * k, desvio = 6, n = 6, cor = if math.random() < 0.5 then C.Destaque else C.Plasma, vida = 0.2 })
	end

	-- tela e câmera
	self.trem = math.max(0, self.trem - dt * (2 + self.trem * 1.8))
	if self.tela then
		local prot = self.op.protagonista
		local escuro = suave(f01(t, 0, 0.7)) * (1 - suave(f01(t, T.Volta - 0.4, T.Fim - 0.2)))
		local d = t - T.Impacto
		local forte = if Config.FlashesReduzidos then 0.35 else 1
		local clarao = math.max(
			0.45 * (1 - f01(t, T.Surge, T.Surge + 0.2)) * (if t >= T.Surge then 1 else 0),
			(if d >= 0.17 then 0.95 * (1 - f01(d, 0.17, 0.6)) ^ 1.5 else 0)
		) * forte
		self.tela:luzes(escuro, clarao)
		if d >= 0 and d < 0.17 and not Config.FlashesReduzidos then
			self.tela:impacto(d > 0.055 and d < 0.115)
		end
		if prot then
			self.tela:tarjas(suave(f01(t, 0, 0.35)) * (1 - suave(f01(t, T.Volta - 0.3, T.Volta + 0.2))))
			self.tela:nome((if Config.MostrarTitulo then 1 else 0) * sai(f01(t, T.Rugido + 0.1, T.Rugido + 0.3)) * (1 - f01(t, T.Olhar - 0.15, T.Olhar)))
			local linhas = if t > T.Olhar and t < T.Mergulho then 0.55 elseif t > T.Mergulho and t < T.Impacto then 0.9 elseif rugindo > 0.9 then 0.4 else 0
			self.tela:velocidade(linhas, 0.5, 0.5)
		end
	end
	local cam = self.op.camera
	if cam then
		local k = self.trem
		local tremor = CFrame.new(math.noise(t * 23, 1) * k, math.noise(t * 23, 7) * k, 0) * CFrame.Angles(math.noise(t * 19, 3) * k * 0.03, math.noise(t * 19, 5) * k * 0.03, math.noise(t * 17, 9) * k * 0.04)
		if self.op.protagonista and Config.CameraCinematica and t < T.Volta then
			local cf, fov = self:camera(t)
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame, cam.FieldOfView = cf * tremor, fov
		elseif k > 0.05 and (cam.CFrame.Position - a).Magnitude < 400 then
			cam.CFrame *= tremor -- quem assiste só sente o tremor
		end
	end
	return t < T.Fim
end

function Cena.destruir(self: any)
	if self.tela then
		self.tela:destruir()
	end
	self.op.pasta:Destroy()
end

return Cena

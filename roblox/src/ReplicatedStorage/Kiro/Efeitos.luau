--!strict
-- Motor de VFX guiado por tempo: malhas neon, raios em zigue-zague, rochas e partículas.
local Kit = require(script.Parent.Kit)
local Config = require(script.Parent.Config)
local Efeitos = {}
Efeitos.__index = Efeitos

local MAX_RAIO = 900 * Config.QuantidadeRaios -- teto de pedaços de raio vivos ao mesmo tempo

function Efeitos.novo(pasta: Instance, moldes: any)
	return setmetatable({ pasta = pasta, moldes = moldes, t = 0, vivos = {} :: { any }, livres = {} :: { BasePart }, nRaio = 0 }, Efeitos)
end

function Efeitos.bloco(self: any, forma: Enum.PartType, cor: Color3, transp: number?): Part
	local p = Instance.new("Part")
	p.Shape = forma
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, cor, transp or 0
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = self.pasta
	return p
end

-- anima `fn(a)` com a de 0 a 1; no fim chama `fim` (padrão: destruir as peças)
function Efeitos.anim(self: any, dur: number, fn: (number) -> (), pecas: { Instance }?, fim: (() -> ())?)
	fn(0)
	table.insert(self.vivos, { t0 = self.t, dur = dur, fn = fn, pecas = pecas, fim = fim })
end

function Efeitos.passo(self: any, t: number)
	self.t = t
	local lista = self.vivos
	for i = #lista, 1, -1 do
		local v = lista[i]
		local a = (t - v.t0) / v.dur
		if a >= 1 then
			table.remove(lista, i)
			if v.fim then
				v.fim()
			end
			for _, p in v.pecas or {} do
				p:Destroy()
			end
		else
			v.fn(math.max(a, 0))
		end
	end
end

-- op: nome, cf, dur, escala(a), transp(a)?, cor?, giro(a)? (CFrame), material?
function Efeitos.malha(self: any, op: any): MeshPart
	local m = self.moldes[op.nome]
	local p = m.peca:Clone()
	p.Color = op.cor
	p.Material = op.material or Enum.Material.Neon
	p.Parent = self.pasta
	self:anim(op.dur, function(a)
		p.Size = Kit.tamanho(m, op.escala(a))
		p.Transparency = if op.transp then op.transp(a) else 0
		local cf = if type(op.cf) == "function" then op.cf(a) else op.cf
		p.CFrame = cf * (if op.giro then op.giro(a) else CFrame.identity) * m.rot
	end, { p })
	return p
end

local function pontos(a: Vector3, b: Vector3, n: number, desvio: number): { Vector3 }
	n = math.floor(n * 1.7)
	local d = b - a
	local eixo = CFrame.lookAt(a, b, if math.abs(d.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	local r = { a }
	for i = 1, n - 1 do
		local f = (i + (math.random() - 0.5) * 0.5) / n
		-- curva larga + tremor fino: lê como raio, não como escada
		local forca = desvio * (if i % 3 == 0 then 1 else 0.55) * math.sqrt(math.sin(math.pi * f))
		r[i + 1] = a + d * f + eixo.RightVector * ((math.random() - 0.5) * 2 * forca) + eixo.UpVector * ((math.random() - 0.5) * 2 * forca)
	end
	r[n + 1] = b
	return r
end

-- op: larg, desvio, n, cor, vida, ramos
function Efeitos.raio(self: any, a: Vector3, b: Vector3, op: any)
	if (b - a).Magnitude < 0.5 or self.nRaio > MAX_RAIO or math.random() > Config.QuantidadeRaios then
		return
	end
	local pecas: { any } = {}
	local function traco(pts: { Vector3 }, larg: number)
		for i = 1, #pts - 1 do
			local meio, len = (pts[i] + pts[i + 1]) / 2, (pts[i + 1] - pts[i]).Magnitude
			local w = larg * (1 - 0.55 * i / #pts)
			for camada = 1, 2 do
				local p = table.remove(self.livres) or self:bloco(Enum.PartType.Block, op.cor)
				p.Color = if camada == 1 then Color3.new(0.9, 0.97, 1) else op.cor
				p.CFrame = CFrame.lookAt(meio, pts[i + 1])
				table.insert(pecas, { p = p, w = if camada == 1 then w * 0.42 else w * 1.35, len = len + w * 0.4, base = if camada == 1 then 0 else 0.55 })
			end
		end
	end
	local pts = pontos(a, b, op.n or 8, op.desvio or 6)
	traco(pts, op.larg or 1)
	for _ = 1, op.ramos or 0 do
		local i = math.random(2, #pts - 1)
		local dir = (pts[i + 1] - pts[i - 1]).Unit
		local lado = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.8
		traco(pontos(pts[i], pts[i] + (dir + lado).Unit * (b - a).Magnitude * (0.15 + math.random() * 0.2), 4, (op.desvio or 6) * 0.4), (op.larg or 1) * 0.5)
	end
	self.nRaio += #pecas
	self:anim(op.vida or 0.2, function(k)
		local f = if k < 0.25 then 1 elseif k < 0.4 then 0.45 else (1 - k) / 0.6 * 1.1 -- pisca uma vez e afina
		for _, x in pecas do
			local w = math.max(x.w * f, 0.05)
			x.p.Size = Vector3.new(w, w, x.len)
			x.p.Transparency = x.base + (1 - x.base) * math.max(0, k - 0.5) * 1.6
		end
	end, nil, function()
		self.nRaio -= #pecas
		for _, x in pecas do
			x.p.Transparency = 1
			table.insert(self.livres, x.p)
		end
	end)
end

function Efeitos.rochas(self: any, centro: Vector3, n: number, forca: number, cor: Color3)
	for _ = 1, n do
		local ang = math.random() * math.pi * 2
		local v = Vector3.new(math.cos(ang), 0, math.sin(ang)) * forca * (0.35 + math.random() * 0.65) + Vector3.yAxis * forca * (0.8 + math.random() * 0.9)
		local eixo = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5).Unit
		local dur, tam, giro = 1.5 + math.random() * 0.7, 0.6 + math.random() ^ 2 * 2.2, 4 + math.random() * 8
		self:malha({
			nome = "VFX_Rocha", cor = cor, material = Enum.Material.Slate, dur = dur,
			escala = function(a) return tam * math.min(1, (1 - a) * 5) end,
			cf = function(a)
				local s = a * dur
				local p = centro + v * s - Vector3.yAxis * 70 * s * s
				return CFrame.new(p.X, math.max(p.Y, centro.Y + 0.5), p.Z) * CFrame.fromAxisAngle(eixo, s * giro)
			end,
		})
	end
end

-- partículas com texturas que já vêm no Roblox (não precisa subir nada)
function Efeitos.particulas(self: any, onde: Instance, tipo: string, cor: Color3, tam: number, taxa: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(cor)
	e.Rate = taxa
	e.SpreadAngle = Vector2.new(180, 180)
	if tipo == "faisca" then
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.LightEmission, e.Lifetime, e.Speed = 1, NumberRange.new(0.3, 0.9), NumberRange.new(20, 70)
		e.Drag = 3
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, tam), NumberSequenceKeypoint.new(1, 0) })
	else
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.LightEmission, e.Lifetime, e.Speed = 0.1, NumberRange.new(1.2, 2.4), NumberRange.new(15, 45)
		e.Drag = 2
		e.RotSpeed = NumberRange.new(-40, 40)
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, tam * 0.4), NumberSequenceKeypoint.new(1, tam) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	end
	e.Parent = onde
	return e
end

return Efeitos

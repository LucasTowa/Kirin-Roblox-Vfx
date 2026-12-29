--!strict
-- Efeitos de tela: tarjas, título, linhas de velocidade, clarão e correção de cor.
local Config = require(script.Parent.Config)
local Tela = {}
Tela.__index = Tela

local function quadro(pai: Instance, nome: string, cor: Color3, z: number): Frame
	local f = Instance.new("Frame")
	f.Name, f.BackgroundColor3, f.BorderSizePixel, f.ZIndex = nome, cor, 0, z
	f.Parent = pai
	return f
end

function Tela.nova(pai: Instance, luz: Instance)
	local g = Instance.new("ScreenGui")
	g.Name, g.IgnoreGuiInset, g.ResetOnSpawn, g.DisplayOrder = "KiroTela", true, false, 50
	local self = setmetatable({ gui = g, linhas = {} :: { any }, forcaLinhas = 0, clarao = 0 }, Tela)
	for i = 1, 44 do
		local f = quadro(g, "Linha", Color3.new(0.85, 0.94, 1), 2)
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BackgroundTransparency = 1
		self.linhas[i] = f
	end
	self.flash = quadro(g, "Clarao", Color3.new(1, 1, 1), 3)
	self.flash.Size = UDim2.fromScale(1, 1)
	self.flash.BackgroundTransparency = 1
	self.cima = quadro(g, "TarjaCima", Color3.new(0, 0, 0), 5)
	self.baixo = quadro(g, "TarjaBaixo", Color3.new(0, 0, 0), 5)
	self.baixo.AnchorPoint = Vector2.new(0, 1)
	self.baixo.Position = UDim2.fromScale(0, 1)
	local function texto(txt: string, y: number, alt: number, cor: Color3): TextLabel
		local l = Instance.new("TextLabel")
		l.Name, l.Text, l.TextColor3, l.BackgroundTransparency = "Titulo", txt, cor, 1
		l.Font, l.TextScaled, l.TextTransparency, l.ZIndex = Enum.Font.GothamBlack, true, 1, 6
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Size, l.Position = UDim2.fromScale(0.6, alt), UDim2.fromScale(0.06, y)
		l.Parent = g
		return l
	end
	self.titulo = texto(Config.Titulo, 0.66, 0.11, Config.Cores.Claro)
	self.sub = texto(Config.Subtitulo, 0.775, 0.045, Config.Cores.Destaque)
	self.cc = Instance.new("ColorCorrectionEffect")
	self.cc.Name = "KiroCor"
	self.cc.Parent = luz
	self.bloom = Instance.new("BloomEffect")
	self.bloom.Name = "KiroBrilho"
	self.bloom.Intensity, self.bloom.Size, self.bloom.Threshold = 0, 30, 1.1
	self.bloom.Parent = luz
	g.Parent = pai
	return self
end

function Tela.tarjas(self: any, k: number)
	self.cima.Size, self.baixo.Size = UDim2.fromScale(1, 0.1 * k), UDim2.fromScale(1, 0.1 * k)
end

function Tela.nome(self: any, k: number)
	self.titulo.TextTransparency, self.sub.TextTransparency = 1 - k, 1 - k
	self.titulo.Position = UDim2.fromScale(0.06 - 0.05 * (1 - k), 0.66)
	self.sub.Position = UDim2.fromScale(0.06 + 0.05 * (1 - k), 0.775)
end

function Tela.luzes(self: any, escuro: number, clarao: number, corClarao: Color3?)
	self.cc.Brightness, self.cc.Contrast, self.cc.Saturation = -0.03 * escuro, 0.1 * escuro, -0.08 * escuro
	self.cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(212, 224, 255), escuro)
	self.bloom.Intensity = 0.9 * escuro
	self.flash.BackgroundColor3 = corClarao or Color3.new(0.9, 0.96, 1)
	self.flash.BackgroundTransparency = 1 - clarao
end

-- quadro de impacto: tudo vira preto e branco estourado
function Tela.impacto(self: any, negativo: boolean)
	self.cc.Saturation, self.cc.Contrast = -1, 2.2
	self.cc.Brightness = if negativo then -0.35 else 0.25
	self.cc.TintColor = if negativo then Config.Cores.Destaque else Color3.new(1, 1, 1)
end

function Tela.velocidade(self: any, forca: number, centroX: number, centroY: number)
	for _, f in self.linhas do
		if forca <= 0 then
			f.BackgroundTransparency = 1
		else
			local ang = math.random() * math.pi * 2
			local r = 0.44 + math.random() * 0.3
			local len = 0.18 + math.random() * 0.3
			f.Position = UDim2.fromScale(centroX + math.cos(ang) * r * 1.1, centroY + math.sin(ang) * r)
			f.Size = UDim2.new(len, 0, 0, math.random(1, 4))
			-- ângulo em pixels numa tela 16:9
			f.Rotation = math.deg(math.atan2(math.sin(ang) * 9, math.cos(ang) * 1.1 * 16))
			f.BackgroundTransparency = 1 - forca * (0.3 + math.random() * 0.5)
		end
	end
end

function Tela.destruir(self: any)
	self.gui:Destroy()
	self.cc:Destroy()
	self.bloom:Destroy()
end

return Tela

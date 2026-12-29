--!strict
-- KIRO · tudo que dá para ajustar sem mexer no resto.
return {
	-- Jogabilidade
	Tecla = Enum.KeyCode.R,
	Recarga = 14, -- segundos
	Dano = 85, -- no centro; cai até 40% na borda
	RaioDano = 48, -- studs
	Empurrao = 90,
	DistanciaMin = 55,
	DistanciaMax = 180,
	AcertaJogadores = true, -- false = só NPCs
	PrenderConjurador = true, -- fica parado e sem levar dano durante a cena

	-- Visual
	NomeKit = "Kiro_Kit", -- nome do modelo importado, dentro de ReplicatedStorage
	EscalaCriatura = 1.6,
	Segmentos = 46,
	QuantidadeRaios = 1, -- 1 = exagerado; 0.5 = leve para celular fraco
	CameraCinematica = true,
	FlashesReduzidos = false, -- true = sem quadros de impacto piscando (fotossensibilidade)
	MostrarTitulo = false, -- o golpe não tem nome na tela; ligue se quiser
	Titulo = "KIRO",
	Subtitulo = "",

	Cores = {
		Pele = Color3.fromRGB(70, 132, 214),
		Pele2 = Color3.fromRGB(86, 96, 190),
		Clara = Color3.fromRGB(206, 230, 250),
		Marfim = Color3.fromRGB(240, 246, 255),
		Escuro = Color3.fromRGB(16, 22, 44),
		Lingua = Color3.fromRGB(96, 84, 160),
		Crina = Color3.fromRGB(90, 190, 255),
		Plasma = Color3.fromRGB(64, 164, 255),
		Claro = Color3.fromRGB(170, 225, 255),
		Destaque = Color3.fromRGB(116, 108, 255), -- raios secundários, violeta-azulado
		Olhos = Color3.fromRGB(255, 20, 24),
		Nuvem = Color3.fromRGB(84, 98, 134),
		Rocha = Color3.fromRGB(66, 70, 84),
	},

	-- Sons (opcional): cole seus IDs, ex. "rbxassetid://123". 0 = mudo.
	Sons = { Carga = 0, Rugido = 0, Mergulho = 0, Impacto = 0 } :: { [string]: any },

	-- Marcos da cena em segundos (o servidor usa Impacto para aplicar o dano)
	Tempo = { Surge = 1.3, Rugido = 2.9, Olhar = 3.85, Mergulho = 4.35, Impacto = 5.1, Volta = 7.5, Fim = 8.4 },
}

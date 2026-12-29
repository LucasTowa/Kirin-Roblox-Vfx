--!strict
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")

local eu = Players.LocalPlayer
local pacote = RS:WaitForChild("Kiro")
local Config = require(pacote:WaitForChild("Config"))
local Kit = require(pacote:WaitForChild("Kit"))
local Cena = require(pacote:WaitForChild("Cena"))
local evento = RS:WaitForChild("KiroEvento") :: RemoteEvent

local moldes: any = nil
local function pegarMoldes()
	if not moldes then
		local modelo = RS:WaitForChild(Config.NomeKit, 10)
		if not modelo then
			warn(`[Kiro] Importe Kiro_Kit.glb e deixe o modelo em ReplicatedStorage com o nome "{Config.NomeKit}".`)
			return nil
		end
		local ok, r = pcall(Kit.carregar, modelo)
		if not ok then
			warn(r)
			return nil
		end
		moldes = r
	end
	return moldes
end

local function som(nome: string, onde: Vector3)
	local id = Config.Sons[nome]
	if not id or id == 0 or id == "" then
		return
	end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Position = onde
	p.Parent = workspace
	local s = Instance.new("Sound")
	s.SoundId, s.Volume, s.RollOffMaxDistance = if type(id) == "number" then `rbxassetid://{id}` else id, 2, 900
	s.Parent = p
	s:Play()
	Debris:AddItem(p, 12)
end

-- levanta o braço direito enquanto carrega (R15 e R6)
local function ombro(personagem: Model): any
	for _, d in personagem:GetDescendants() do
		if (d.Name == "RightShoulder" or d.Name == "Right Shoulder") and (d:IsA("Motor6D") or d:IsA("AnimationConstraint")) then
			return d
		end
	end
	return nil
end

evento.OnClientEvent:Connect(function(quem: Player, origem: CFrame, alvo: Vector3, inicio: number)
	local m = pegarMoldes()
	if not m then
		return
	end
	local souEu = quem == eu
	local camera = workspace.CurrentCamera
	local tipoAntes, fovAntes = camera.CameraType, camera.FieldOfView
	local pasta = Instance.new("Folder")
	pasta.Name = "KiroVFX"
	pasta.Parent = workspace
	local cena = Cena.nova({
		moldes = m, pasta = pasta, origem = origem, alvo = alvo, camera = camera, protagonista = souEu,
		-- quem está longe não recebe os efeitos de tela
		telaPai = if souEu or (camera.CFrame.Position - alvo).Magnitude < 350 then eu:WaitForChild("PlayerGui") else nil,
		luz = Lighting, tocarSom = som,
	})
	local junta = if quem.Character then ombro(quem.Character) else nil
	local r6 = junta and junta.Name == "Right Shoulder"
	local tempo = function() return workspace:GetServerTimeNow() - inicio end
	local cBraco = RunService.PreSimulation:Connect(function()
		local t = tempo()
		if junta and junta.Parent and t < Config.Tempo.Mergulho + 0.4 then
			local k = math.clamp(t / 0.3, 0, 1) * (1 - math.clamp((t - Config.Tempo.Mergulho) / 0.15, 0, 1) * 0.5)
			junta.Transform = if r6 then CFrame.Angles(0, 0, k * 2.9) else CFrame.Angles(k * 2.9, 0, 0)
		end
	end)
	local nome = "Kiro" .. tostring(inicio)
	local function encerrar()
		RunService:UnbindFromRenderStep(nome)
		cBraco:Disconnect()
		cena:destruir()
		if souEu then
			camera.CameraType, camera.FieldOfView = tipoAntes, fovAntes
		end
	end
	local devolvida = false
	RunService:BindToRenderStep(nome, Enum.RenderPriority.Camera.Value + 1, function()
		local t = math.max(tempo(), 0)
		local ok, continua = pcall(cena.passo, cena, t)
		if souEu and not devolvida and t >= Config.Tempo.Volta then
			devolvida = true
			camera.CameraType, camera.FieldOfView = tipoAntes, fovAntes
		end
		if not ok then
			warn("[Kiro]", continua)
		end
		if not ok or not continua then
			encerrar() -- em erro também devolve a câmera ao jogador
		end
	end)
end)

local ultimo = -math.huge
local function lancar(_: string, estado: Enum.UserInputState, entrada: InputObject)
	if estado ~= Enum.UserInputState.Begin or os.clock() - ultimo < 0.5 then
		return Enum.ContextActionResult.Pass
	end
	ultimo = os.clock()
	local raiz = eu.Character and eu.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not raiz then
		return Enum.ContextActionResult.Pass
	end
	local alvo = raiz.Position + raiz.CFrame.LookVector * 90
	if entrada.UserInputType == Enum.UserInputType.Keyboard then
		alvo = eu:GetMouse().Hit.Position
	end
	evento:FireServer(alvo)
	return Enum.ContextActionResult.Sink
end
CAS:BindAction("Kiro", lancar, true, Config.Tecla)
CAS:SetTitle("Kiro", "RAIO")
task.spawn(function()
	if not game:IsLoaded() then
		game.Loaded:Wait()
	end
	pegarMoldes()
end)

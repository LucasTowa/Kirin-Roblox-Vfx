--!strict
-- O servidor decide tudo que importa: recarga, alvo válido e dano.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Kiro"):WaitForChild("Config"))

local evento = Instance.new("RemoteEvent")
evento.Name = "KiroEvento"
evento.Parent = RS

local pronto: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(p)
	pronto[p] = nil
end)

local function chao(p: Vector3, ignorar: { Instance }): Vector3?
	local par = RaycastParams.new()
	par.FilterType = Enum.RaycastFilterType.Exclude
	par.FilterDescendantsInstances = ignorar
	local r = workspace:Raycast(p + Vector3.yAxis * 60, -Vector3.yAxis * 400, par)
	return r and r.Position
end

local function causarDano(autor: Player, alvo: Vector3)
	local vistos: { [Humanoid]: boolean } = {}
	for _, parte in workspace:GetPartBoundsInRadius(alvo, Config.RaioDano) do
		local modelo = parte:FindFirstAncestorOfClass("Model")
		local hum = modelo and modelo:FindFirstChildOfClass("Humanoid")
		local raiz = modelo and modelo:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and raiz and not vistos[hum] and hum.Health > 0 and modelo ~= autor.Character then
			vistos[hum] = true
			local dono = Players:GetPlayerFromCharacter(modelo)
			if not dono or Config.AcertaJogadores then
				local d = raiz.Position - alvo
				local perto = 1 - math.clamp(d.Magnitude / Config.RaioDano, 0, 1)
				hum:TakeDamage(Config.Dano * (0.4 + 0.6 * perto)) -- respeita ForceField
				local plano = d * Vector3.new(1, 0, 1)
				local dir = if plano.Magnitude > 0.1 then plano.Unit else Vector3.xAxis
				raiz:ApplyImpulse((dir + Vector3.yAxis * 0.8) * Config.Empurrao * raiz.AssemblyMass)
			end
		end
	end
end

evento.OnServerEvent:Connect(function(jogador: Player, pedido: any)
	if typeof(pedido) ~= "Vector3" or pedido ~= pedido or pedido.Magnitude > 1e5 then
		return
	end
	local agora = os.clock()
	local boneco = jogador.Character
	local hum = boneco and boneco:FindFirstChildOfClass("Humanoid")
	local raiz = boneco and boneco:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not boneco or not hum or not raiz or hum.Health <= 0 or agora < (pronto[jogador] or 0) then
		return
	end
	local plano = (pedido - raiz.Position) * Vector3.new(1, 0, 1)
	local dir = if plano.Magnitude > 1 then plano.Unit else (raiz.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local dist = math.clamp(plano.Magnitude, Config.DistanciaMin, Config.DistanciaMax)
	local p = raiz.Position + dir * dist
	local alvo = chao(Vector3.new(p.X, math.clamp(pedido.Y, raiz.Position.Y - 100, raiz.Position.Y + 100), p.Z), { boneco })
		or Vector3.new(p.X, raiz.Position.Y - 3, p.Z)

	pronto[jogador] = agora + Config.Recarga
	raiz.CFrame = CFrame.lookAt(raiz.Position, raiz.Position + dir)
	local campo: ForceField? = nil
	if Config.PrenderConjurador then
		raiz.Anchored = true
		campo = Instance.new("ForceField")
		;(campo :: ForceField).Visible = false
		;(campo :: ForceField).Parent = boneco
	end
	evento:FireAllClients(jogador, raiz.CFrame, alvo, workspace:GetServerTimeNow())
	task.delay(Config.Tempo.Impacto, causarDano, jogador, alvo)
	task.delay(Config.Tempo.Volta, function()
		if campo then
			campo:Destroy()
			if raiz.Parent then
				raiz.Anchored = false
			end
		end
	end)
end)

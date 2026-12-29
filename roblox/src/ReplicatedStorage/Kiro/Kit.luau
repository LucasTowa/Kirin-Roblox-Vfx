--!strict
-- Lê o modelo importado e descobre sozinho a escala e a orientação dele,
-- então tanto faz a unidade ou o "World Forward" usados no 3D Importer.
local Kit = {}

-- posições de referência no arquivo do Blender (frente = -Z, cima = +Y)
local CABECA = Vector3.new(0, 0.4918, -2.0000)
local DIST_CAUDA = 47.0026

export type Molde = { peca: MeshPart, pos: Vector3, rot: CFrame, tam: Vector3 }
Kit.Nomes = {
	"Cabeca_Pele", "Cabeca_Veias", "Cabeca_Crina", "Cabeca_Crina2", "Cabeca_Mechas", "Olhos", "Olhos_Miolo", "Olhos_Sulco", "Nucleo", "Dentes", "Boca", "Bigodes", "Chifres", "Chifres_Veias",
	"Mandibula_Pele", "Mandibula_Dentes", "Mandibula_Barba", "Mandibula_Lingua",
	"Segmento_Pele", "Segmento_Escamas", "Segmento_Ventre", "Segmento_Crina", "Segmento_Veias",
	"Cauda_Pele", "Cauda_Crina", "Cauda_Mechas",
	"VFX_Explosao", "VFX_Anel", "VFX_Espiral", "VFX_Rachadura", "VFX_Cratera", "VFX_Rocha", "VFX_Nuvem",
}

local function achar(modelo: Instance, nome: string): MeshPart
	local x = modelo:FindFirstChild(nome, true)
	if x and not x:IsA("MeshPart") then
		x = x:FindFirstChildWhichIsA("MeshPart", true)
	end
	if not x then
		error(`[Kiro] Falta a peça "{nome}" em {modelo.Name}. Reimporte Kiro_Kit.glb SEM "Import as Single Mesh".`, 0)
	end
	return x :: MeshPart
end

function Kit.carregar(modelo: Instance): { [string]: Molde }
	local cab, cauda = achar(modelo, "Cabeca_Pele"), achar(modelo, "Cauda_Pele")
	local chifres = achar(modelo, "Chifres")
	local eixo = cab.CFrame.Position - cauda.CFrame.Position
	local frente = eixo.Unit
	local cima = chifres.CFrame.Position - cab.CFrame.Position
	cima = (cima - frente * cima:Dot(frente)).Unit
	local k = DIST_CAUDA / eixo.Magnitude
	local base = CFrame.lookAt(cab.CFrame.Position, cab.CFrame.Position + frente, cima)

	local moldes = {}
	for _, nome in Kit.Nomes do
		local orig = achar(modelo, nome)
		local rel = base:ToObjectSpace(orig.CFrame)
		local p = orig:Clone()
		for _, f in p:GetChildren() do
			f:Destroy()
		end
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.CastShadow = false
		moldes[nome] = { peca = p, pos = CABECA + rel.Position * k, rot = rel.Rotation, tam = orig.Size * k }
	end
	return moldes
end

-- tamanho da peça para uma escala (número ou Vector3 nos eixos da criatura)
function Kit.tamanho(m: Molde, escala: any): Vector3
	if type(escala) == "number" then
		return m.tam * math.max(escala, 0.002)
	end
	local e = m.rot:VectorToObjectSpace(escala)
	return Vector3.new(
		m.tam.X * math.max(math.abs(e.X), 0.002),
		m.tam.Y * math.max(math.abs(e.Y), 0.002),
		m.tam.Z * math.max(math.abs(e.Z), 0.002)
	)
end

return Kit

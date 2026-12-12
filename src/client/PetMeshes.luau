-- Mallas de las mascotas, hechas con el generador de modelos 3D de Roblox (Studio, 12/12/2026). Por cada mascota,
-- sus piezas: la malla y su textura, el tamaño original de la malla (meshSize), el que tiene en la mascota (size) y
-- dónde va (cf), con la mascota centrada, de 2.3 studs en su medida mayor y mirando hacia -Z. PetLooks las monta
-- (Part + SpecialMesh) y anima las piezas sueltas (alas, colas, aletas, capa, corona). `bolita` es la de la Bolita
-- Real: blanca, para teñirla. La bola de la Bolita Real salió con la cara buena mirando a +Z y dos ojos sueltos
-- delante: su textura es la original sin esos ojos (assets: textura retocada el 12/12) y su receta la gira.

local V = Vector3.new

return {
	pet_chick = { parts = { -- 1.89 × 2.30 × 1.91
		{ name = "body", mesh = "rbxassetid://100192717643872", tex = "rbxassetid://115934341555616", meshSize = V(1.895, 2.3, 1.909), size = V(1.895, 2.3, 1.909), cf = CFrame.new(0, 0, 0) },
	} },
	pet_mouse = { parts = { -- 2.18 × 2.30 × 1.31
		{ name = "body", mesh = "rbxassetid://98310574807014", tex = "rbxassetid://114196436582086", meshSize = V(2.178, 2.3, 1.307), size = V(2.178, 2.3, 1.307), cf = CFrame.new(0, 0, 0) },
	} },
	pet_fish = { parts = { -- 1.70 × 1.97 × 2.30
		{ name = "body", mesh = "rbxassetid://76418243302969", tex = "rbxassetid://109814670705685", meshSize = V(1.703, 1.965, 2.3), size = V(1.703, 1.965, 2.3), cf = CFrame.new(0, 0, 0) },
	} },
	pet_kitten = { parts = { -- 1.62 × 2.30 × 1.58
		{ name = "body", mesh = "rbxassetid://90887139120012", tex = "rbxassetid://76420141977816", meshSize = V(1.617, 2.3, 1.582), size = V(1.617, 2.3, 1.582), cf = CFrame.new(0, 0, 0) },
	} },
	pet_puppy = { parts = { -- 2.16 × 2.30 × 2.00
		{ name = "body", mesh = "rbxassetid://84159881228246", tex = "rbxassetid://140618441605356", meshSize = V(2.163, 2.3, 2.002), size = V(2.163, 2.3, 2.002), cf = CFrame.new(0, 0, 0) },
	} },
	pet_bunny = { parts = { -- 1.37 × 2.30 × 1.32
		{ name = "body", mesh = "rbxassetid://115610061253170", tex = "rbxassetid://74020880144155", meshSize = V(1.372, 2.3, 1.318), size = V(1.372, 2.3, 1.318), cf = CFrame.new(0, 0, 0) },
	} },
	pet_panda = { parts = { -- 2.03 × 2.30 × 1.81
		{ name = "body", mesh = "rbxassetid://81805628722048", tex = "rbxassetid://76051104109843", meshSize = V(2.027, 2.3, 1.808), size = V(2.027, 2.3, 1.808), cf = CFrame.new(0, 0, 0) },
	} },
	pet_owl = { parts = { -- 1.98 × 2.30 × 1.70
		{ name = "body", mesh = "rbxassetid://93968835303286", tex = "rbxassetid://71223897375238", meshSize = V(1.985, 2.3, 1.703), size = V(1.985, 2.3, 1.703), cf = CFrame.new(0, 0, 0) },
	} },
	pet_bee = { parts = { -- 2.28 × 2.30 × 1.55
		{ name = "body", mesh = "rbxassetid://127659959427794", tex = "rbxassetid://80851225169880", meshSize = V(2.28, 2.3, 1.554), size = V(2.28, 2.3, 1.554), cf = CFrame.new(0, 0, 0) },
	} },
	pet_octopus = { parts = { -- 2.30 × 1.73 × 2.30
		{ name = "body", mesh = "rbxassetid://110451918445721", tex = "rbxassetid://82351064599608", meshSize = V(2.296, 1.733, 2.3), size = V(2.296, 1.733, 2.3), cf = CFrame.new(0, 0, 0) },
	} },
	pet_penguin = { parts = { -- 1.82 × 2.30 × 1.81
		{ name = "body", mesh = "rbxassetid://72373904858771", tex = "rbxassetid://125820075838888", meshSize = V(1.823, 2.3, 1.812), size = V(1.823, 2.3, 1.812), cf = CFrame.new(0, 0, 0) },
	} },
	pet_dragon = { parts = { -- 2.30 × 2.13 × 1.52
		{ name = "body", mesh = "rbxassetid://96536193251261", tex = "rbxassetid://134416524983544", meshSize = V(1.232, 2.132, 1.267), size = V(1.231, 2.132, 1.267), cf = CFrame.new(0.008, 0, -0.126) },
		{ name = "left wing", mesh = "rbxassetid://137827357459103", tex = "rbxassetid://132873244999018", meshSize = V(0.987, 0.811, 0.354), size = V(0.987, 0.811, 0.354), cf = CFrame.new(-0.657, 0.046, -0.025) },
		{ name = "right wing", mesh = "rbxassetid://127506971280453", tex = "rbxassetid://83366451482117", meshSize = V(0.975, 0.814, 0.352), size = V(0.975, 0.814, 0.352), cf = CFrame.new(0.663, 0.045, -0.021) },
		{ name = "tail", mesh = "rbxassetid://121856135617442", tex = "rbxassetid://120762716296653", meshSize = V(1.273, 0.842, 0.776), size = V(1.273, 0.842, 0.776), cf = CFrame.new(-0.391, -0.594, 0.372) },
	} },
	pet_unicorn = { parts = { -- 0.86 × 2.25 × 2.30
		{ name = "body", mesh = "rbxassetid://108867850469005", tex = "rbxassetid://77303690277003", meshSize = V(0.862, 2.25, 1.519), size = V(0.862, 2.25, 1.519), cf = CFrame.new(0, 0, -0.391) },
		{ name = "left wing", mesh = "rbxassetid://93728281783279", tex = "rbxassetid://130579274156781", meshSize = V(0.383, 0.682, 0.651), size = V(0.383, 0.682, 0.651), cf = CFrame.new(-0.213, 0.229, 0.052) },
		{ name = "right wing", mesh = "rbxassetid://84140649596242", tex = "rbxassetid://75589754635537", meshSize = V(0.38, 0.688, 0.649), size = V(0.38, 0.688, 0.649), cf = CFrame.new(0.213, 0.228, 0.052) },
		{ name = "tail", mesh = "rbxassetid://86839220053599", tex = "rbxassetid://104259192349450", meshSize = V(0.31, 1.222, 1.053), size = V(0.31, 1.222, 1.053), cf = CFrame.new(0, -0.349, 0.623) },
	} },
	pet_phoenix = { parts = { -- 2.30 × 2.00 × 1.06
		{ name = "body", mesh = "rbxassetid://90401947437608", tex = "rbxassetid://82897149916141", meshSize = V(0.576, 1.743, 0.779), size = V(0.576, 1.743, 0.779), cf = CFrame.new(0.002, -0.045, -0.142) },
		{ name = "left wing", mesh = "rbxassetid://77949533519854", tex = "rbxassetid://91532482555317", meshSize = V(1.048, 1.326, 0.474), size = V(1.048, 1.326, 0.474), cf = CFrame.new(-0.626, 0.338, 0.115) },
		{ name = "right wing", mesh = "rbxassetid://71692606943386", tex = "rbxassetid://122022738374081", meshSize = V(1.049, 1.321, 0.474), size = V(1.049, 1.321, 0.474), cf = CFrame.new(0.625, 0.338, 0.115) },
		{ name = "tail plumes", mesh = "rbxassetid://112863285536441", tex = "rbxassetid://139617417065346", meshSize = V(1.143, 0.816, 0.537), size = V(1.143, 0.816, 0.537), cf = CFrame.new(-0.415, -0.593, 0.263) },
	} },
	pet_fox = { parts = { -- 2.15 × 2.30 × 1.61
		{ name = "body", mesh = "rbxassetid://111684891088159", tex = "rbxassetid://84989126344760", meshSize = V(1.884, 2.298, 1.273), size = V(1.884, 2.298, 1.273), cf = CFrame.new(0.131, 0.001, -0.17) },
		{ name = "tail", mesh = "rbxassetid://135151398979475", tex = "rbxassetid://122086322877529", meshSize = V(1.044, 1.161, 1.145), size = V(1.044, 1.161, 1.145), cf = CFrame.new(-0.551, -0.57, 0.234) },
	} },
	pet_ball = { parts = { -- 2.30 × 2.17 × 1.78
		{ name = "ball", mesh = "rbxassetid://77472493211489", tex = "rbxassetid://70718098076506", meshSize = V(2.3, 1.863, 1.78), size = V(2.3, 1.863, 1.78), cf = CFrame.new(0, -0.154, 0) },
		{ name = "crown", mesh = "rbxassetid://111533143396120", tex = "rbxassetid://119167063410243", meshSize = V(1.045, 0.525, 1.04), size = V(1.045, 0.525, 1.04), cf = CFrame.new(-0.001, 0.823, 0.003) },
	} },
	pet_whale = { parts = { -- 2.22 × 1.61 × 2.30
		{ name = "body", mesh = "rbxassetid://117961546419025", tex = "rbxassetid://113941917840650", meshSize = V(1.369, 1.611, 2.212), size = V(1.369, 1.611, 2.212), cf = CFrame.new(0, 0, -0.044) },
		{ name = "left fin", mesh = "rbxassetid://88597877328269", tex = "rbxassetid://119732156333107", meshSize = V(0.59, 0.465, 0.335), size = V(0.59, 0.465, 0.335), cf = CFrame.new(-0.814, -0.45, -0.377) },
		{ name = "right fin", mesh = "rbxassetid://86963075677960", tex = "rbxassetid://126334751925489", meshSize = V(0.59, 0.464, 0.335), size = V(0.59, 0.464, 0.335), cf = CFrame.new(0.815, -0.448, -0.378) },
		{ name = "tail", mesh = "rbxassetid://127525679681059", tex = "rbxassetid://132864276183257", meshSize = V(1.085, 0.403, 0.374), size = V(1.085, 0.403, 0.374), cf = CFrame.new(-0.002, 0.435, 0.963) },
	} },
	pet_lion = { parts = { -- 1.74 × 2.30 × 1.38
		{ name = "body", mesh = "rbxassetid://93191961834209", tex = "rbxassetid://96433234421489", meshSize = V(1.634, 2.115, 1.348), size = V(1.634, 2.115, 1.348), cf = CFrame.new(0.053, -0.086, -0.018) },
		{ name = "crown", mesh = "rbxassetid://130381847896791", tex = "rbxassetid://135663248952029", meshSize = V(0.461, 0.447, 0.566), size = V(0.461, 0.447, 0.566), cf = CFrame.new(0.056, 0.926, 0.408) },
		{ name = "cape", mesh = "rbxassetid://124773042714274", tex = "rbxassetid://100528556527797", meshSize = V(1.512, 0.887, 1.142), size = V(1.512, 0.887, 1.142), cf = CFrame.new(0.036, -0.707, 0.027) },
		{ name = "tail", mesh = "rbxassetid://112427773767309", tex = "rbxassetid://129651742141677", meshSize = V(0.365, 0.406, 0.192), size = V(0.365, 0.406, 0.192), cf = CFrame.new(-0.688, -0.879, 0.062) },
	} },
	pet_griffin = { parts = { -- 1.80 × 2.30 × 1.85 (rehecho el 12/12: el primero no tenía patas de atrás)
		{ name = "body", mesh = "rbxassetid://111573109447422", tex = "rbxassetid://97593227847882", meshSize = V(1.8, 2.3, 1.852), size = V(1.8, 2.3, 1.852), cf = CFrame.new(0.001, 0, 0) },
		{ name = "left wing", mesh = "rbxassetid://122038276801116", tex = "rbxassetid://124764649278626", meshSize = V(0.551, 0.528, 0.423), size = V(0.551, 0.528, 0.423), cf = CFrame.new(-0.626, -0.214, 0.084) },
		{ name = "right wing", mesh = "rbxassetid://132155597419787", tex = "rbxassetid://94802454560616", meshSize = V(0.547, 0.529, 0.424), size = V(0.547, 0.529, 0.424), cf = CFrame.new(0.624, -0.213, 0.084) },
		{ name = "tail", mesh = "rbxassetid://100296536217195", tex = "rbxassetid://85188096704081", meshSize = V(0.388, 0.334, 0.395), size = V(0.388, 0.334, 0.395), cf = CFrame.new(-0.467, -0.512, 0.635) },
	} },
	bolita = { parts = { -- 0.42 × 0.39 × 0.42
		{ name = "body", mesh = "rbxassetid://110490557045858", tex = "rbxassetid://117285385252920", meshSize = V(1, 0.934, 1), size = V(0.42, 0.392, 0.42), cf = CFrame.new(0, 0, 0) },
	} },
}

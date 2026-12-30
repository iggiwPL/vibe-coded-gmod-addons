-- Shell glancing off armour: sparks along its new path. The normal is the direction it flies on.

local FLASH_COLOR = Color(255, 210, 140)

--- Started by ENT:StartPath of the shell.
function EFFECT:Init(data)
	local pos, direction = data:GetOrigin(), data:GetNormal()

	KV128.EmitGlow(pos, 150, 0.09, FLASH_COLOR)
	KV128.EmitMuzzleFlash(pos + direction * 10, 20, 34, direction * 300, 0.08, 60)
	KV128.EmitSparkShower(pos, direction, 0.35, 55, 1500)
	KV128.EmitLight(0, pos, FLASH_COLOR, 4, 450, 0.12)

	for _ = 1, 5 do
		KV128.EmitSmoke(pos, 8, 40, 130, 1.2, direction * math.Rand(40, 300), 100)
	end
end

--- Everything is made of particles, so the effect itself is done after Init.
function EFFECT:Think()
	return false
end

function EFFECT:Render() end

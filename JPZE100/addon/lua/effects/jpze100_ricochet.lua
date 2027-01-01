-- Shell glancing off armour: sparks along its new path. The normal is the direction it flies on.

local FLASH_COLOR = Color(255, 210, 140)

--- Started by ENT:StartPath of the shell.
function EFFECT:Init(data)
	local pos, direction = data:GetOrigin(), data:GetNormal()

	JPZE100.EmitGlow(pos, 210, 0.1, FLASH_COLOR)
	JPZE100.EmitMuzzleFlash(pos + direction * 12, 27, 46, direction * 350, 0.09, 80)
	JPZE100.EmitSparkShower(pos, direction, 0.35, 75, 1700)
	JPZE100.EmitLight(0, pos, FLASH_COLOR, 4, 620, 0.13)

	for _ = 1, 7 do
		JPZE100.EmitSmoke(pos, 11, 55, 130, 1.4, direction * math.Rand(40, 300), 100)
	end
end

--- Everything is made of particles, so the effect itself is done after Init.
function EFFECT:Think()
	return false
end

function EFFECT:Render() end

-- Moves people out of solid parts of the tank. Used by the turret cage and for running over NPCs.

local PUSH_STEP, MAX_PUSH = 2, 48 -- somebody is moved this far at a time, and at most
-- Small lifts help on uneven ground.
local PUSH_LIFTS = { 0, 2, 8 }

--- What stops a player or an NPC.
local function getMask(ent)
	return ent:IsPlayer() and MASK_PLAYERSOLID or MASK_NPCSOLID
end

--- Whether a player or an NPC standing at a position would touch a solid entity.
function KV128.IsTouching(solid, ent, pos)
	return util.TraceHull({
		start = pos, endpos = pos, mins = ent:OBBMins(), maxs = ent:OBBMaxs(),
		filter = function(other) return other == solid end,
		ignoreworld = true, mask = getMask(ent),
	}).StartSolid
end

--- World direction of the shortest way out of a box given in the local space of the solid entity.
function KV128.GetWayOut(solid, mins, maxs, pos)
	local offset = solid:WorldToLocal(pos)
	local ways = {
		{ Depth = maxs.y - offset.y, Direction = solid:GetRight() * -1 },
		{ Depth = offset.y - mins.y, Direction = solid:GetRight() },
		{ Depth = offset.x - mins.x, Direction = solid:GetForward() * -1 },
		{ Depth = maxs.x - offset.x, Direction = solid:GetForward() },
		{ Depth = maxs.z - offset.z, Direction = solid:GetUp() },
	}
	table.SortByMember(ways, "Depth", true)

	return ways[1].Direction
end

--- Moves a player or an NPC aside. Does nothing when there is no room. A lead, a vector, makes the way
-- long enough for a solid entity that moves on by that much.
function KV128.PushOut(solid, ent, direction, lead)
	local pos = ent:GetPos()
	lead = lead or vector_origin

	for distance = PUSH_STEP, MAX_PUSH, PUSH_STEP do
		for _, lift in ipairs(PUSH_LIFTS) do
			local target = pos + direction * distance + Vector(0, 0, lift)

			if not KV128.IsTouching(solid, ent, target - lead) then
				local space = util.TraceHull({
					start = target, endpos = target, mins = ent:OBBMins(), maxs = ent:OBBMaxs(),
					filter = ent, mask = getMask(ent),
				})
				if not space.StartSolid then ent:SetPos(target) return end
			end
		end
	end
end

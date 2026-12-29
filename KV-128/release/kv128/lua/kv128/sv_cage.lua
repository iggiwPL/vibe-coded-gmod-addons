-- Gives a tank or its wreck the solid cage around the turret.

--- The owner needs GetTurretYaw(). The cage follows it and disappears together with it.
function KV128.AttachCage(owner)
	local cage = ents.Create(KV128.CageClass)
	cage:SetPos(owner:LocalToWorld(KV128.Geometry.Pivots.turret))
	cage:SetAngles(owner:LocalToWorldAngles(Angle(0, owner:GetTurretYaw(), 0)))
	cage:SetParent(owner)
	cage:Spawn()

	-- Copies of the tank create their own cage.
	cage.DoNotDuplicate = true
	owner:DeleteOnRemove(cage)
end

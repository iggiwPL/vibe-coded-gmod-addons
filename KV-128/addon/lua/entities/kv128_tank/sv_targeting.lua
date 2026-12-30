-- Lets NPCs notice and attack the crew. They fight the players inside, not the tank, so friends of a player
-- hold their fire and settings like notarget keep working.

--- Lets NPCs look through the hull while somebody is inside, because it would hide the crew from them.
-- Called when somebody enters, or with the player who is just leaving.
function ENT:UpdateVisibility(leaving)
	for index in ipairs(self.Seats) do
		local ply = self:GetCrewMember(index)

		if ply and ply ~= leaving then
			self:AddEFlags(EFL_DONTBLOCKLOS)
			return
		end
	end

	self:RemoveEFlags(EFL_DONTBLOCKLOS)
end

--- Copies HullHealth, which decides about the tank, to the health of the engine. Soldiers only shoot at
-- something in front of their enemy, here the hull, if it has health and so can be destroyed.
function ENT:UpdateEngineHealth()
	self:SetMaxHealth(self:GetMaxHullHealth())
	self:SetHealth(self:GetHullHealth())
end

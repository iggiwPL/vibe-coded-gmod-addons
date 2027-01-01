-- Material proxy that moves the track texture. It runs once per drawn tank, so tanks do not affect each other.
-- Used by materials/models/jpze100/jpze100_track_l.vmt and jpze100_track_r.vmt; "side" is set there.
-- The travel of each track is computed in cl_animation.lua of the tank.

local TILE_LENGTH = JPZE100.Geometry.TrackTileLength

matproxy.Add({
	name = "JPZE100Track",

	init = function(self, _, values)
		self.TravelKey = values.side == "l" and "TrackTravelL" or "TrackTravelR"
		self.Transform = Matrix()
		self.Offset = Vector()
	end,

	bind = function(self, material, ent)
		if not IsValid(ent) then return end

		-- Wrecks and props with this model have no travel, so their tracks stand still.
		self.Offset.y = (ent[self.TravelKey] or 0) / TILE_LENGTH % 1
		self.Transform:SetTranslation(self.Offset)
		material:SetMatrix("$basetexturetransform", self.Transform)
		material:SetMatrix("$bumptransform", self.Transform)
	end,
})

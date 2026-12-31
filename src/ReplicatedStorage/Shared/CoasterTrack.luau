--!strict
-- CoasterTrack.luau
-- Curva 3D compartilhada entre servidor (AttractionBuilder) e cliente (ClientAnimations)
-- Traçado em superelipse que percorre todo o perímetro do parque (140 x 160).

local CoasterTrack = {}

CoasterTrack.Segments = 72
CoasterTrack.Rx = 64
CoasterTrack.Rz = 72
CoasterTrack.Exponent = 0.62
CoasterTrack.StationT = 1.38 * math.pi

function CoasterTrack.sample(t: number): Vector3
	local c = math.cos(t)
	local s = math.sin(t)
	local x = (if c >= 0 then 1 else -1) * (math.abs(c) ^ CoasterTrack.Exponent) * CoasterTrack.Rx
	local z = (if s >= 0 then 1 else -1) * (math.abs(s) ^ CoasterTrack.Exponent) * CoasterTrack.Rz

	local dStation = math.atan2(math.sin(t - CoasterTrack.StationT), math.cos(t - CoasterTrack.StationT))
	local stationDip = math.exp(-(dStation * dStation) / 0.12)

	local dGate = math.atan2(math.sin(t - math.pi * 0.5), math.cos(t - math.pi * 0.5))
	local gateLift = math.exp(-(dGate * dGate) / 0.25)

	local hills = 19.5 + 8.5 * math.sin(t * 2 + 0.5) + 4.5 * math.cos(t * 3) + 9.5 * gateLift
	local y = hills * (1 - stationDip) + 5.0 * stationDip

	return Vector3.new(x, y, z)
end

function CoasterTrack.getStationLocalPos(): Vector3
	return CoasterTrack.sample(CoasterTrack.StationT)
end

return CoasterTrack

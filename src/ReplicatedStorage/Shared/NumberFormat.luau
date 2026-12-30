--!strict
-- NumberFormat.luau
-- Formata valores numéricos grandes para exibição amigável (ex: $1.5K, $2.3M)

local NumberFormat = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi" }

function NumberFormat.formatCash(amount: number): string
	if amount < 0 then
		return "-" .. NumberFormat.formatCash(-amount)
	end
	if amount < 1000 then
		return "$" .. tostring(math.floor(amount))
	end

	local tier = 1
	local scaled = amount
	while scaled >= 1000 and tier < #SUFFIXES do
		scaled /= 1000
		tier += 1
	end

	if scaled >= 100 then
		return string.format("$%.0f%s", scaled, SUFFIXES[tier])
	elseif scaled >= 10 then
		return string.format("$%.1f%s", scaled, SUFFIXES[tier])
	else
		return string.format("$%.2f%s", scaled, SUFFIXES[tier])
	end
end

return NumberFormat

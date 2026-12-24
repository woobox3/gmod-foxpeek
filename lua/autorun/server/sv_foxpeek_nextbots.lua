if CLIENT then return end

local NET_MESSAGE = "foxpeek_nextbot_settings"
local SWEP_NET_MESSAGE = "foxpeek_swep_settings"
local MODEL_SCALE_NET_MESSAGE = "foxpeek_model_scale"
local ACTIVITY_NET_MESSAGE = "foxpeek_server_activity"
local MAX_LISTED_NEXTBOTS = 255
local MAX_LISTED_SWEP_CLASSES = 255
local MAX_LISTED_MODEL_ENTITIES = 255
local MAX_ACTIVITY_ADDONS = 255
local MAX_ACTIVITY_ENTITIES = 200
local MAX_ACTIVITY_SOUNDS = 100
local overrides = setmetatable({}, { __mode = "k" })
local swepOverrides = {}
local swepOriginals = setmetatable({}, { __mode = "k" })
local modelScaleOriginals = setmetatable({}, { __mode = "k" })
local spawnedEntities = setmetatable({}, { __mode = "k" })
local soundEvents = {}
local droppedSoundEvents = 0
local mapEntitiesInitialized = false

util.AddNetworkString(NET_MESSAGE)
util.AddNetworkString(SWEP_NET_MESSAGE)
util.AddNetworkString(MODEL_SCALE_NET_MESSAGE)
util.AddNetworkString(ACTIVITY_NET_MESSAGE)

hook.Add("InitPostEntity", "Foxpeek.ActivityReady", function()
	mapEntitiesInitialized = true
end)

hook.Add("OnEntityCreated", "Foxpeek.ActivityEntities", function(entity)
	if mapEntitiesInitialized then
		spawnedEntities[entity] = true
	end
end)

hook.Add("EntityRemoved", "Foxpeek.ActivityEntities", function(entity)
	spawnedEntities[entity] = nil
end)

hook.Add("EntityEmitSound", "Foxpeek.ActivitySounds", function(soundData)
	local name = soundData.SoundName
	if not isstring(name) or name == "" then return end

	local source = soundData.Entity
	local sourceIndex = IsValid(source) and source:EntIndex() or 0
	local sourceClass = IsValid(source) and source:GetClass() or ""
	soundEvents[#soundEvents + 1] = {
		name = string.sub(name, 1, 192),
		sourceIndex = sourceIndex,
		sourceClass = string.sub(sourceClass, 1, 64),
		time = CurTime()
	}
	if #soundEvents > MAX_ACTIVITY_SOUNDS then
		table.remove(soundEvents, 1)
		droppedSoundEvents = droppedSoundEvents + 1
	end
end)

local function GetActivityEntityKind(entity, class)
	if entity:IsNextBot() then return "NextBot" end
	if entity:IsNPC() then return "NPC" end
	if entity:IsWeapon() then return "Weapon" end
	if entity:IsVehicle() then return "Vehicle" end
	if string.sub(class, 1, 5) == "prop_" then return "Prop" end
	return "Entity"
end

local function SendActivityAddons(player)
	local addons = {}
	for _, addon in ipairs(engine.GetAddons()) do
		if addon.mounted then
			local title = tostring(addon.title or addon.wsid or "Unknown addon")
			addons[#addons + 1] = {
				title = title,
				id = tostring(addon.wsid or addon.contentid or "")
			}
		end
	end
	table.sort(addons, function(left, right)
		return string.lower(left.title) < string.lower(right.title)
	end)

	local count = math.min(#addons, MAX_ACTIVITY_ADDONS)
	net.Start(ACTIVITY_NET_MESSAGE)
	net.WriteUInt(1, 2)
	net.WriteUInt(count, 8)
	net.WriteBool(#addons > count)
	for index = 1, count do
		local addon = addons[index]
		net.WriteString(string.sub(addon.title, 1, 128))
		net.WriteString(string.sub(addon.id, 1, 20))
	end
	net.Send(player)
end

local function SendActivityEntities(player)
	local entities = {}
	for entity in pairs(spawnedEntities) do
		if IsValid(entity) and not entity:IsWorld() and not entity:IsPlayer() then
			entities[#entities + 1] = entity
		end
	end
	table.sort(entities, function(left, right)
		return left:EntIndex() < right:EntIndex()
	end)

	local count = math.min(#entities, MAX_ACTIVITY_ENTITIES)
	net.Start(ACTIVITY_NET_MESSAGE)
	net.WriteUInt(2, 2)
	net.WriteUInt(count, 8)
	net.WriteBool(#entities > count)
	for index = 1, count do
		local entity = entities[index]
		local class = entity:GetClass() or "unknown"
		net.WriteUInt(entity:EntIndex(), 16)
		net.WriteString(GetActivityEntityKind(entity, class))
		net.WriteString(string.sub(class, 1, 64))
		net.WriteString(string.sub(entity:GetModel() or "", 1, 128))
	end
	net.Send(player)
end

local function SendActivitySounds(player)
	local count = #soundEvents
	net.Start(ACTIVITY_NET_MESSAGE)
	net.WriteUInt(3, 2)
	net.WriteUInt(count, 8)
	net.WriteBool(droppedSoundEvents > 0)
	for index = count, 1, -1 do
		local event = soundEvents[index]
		net.WriteString(event.name)
		net.WriteUInt(event.sourceIndex, 16)
		net.WriteString(event.sourceClass)
		net.WriteFloat(math.max(0, CurTime() - event.time))
	end
	net.Send(player)
end

net.Receive(ACTIVITY_NET_MESSAGE, function(_, player)
	if not IsValid(player) or net.ReadUInt(2) ~= 0 then return end
	SendActivityAddons(player)
	SendActivityEntities(player)
	SendActivitySounds(player)
end)

local function IsAuthorized(player)
	return IsValid(player) and (player:IsAdmin() or game.SinglePlayer())
end

local function SendStatus(player, success, message)
	net.Start(NET_MESSAGE)
	net.WriteUInt(4, 3)
	net.WriteBool(success)
	net.WriteString(message)
	net.Send(player)
end

local function GetDesiredSpeed(nextbot)
	local locomotion = nextbot.loco
	if locomotion and isfunction(locomotion.GetDesiredSpeed) then
		return locomotion:GetDesiredSpeed()
	end
	return 0
end

local function SendNextBotList(player)
	local nextbots = {}
	for _, entity in ipairs(ents.GetAll()) do
		if entity:IsNextBot() then
			nextbots[#nextbots + 1] = entity
		end
	end
	table.sort(nextbots, function(left, right)
		return left:EntIndex() < right:EntIndex()
	end)

	local truncated = #nextbots > MAX_LISTED_NEXTBOTS
	net.Start(NET_MESSAGE)
	net.WriteUInt(3, 3)
	net.WriteUInt(math.min(#nextbots, MAX_LISTED_NEXTBOTS), 8)
	net.WriteBool(truncated)
	for index = 1, math.min(#nextbots, MAX_LISTED_NEXTBOTS) do
		local entity = nextbots[index]
		local settings = entity.FoxpeekNextBotSettings
		net.WriteUInt(entity:EntIndex(), 16)
		net.WriteString(entity:GetClass())
		net.WriteString(entity:GetModel() or "")
		net.WriteFloat(settings and settings.speed or GetDesiredSpeed(entity))
		net.WriteFloat(settings and settings.hullScale or 1)
	end
	net.Send(player)
end

local function IsFiniteNumber(value)
	return isnumber(value) and value == value and value ~= math.huge and value ~= -math.huge
end

local function IsModelEntity(entity)
	return IsValid(entity) and not entity:IsWorld()
		and isfunction(entity.GetModel) and isfunction(entity.GetModelScale)
		and isfunction(entity.SetModelScale) and isstring(entity:GetModel())
		and entity:GetModel() ~= ""
end

local function SendModelScaleStatus(player, success, message)
	net.Start(MODEL_SCALE_NET_MESSAGE)
	net.WriteUInt(4, 3)
	net.WriteBool(success)
	net.WriteString(message)
	net.Send(player)
end

local function SendModelEntityList(player)
	local entities = {}
	for _, entity in ipairs(ents.GetAll()) do
		if IsModelEntity(entity) then
			entities[#entities + 1] = entity
		end
	end
	table.sort(entities, function(left, right)
		return left:EntIndex() < right:EntIndex()
	end)

	local count = math.min(#entities, MAX_LISTED_MODEL_ENTITIES)
	net.Start(MODEL_SCALE_NET_MESSAGE)
	net.WriteUInt(3, 3)
	net.WriteUInt(count, 8)
	net.WriteBool(#entities > count)
	for index = 1, count do
		local entity = entities[index]
		local class = entity:GetClass() or "unknown"
		local name = entity:IsPlayer() and entity:Nick() or class
		local scale = entity:GetModelScale()
		net.WriteUInt(entity:EntIndex(), 16)
		net.WriteString(class)
		net.WriteString(name)
		net.WriteString(entity:GetModel())
		net.WriteBool(entity:IsPlayer())
		net.WriteFloat(IsFiniteNumber(scale) and scale or 1)
	end
	net.Send(player)
end

net.Receive(MODEL_SCALE_NET_MESSAGE, function(_, player)
	if not IsValid(player) then return end

	local action = net.ReadUInt(3)
	if action == 0 then
		SendModelEntityList(player)
		return
	end
	if action ~= 1 and action ~= 2 then return end

	local entityIndex = net.ReadUInt(16)
	local scale
	if action == 1 then scale = net.ReadFloat() end

	local entity = Entity(entityIndex)
	if not IsModelEntity(entity) then
		SendModelScaleStatus(player, false, "That model entity is no longer available.")
		return
	end

	if action == 2 then
		local original = modelScaleOriginals[entity]
		if original == nil then
			SendModelScaleStatus(player, false, "This entity has no FoxPeek scale to reset.")
			return
		end
		entity:SetModelScale(original.scale, 0)
		local hasCollisionBounds = original.mins ~= nil and original.maxs ~= nil
		if hasCollisionBounds then
			entity:SetCollisionBounds(original.mins, original.maxs)
		end
		modelScaleOriginals[entity] = nil
		local message = hasCollisionBounds
			and ("Restored " .. entity:GetClass() .. "'s original model and collision bounds.")
			or ("Restored " .. entity:GetClass() .. "'s original model scale; its collision bounds are not adjustable.")
		SendModelScaleStatus(player, true, message)
		return
	end

	if not IsFiniteNumber(scale) or scale < 0.1 or scale > 5 then
		SendModelScaleStatus(player, false, "Model scale must be between 0.1 and 5.")
		return
	end

	local original = modelScaleOriginals[entity]
	if original == nil then
		local originalScale = entity:GetModelScale()
		if not IsFiniteNumber(originalScale) then originalScale = 1 end
		original = {
			scale = originalScale,
			referenceScale = originalScale > 0 and originalScale or 1
		}
		if isfunction(entity.GetCollisionBounds) and isfunction(entity.SetCollisionBounds) then
			local mins, maxs = entity:GetCollisionBounds()
			if isvector(mins) and isvector(maxs) then
				original.mins = mins
				original.maxs = maxs
			end
		end
		modelScaleOriginals[entity] = original
	end
	entity:SetModelScale(scale, 0)
	if original.mins and original.maxs then
		local relativeScale = scale / original.referenceScale
		entity:SetCollisionBounds(original.mins * relativeScale, original.maxs * relativeScale)
		SendModelScaleStatus(player, true, "Applied model and collision scale to " .. entity:GetClass() .. ".")
	else
		SendModelScaleStatus(player, true, "Applied model scale; this entity's collision bounds are not adjustable.")
	end
end)

local function GetSWEPStats(class)
	local definition = weapons.Get(class)
	local primary = definition and definition.Primary
	if not istable(primary) then return nil end

	local stats = {}
	if IsFiniteNumber(primary.Damage) then
		stats.damage = primary.Damage
	end
	if IsFiniteNumber(primary.Delay) and primary.Delay > 0 then
		local rpm = 60 / primary.Delay
		if IsFiniteNumber(rpm) and rpm >= 1 and rpm <= 6000 then
			stats.rpm = rpm
		end
	end
	if IsFiniteNumber(primary.Recoil) then
		stats.recoil = primary.Recoil
	end
	if IsFiniteNumber(primary.ClipSize) then
		stats.magazine = primary.ClipSize
	end
	if IsFiniteNumber(primary.ReloadTime) and primary.ReloadTime > 0 then
		stats.reload = primary.ReloadTime
	end

	if next(stats) == nil then return nil end
	return stats
end

local function WriteSWEPStats(stats)
	net.WriteBool(stats.damage ~= nil)
	if stats.damage ~= nil then net.WriteFloat(stats.damage) end
	net.WriteBool(stats.rpm ~= nil)
	if stats.rpm ~= nil then net.WriteFloat(stats.rpm) end
	net.WriteBool(stats.recoil ~= nil)
	if stats.recoil ~= nil then net.WriteFloat(stats.recoil) end
	net.WriteBool(stats.magazine ~= nil)
	if stats.magazine ~= nil then net.WriteInt(math.floor(stats.magazine), 16) end
	net.WriteBool(stats.reload ~= nil)
	if stats.reload ~= nil then net.WriteFloat(stats.reload) end
end

local function SendSWEPList(player)
	local sweps = {}
	for _, registered in ipairs(weapons.GetList()) do
		local class = registered.ClassName
		if isstring(class) and class ~= "weapon_base" and class ~= "weapon_base_gun" then
			local stats = GetSWEPStats(class)
			if stats then
				local definition = weapons.Get(class)
				local settings = swepOverrides[class]
				if settings then
					if settings.values.Damage ~= nil then stats.damage = settings.values.Damage end
					if settings.values.Delay ~= nil then stats.rpm = 60 / settings.values.Delay end
					if settings.values.Recoil ~= nil then stats.recoil = settings.values.Recoil end
					if settings.values.ClipSize ~= nil then stats.magazine = settings.values.ClipSize end
					if settings.values.ReloadTime ~= nil then stats.reload = settings.values.ReloadTime end
				end
				sweps[#sweps + 1] = {
					class = class,
					name = tostring(definition.PrintName or class),
					stats = stats
				}
			end
		end
	end
	table.sort(sweps, function(left, right)
		local leftName = string.lower(left.name)
		local rightName = string.lower(right.name)
		if leftName == rightName then return left.class < right.class end
		return leftName < rightName
	end)

	local truncated = #sweps > MAX_LISTED_SWEP_CLASSES
	net.Start(SWEP_NET_MESSAGE)
	net.WriteUInt(3, 3)
	net.WriteUInt(math.min(#sweps, MAX_LISTED_SWEP_CLASSES), 8)
	net.WriteBool(truncated)
	for index = 1, math.min(#sweps, MAX_LISTED_SWEP_CLASSES) do
		local swep = sweps[index]
		net.WriteString(swep.class)
		net.WriteString(swep.name)
		WriteSWEPStats(swep.stats)
	end
	net.Send(player)
end

local function ApplyToSWEP(weapon, class, settings)
	if not IsValid(weapon) or not weapon:IsWeapon() or weapon:GetClass() ~= class then return false end
	local weaponTable = weapon:GetTable()
	local primary = rawget(weaponTable, "Primary")
	local hadPrimary = istable(primary)
	if not hadPrimary then
		primary = weapon.Primary
	end
	if not istable(primary) then return false end

	local original = swepOriginals[weapon]
	if not original then
		original = {
			hadPrimary = hadPrimary,
			primary = hadPrimary and primary or nil,
			class = class
		}
		swepOriginals[weapon] = original
		primary = table.Copy(primary)
		rawset(weaponTable, "Primary", primary)
	end

	for field, value in pairs(settings.values) do
		primary[field] = value
	end
	return true
end

local function ResetSWEP(class)
	swepOverrides[class] = nil
	for weapon, original in pairs(swepOriginals) do
		if IsValid(weapon) and original.class == class then
			local weaponTable = weapon:GetTable()
			if original.hadPrimary then
				rawset(weaponTable, "Primary", original.primary)
			else
				rawset(weaponTable, "Primary", nil)
			end
			swepOriginals[weapon] = nil
		elseif not IsValid(weapon) then
			swepOriginals[weapon] = nil
		end
	end
end

local function SendSWEPStatus(player, success, message)
	net.Start(SWEP_NET_MESSAGE)
	net.WriteUInt(4, 3)
	net.WriteBool(success)
	net.WriteString(message)
	net.Send(player)
end

local function ApplySWEPSettings(class, damage, rpm, recoil, magazine, reload)
	local stats = GetSWEPStats(class)
	if not stats then return false, "This SWEP has no supported Primary fields." end
	if stats.damage and (not IsFiniteNumber(damage) or damage < 0 or damage > 1000)
		or stats.rpm and (not IsFiniteNumber(rpm) or rpm < 1 or rpm > 6000)
		or stats.recoil and (not IsFiniteNumber(recoil) or recoil < 0 or recoil > 100)
		or stats.magazine and (not isnumber(magazine) or magazine < -1 or magazine > 250)
		or stats.reload and (not IsFiniteNumber(reload) or reload < 0.1 or reload > 60) then
		return false, "One or more SWEP settings are outside the allowed range."
	end

	local values = {}
	if stats.damage then values.Damage = damage end
	if stats.rpm then values.Delay = 60 / rpm end
	if stats.recoil then values.Recoil = recoil end
	if stats.magazine then values.ClipSize = magazine end
	if stats.reload then values.ReloadTime = reload end
	if next(values) == nil then return false, "This SWEP has no supported Primary fields." end

	local settings = { values = values }
	swepOverrides[class] = settings
	local appliedCount = 0
	local failedCount = 0
	for _, entity in ipairs(ents.GetAll()) do
		if entity:IsWeapon() and entity:GetClass() == class then
			if ApplyToSWEP(entity, class, settings) then
				appliedCount = appliedCount + 1
			else
				failedCount = failedCount + 1
			end
		end
	end
	if failedCount > 0 then
		return false, "Settings were saved for future copies, but " .. failedCount .. " active copies could not be updated."
	end
	return true, "Updated " .. appliedCount .. " active copies; future copies of " .. class .. " will also use these settings."
end

net.Receive(SWEP_NET_MESSAGE, function(_, player)
	local action = net.ReadUInt(3)
	if not IsAuthorized(player) then
		SendSWEPStatus(player, false, "Only server admins can view or change SWEP settings.")
		return
	end

	if action == 0 then
		SendSWEPList(player)
		return
	end
	if action ~= 1 and action ~= 2 then return end

	local class = net.ReadString()
	local damage, rpm, recoil, magazine, reload
	if action == 1 then
		damage = net.ReadFloat()
		rpm = net.ReadFloat()
		recoil = net.ReadFloat()
		magazine = net.ReadInt(16)
		reload = net.ReadFloat()
	end

	if #class > 128 or not weapons.GetStored(class) or not GetSWEPStats(class) then
		SendSWEPStatus(player, false, "That SWEP is no longer available or has no supported settings.")
		return
	end
	if action == 2 then
		ResetSWEP(class)
		SendSWEPStatus(player, true, "Reset " .. class .. " to its original settings.")
		return
	end

	local success, message = ApplySWEPSettings(class, damage, rpm, recoil, magazine, reload)
	SendSWEPStatus(player, success, message)
end)

hook.Add("OnEntityCreated", "Foxpeek.SWEPSettings", function(entity)
	if next(swepOverrides) == nil then return end
	timer.Simple(0.1, function()
		if not IsValid(entity) or not entity:IsWeapon() then return end
		local class = entity:GetClass()
		local settings = swepOverrides[class]
		if settings then ApplyToSWEP(entity, class, settings) end
	end)
end)

local function ApplySettings(nextbot, speed, hullScale)
	local locomotion = nextbot.loco
	if not locomotion or not isfunction(locomotion.SetDesiredSpeed) then
		return false, "This NextBot does not expose a compatible locomotor."
	end
	if not isfunction(nextbot.GetCollisionBounds) or not isfunction(nextbot.SetCollisionBounds) then
		return false, "This NextBot does not expose collision bounds."
	end

	if not nextbot.FoxpeekOriginalCollisionBounds then
		local mins, maxs = nextbot:GetCollisionBounds()
		nextbot.FoxpeekOriginalCollisionBounds = { mins = mins, maxs = maxs }
	end
	local bounds = nextbot.FoxpeekOriginalCollisionBounds
	nextbot:SetCollisionBounds(bounds.mins * hullScale, bounds.maxs * hullScale)
	locomotion:SetDesiredSpeed(speed)

	local settings = { speed = speed, hullScale = hullScale }
	nextbot.FoxpeekNextBotSettings = settings
	overrides[nextbot] = settings
	return true
end

local function ResetSettings(nextbot)
	local bounds = nextbot.FoxpeekOriginalCollisionBounds
	if bounds and isfunction(nextbot.SetCollisionBounds) then
		nextbot:SetCollisionBounds(bounds.mins, bounds.maxs)
	end
	nextbot.FoxpeekOriginalCollisionBounds = nil
	nextbot.FoxpeekNextBotSettings = nil
	overrides[nextbot] = nil
end

net.Receive(NET_MESSAGE, function(_, player)
	local action = net.ReadUInt(3)
	if not IsAuthorized(player) then
		SendStatus(player, false, "Only server admins can view or change NextBot settings.")
		return
	end

	if action == 0 then
		SendNextBotList(player)
		return
	end

	if action ~= 1 and action ~= 2 then return end
	local entityIndex = net.ReadUInt(16)
	local nextbot = Entity(entityIndex)
	if not IsValid(nextbot) or not nextbot:IsNextBot() then
		SendStatus(player, false, "That NextBot is no longer available.")
		return
	end

	if action == 2 then
		ResetSettings(nextbot)
		SendStatus(player, true, "Settings reset; the NextBot's own behavior is restored.")
		return
	end

	local speed = net.ReadFloat()
	local hullScale = net.ReadFloat()
	if not IsFiniteNumber(speed) or speed < 0 or speed > 1500
		or not IsFiniteNumber(hullScale) or hullScale < 0.1 or hullScale > 5 then
		SendStatus(player, false, "Settings are outside the allowed range.")
		return
	end

	local success, message = ApplySettings(nextbot, speed, hullScale)
	if success then
		SendStatus(player, true, "Settings applied to " .. nextbot:GetClass() .. ".")
	else
		SendStatus(player, false, message)
	end
end)

timer.Create("Foxpeek.NextBotSettings", 0.1, 0, function()
	for nextbot, settings in pairs(overrides) do
		if not IsValid(nextbot) then
			overrides[nextbot] = nil
		elseif nextbot:IsNextBot() and nextbot.loco
			and isfunction(nextbot.loco.SetDesiredSpeed) then
			nextbot.loco:SetDesiredSpeed(settings.speed)
		end
	end
end)

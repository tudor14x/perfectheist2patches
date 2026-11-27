local classname = "Chameleon"

-- 1. Ability activation (client)
ListenToEvent("AbilityKeyPressed_OnClient", function(playerActor)
	if playerActor.CustomClassString == classname then
		playerActor:StartAbilityCooldown(30.0)
		playerActor:AbilitySV()
	end
end)

-- 2. Round end cleanup (client)
ListenToEvent("RoundFinished_OnClient", function()
	for i, player in ipairs(GetPlayerChars()) do
		if player.CustomClassString == classname then
			player.Mesh:SetHiddenInGame(false)
		end
	end
end)

-- 2b. Round end cleanup (server) -- reset blink state so it doesn't leak into next round
ListenToEvent("RoundFinished", function()
	for i, player in ipairs(GetPlayerChars()) do
		if player.CustomClassString == classname then
			player:SetLocalVar("Blinking", "false")
			player:SetLocalVar("BlinkRemaining", "0")
			player.preventShooting = false
			player.Mesh:SetHiddenInGame(false)
		end
	end
end)

-- 3. Ability effect (server) - go invisible
ListenToEvent("AbilitySV", function(playerActor)
	if playerActor.CustomClassString == classname then
		-- Cancel any active damage blink so ability takes over
		playerActor:SetLocalVar("Blinking", "false")
		playerActor:SetLocalVar("BlinkRemaining", "0")
		playerActor.preventShooting = true
		playerActor.Mesh:SetHiddenInGame(true)
	end
end)

-- 4. Ability effect (ALL machines) - sound/effect when cloaking
ListenToEvent("AbilityALL_OnClient", function(playerActor)
	if playerActor.CustomClassString == classname then
		-- Example: PlaySound(playerActor, "CloakOn.wav", 1.0)
	end
end)

-- 5. Round tick - break invisibility if moving or rich (server)
--    If the player is currently blinking from damage, let the blink timer handle visibility
ListenToEvent("RoundTick", function()
	for i, player in ipairs(GetPlayerChars()) do
		if player.CustomClassString == classname then
			if player:GetLocalVar("Blinking") == "true" then
				-- During damage blink, allow shooting and don't force visibility here
				player.preventShooting = false
			else
				local actionComp = player.ActionComponent
				local vel = player:GetVelocity()

				-- Defensive nil checks
				if actionComp and vel then
					local isMoving = (math.abs(vel.X) + math.abs(vel.Y)) > 0
					local isRich = actionComp.moneyAmount > 5000

					if isRich or isMoving then
						player.preventShooting = false
						player.Mesh:SetHiddenInGame(false)
					end
				end
			end
		end
	end
end)

-- 6. Taking damage breaks cloak + slows time + blinks for 5 seconds (server)
ListenToEvent("PreReceiveDamage", function(target, source, damage, damageType, canBeLethal)
	if target.CustomClassString == classname then
		-- Slow down time for the full 5-second blink duration
		if target.ActionComponent then
			target.ActionComponent:SlowDownTimeSV(1.5)
			SetTimer(5.0, "ChameleonSpeedStop", target)
		end

		-- Start damage blink: visible immediately, then toggle every 0.25s
		target:SetLocalVar("Blinking", "true")
		target:SetLocalVar("BlinkRemaining", "20")   -- 20 * 0.25s = 5.0s
		target:SetLocalVar("BlinkVisible", "true")   -- currently visible
		target.preventShooting = false
		target.Mesh:SetHiddenInGame(false)

		SetTimer(0.25, "ChameleonBlink", target)
	end
end)

-- 7. Reset time dilation after 5 seconds
ListenToEvent("ChameleonSpeedStop", function(playerActor)
	if playerActor.ActionComponent then
		playerActor.ActionComponent:SlowDownTimeSV(1.0)
	end
end)

-- 8. Damage blink toggle timer
ListenToEvent("ChameleonBlink", function(playerActor)
	if playerActor.CustomClassString ~= classname then return end

	local remaining = tonumber(playerActor:GetLocalVar("BlinkRemaining") or "0")
	if remaining <= 0 then
		playerActor:SetLocalVar("Blinking", "false")
		playerActor.Mesh:SetHiddenInGame(false)
		return
	end

	local visible = playerActor:GetLocalVar("BlinkVisible") == "true"
	if visible then
		playerActor.Mesh:SetHiddenInGame(true)
		playerActor:SetLocalVar("BlinkVisible", "false")
	else
		playerActor.Mesh:SetHiddenInGame(false)
		playerActor:SetLocalVar("BlinkVisible", "true")
	end

	playerActor:SetLocalVar("BlinkRemaining", tostring(remaining - 1))
	SetTimer(0.25, "ChameleonBlink", playerActor)
end)
--!strict
-- Planter bonuses for certain fields, from the wiki. No Roblox access, so tests/planter_rewards.test.luau can run it.

export type Reward = {
	Id: string,
	Planter: string,
	--- Fields to harvest the fully grown planter in, one after the other.
	Steps: { string },
	Days: number,
	Kind: string,
}

export type Saved = {
	Done: { [string]: number? },
	Progress: { [string]: number? },
	Growing: { Id: string, Field: string }?,
}

--in the order they are worth it
const REWARDS: { Reward } = {
	{ Id = "Glue", Planter = "Candy Planter", Steps = { "Stump Field", "Stump Field", "Stump Field" }, Days = 7, Kind = "Chain" },
	{ Id = "Caustic Tacky", Planter = "Tacky Planter", Steps = { "Bamboo Field" }, Days = 30, Kind = "Caustic" },
	{ Id = "Caustic Plastic", Planter = "Plastic Planter", Steps = { "Rose Field" }, Days = 30, Kind = "Caustic" },
	{ Id = "Caustic Red Clay", Planter = "Red Clay Planter", Steps = { "Clover Field" }, Days = 30, Kind = "Caustic" },
	{ Id = "Caustic Blue Clay", Planter = "Blue Clay Planter", Steps = { "Clover Field" }, Days = 30, Kind = "Caustic" },
	{ Id = "Caustic Candy", Planter = "Candy Planter", Steps = { "Mountain Top Field" }, Days = 30, Kind = "Caustic" },
	{ Id = "Caustic Petal", Planter = "Petal Planter", Steps = { "Dandelion Field" }, Days = 30, Kind = "Caustic" },
	{ Id = "Caustic Hydroponic", Planter = "Hydroponic Planter", Steps = { "Coconut Field" }, Days = 30, Kind = "Caustic" },
	{ Id = "Caustic Heat-Treated", Planter = "Heat-Treated Planter", Steps = { "Coconut Field" }, Days = 30, Kind = "Caustic" },
	{ Id = "Super Smoothie", Planter = "The Planter Of Plenty", Steps = { "Bamboo Field" }, Days = 30, Kind = "Chain" },
	{ Id = "Enzymes", Planter = "Heat-Treated Planter", Steps = { "Pineapple Patch", "Pineapple Patch", "Pineapple Patch" }, Days = 30, Kind = "Chain" },
	{ Id = "Oil", Planter = "Hydroponic Planter", Steps = { "Sunflower Field", "Sunflower Field", "Sunflower Field" }, Days = 30, Kind = "Chain" },
	{ Id = "Neonberry", Planter = "Pesticide Planter", Steps = { "Stump Field", "Mountain Top Field", "Coconut Field" }, Days = 7, Kind = "Chain" },
	{ Id = "Swirled Tacky", Planter = "Tacky Planter", Steps = { "Pumpkin Patch" }, Days = 30, Kind = "Swirled" },
	{ Id = "Swirled Plastic", Planter = "Plastic Planter", Steps = { "Coconut Field" }, Days = 30, Kind = "Swirled" },
	{ Id = "Swirled Red Clay", Planter = "Red Clay Planter", Steps = { "Sunflower Field" }, Days = 30, Kind = "Swirled" },
	{ Id = "Swirled Red Clay Pine", Planter = "Red Clay Planter", Steps = { "Pine Tree Forest" }, Days = 7, Kind = "Swirled" },
	{ Id = "Swirled Blue Clay", Planter = "Blue Clay Planter", Steps = { "Spider Field" }, Days = 30, Kind = "Swirled" },
	{ Id = "Swirled Candy", Planter = "Candy Planter", Steps = { "Cactus Field" }, Days = 30, Kind = "Swirled" },
	{ Id = "Swirled Pesticide", Planter = "Pesticide Planter", Steps = { "Strawberry Field" }, Days = 30, Kind = "Swirled" },
	{ Id = "Swirled Petal", Planter = "Petal Planter", Steps = { "Strawberry Field" }, Days = 30, Kind = "Swirled" },
	{ Id = "Swirled Hydroponic", Planter = "Hydroponic Planter", Steps = { "Mushroom Field" }, Days = 30, Kind = "Swirled" },
	{ Id = "Swirled Heat-Treated", Planter = "Heat-Treated Planter", Steps = { "Blue Flower Field" }, Days = 30, Kind = "Swirled" },
	{ Id = "Blue Extract", Planter = "Hydroponic Planter", Steps = { "Blue Flower Field", "Bamboo Field", "Pine Tree Forest", "Stump Field" }, Days = 30, Kind = "Chain" },
	{ Id = "Red Extract", Planter = "Heat-Treated Planter", Steps = { "Mushroom Field", "Strawberry Field", "Rose Field", "Pepper Patch" }, Days = 30, Kind = "Chain" },
}

const BY_ID: { [string]: Reward } = {}
for _, reward in REWARDS do
	BY_ID[reward.Id] = reward
end

--- The planter and field to grow next, or nil. A chain that was started goes first.
const function Next(
	saved: Saved,
	now: number,
	allowed: (Reward) -> boolean,
	can_plant: (planter: string, field: string) -> boolean
): (Reward?, string?)
	for pass = 1, 2 do
		for _, reward in REWARDS do
			const steps = saved.Progress[reward.Id] or 0
			const started = steps > 0
			if started ~= (pass == 1) or not allowed(reward) then
				continue
			end
			const done = saved.Done[reward.Id]
			if done and now - done < reward.Days * 86400 then
				continue
			end
			--another harvest of the same planter would break a chain that waits
			if not started then
				local busy = false
				for id, count in saved.Progress do
					const other = BY_ID[id]
					busy = busy or other ~= nil and (count or 0) > 0 and other.Planter == reward.Planter and allowed(other)
				end
				if busy then
					continue
				end
			end
			const field = reward.Steps[steps + 1]
			if can_plant(reward.Planter, field) then
				return reward, field
			end
		end
	end
	return nil, nil
end

--- Counts a fully grown harvest. True when the reward is complete.
const function Harvested(saved: Saved, id: string, now: number): boolean
	const reward = BY_ID[id]
	saved.Growing = nil
	if not reward then
		return false
	end
	const steps = (saved.Progress[id] or 0) + 1
	if steps < #reward.Steps then
		saved.Progress[id] = steps
		return false
	end
	saved.Progress[id] = nil
	saved.Done[id] = now
	return true
end

--- Planters that must not be used for anything else, because a chain is half done.
const function Reserved(saved: Saved, allowed: (Reward) -> boolean): { [string]: boolean }
	const reserved = {}
	for id, steps in saved.Progress do
		const reward = BY_ID[id]
		if reward and (steps or 0) > 0 and allowed(reward) then
			reserved[reward.Planter] = true
		end
	end
	return reserved
end

return { Rewards = REWARDS, ById = BY_ID, Next = Next, Harvested = Harvested, Reserved = Reserved }

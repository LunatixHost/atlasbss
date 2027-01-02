const Types = require("@s/types")
const State = require("@s/state")
const StateConfig = require("@s/core/config").State
const Field = require("@s/movement/field")
const GetPlanters = require("@s/remotes").GetPlanters

const Planters = require("@s/features/planters")
const Saved = Planters.State.Rewards
const Core = require("@s/features/planters/rewards_core")

const Harvesting = require("@s/features/planters/harvest")
const Planting = require("@s/features/planters/plant")

const function allowed(reward: Core.Reward): boolean
	if not StateConfig.planters_rewards_enabled then
		return false
	elseif reward.Kind == "Caustic" then
		return StateConfig.planters_rewards_caustic and StateConfig.planters_rewards_caustic_p[reward.Planter] == true
	elseif reward.Kind == "Swirled" then
		return StateConfig.planters_rewards_swirled and StateConfig.planters_rewards_swirled_p[reward.Planter] == true
	end
	return StateConfig.planters_rewards_chains
end

--- True for the planter that grows for a reward; it must not be harvested early.
const function IsForRewards(planter: Types.Planter): boolean
	const growing = Saved.Growing
	const reward = if growing then Core.ById[growing.Id] else nil
	return growing ~= nil
		and reward ~= nil
		and allowed(reward)
		and Harvesting.GetName(planter) == reward.Planter
		and Field.Find(planter.Pos) == growing.Field
end

const function find_growing(): Types.Planter?
	for _, planter in GetPlanters() do
		if IsForRewards(planter) then
			return planter
		end
	end
	return nil
end

const function Harvest(): boolean
	const growing = Saved.Growing
	const planter = find_growing()
	if not growing or not planter or planter.GrowthPercent < 1 then
		return false
	end
	if not Harvesting.Harvest(planter) then
		return false
	end

	const complete = Core.Harvested(Saved, growing.Id, os.time())
	Planters.SaveState()
	assert(State.Console).Log("Planter reward", growing.Id, if complete then "complete" else "one step further")
	return true
end

--- Grows one planter at a time for a reward, so the others stay free for nectar.
const function Plant(): boolean
	if not StateConfig.planters_rewards_enabled or find_growing() or not Planting.CanPlant() then
		return true
	end

	const reward, field = Core.Next(Saved, os.time(), allowed, function(planter, wanted)
		return Planters.FindSpecific(planter, wanted) ~= nil
	end)
	if not reward or not field then
		return true
	end

	const planter_type = Planters.FindSpecific(reward.Planter, field)
	if not planter_type or not Planting.Plant(planter_type, field, `reward: {reward.Id}`) then
		return false
	end

	Saved.Growing = { Id = reward.Id, Field = field }
	Planters.SaveState()
	return true
end

--- Display names of planters that wait for the next step of a reward.
const function Reserved(): { [string]: boolean }
	return Core.Reserved(Saved, allowed)
end

return {
	IsForRewards = IsForRewards,
	Harvest = Harvest,
	Plant = Plant,
	Reserved = Reserved,
}

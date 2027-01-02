-- lune run tests/planter_rewards.test.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local source = fs.readFile("src/features/planters/rewards_core.luau")
source = source:gsub("%f[%w_]const function", "local function"):gsub("%f[%w_]const ", "local ")
local Core = luau.load(source, { debugName = "rewards_core" })()

assert(fs.readFile("src/tasks/main/planters.luau"):find("Rewards.Harvest()", 1, true), "the switch does something")

-- Play through months with every planter: harvests must follow the stated order without another harvest of the
-- same planter in between, and no reward may be farmed again before its time is over.
local DAY = 86400
local saved = { Done = {}, Progress = {} }
local history, done_at, completed = {}, {}, 0
local now = 1000
local function all() return true end
for round = 1, 400 do
	-- now and then a field or a planter is not free
	local function can_plant(planter, field)
		return (round + #planter * 3 + #field) % 5 ~= 0
	end
	local reward, field = Core.Next(saved, now, all, can_plant)
	now += 6 * 3600
	if not reward then continue end
	local reserved = Core.Reserved(saved, all)
	assert(not reserved[reward.Planter] or (saved.Progress[reward.Id] or 0) > 0, "only its own chain may use a reserved planter")
	local list = history[reward.Planter] or {}
	history[reward.Planter] = list
	table.insert(list, field)
	if Core.Harvested(saved, reward.Id, now) then
		completed += 1
		local last = done_at[reward.Id]
		assert(not last or now - last >= reward.Days * DAY, reward.Id .. " too early")
		done_at[reward.Id] = now
		for i, step in reward.Steps do
			assert(list[#list - #reward.Steps + i] == step, reward.Id .. " out of order")
		end
	end
end
for _, reward in Core.Rewards do assert(done_at[reward.Id], reward.Id .. " never done") end
assert(completed > #Core.Rewards)

-- A chain that was switched off blocks nothing.
saved = { Done = {}, Progress = { Glue = 1 } }
local function caustic(reward) return reward.Kind == "Caustic" and reward.Planter == "Candy Planter" end
assert(next(Core.Reserved(saved, caustic)) == nil)
assert(Core.Next(saved, now, caustic, all).Id == "Caustic Candy")
assert(Core.Next(saved, now, all, all).Id == "Glue", "a started chain first")
assert(not Core.Harvested(saved, "gone", now), "an unknown one is ignored")
print("planter rewards: all passed")

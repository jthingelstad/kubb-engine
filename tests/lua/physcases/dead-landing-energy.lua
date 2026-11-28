-- A pinned physics case (tests/lua/physcases). From lua5.4 tools/physfuzz.lua --repro 7:49.
-- A spun drill (loose, three taps) the turf catches (the dead landing, docs/notes/physics.md):
-- while it is held, each time a corner of the spinning kubb slaps the ground the rule sets
-- its spin back, up to 0.55 J in one step. That rise is designed. The energy check leaves
-- the rule's own change out (tools/physcheck.lua deadRuleDE) and reports it as an event,
-- so this throw is clean and has a dead landing event; before (1.4.1) it failed energy.
return {
	name = "a caught drill: the dead landing's energy is designed, not a finding",
	surface = "grass",
	stakes = true,
	pieces = {
		{ id = "b1", kind = "kubb", x = -2.0008688385465048, y = 7.9982753078716646, z = 0.074994407844317532, qw = 0.99999984896422833, qx = -8.9408430545072042e-05, qy = -3.2755021383544644e-06, qz = -0.00054227937841846985 },
		{ id = "b2", kind = "kubb", x = -1.0006339206249775, y = 8.0018555862539387, z = 0.074994862584929364, qw = 0.99999996877633701, qx = -8.290961942877573e-05, qy = -3.3397926035092605e-06, qz = 0.0002357162824255966 },
		{ id = "b3", kind = "kubb", x = -0.00096182992944209976, y = 7.9983523660800069, z = 0.074994677077346666, qw = 0.99999993852005831, qx = -8.5562336852757336e-05, qy = -3.2937627960069908e-06, qz = -0.00034004134638287038 },
		{ id = "king", kind = "king", x = -8.6137143651953687e-06, y = 4.0000154452420738, z = 0.149996263281302, qw = 0.99999999804065554, qx = -3.3384359220814028e-05, qy = -3.852656604747184e-06, qz = 5.281411110271153e-05 },
		{ id = "f1", kind = "kubb", x = 1.8194732718908078, y = 5.0091808719960227, z = 0.034998256779841537, qw = 0.69888549877995476, qx = -0.69889259239502299, qy = 0.1074664147832802, qz = -0.10751359720559098, toppled = true },
		{ id = "x1", kind = "baton", x = -1.9989867319788224, y = 5.1606648465986149, z = 0.021998966665417015, qw = 0.32797814048343921, qx = -0.32768413727575724, qy = -0.62659321194825957, qz = 0.62644584146056226 },
		{ id = "d2", kind = "kubb", x = 1.8007328062902508, y = 7.3026966531378141, z = 0.034997803521306527, qw = 0.68467865392612215, qx = -0.68466687783285085, qy = -0.17672837700602889, qz = 0.17667339363170917, toppled = true },
	},
	throws = {
		{ groundSeed = 1885860310, state = { kind = "kubb", id = "t1", exact = true, aeroK = 0.00022000000000000001, 1.8999999999999999, 0, 0.59999999999999998, -0.41611673795425602, 0.90872724701612506, -0.02962477620550517, 0.01356552835599187, 0.29270351536310507, 4.4845060044629701, 4.8597575528382206, -2.982829539683479, -56.897870094718556, 49.291629429455604 } },
	},
	expect = { toppled = {}, clean = true, deadLanding = true },
}

-- A baton rolling over a kubb's top front edge must not sink into it (1.5.0, with the
-- moment of touch and the baton's real end on: world.tune.atTouch, body.tune.batonEnd).
--
-- From lua5.4 tools/physfuzz.lua --repro 7:2 (grass, a clean baton at base kubb b1;
-- docs/notes/physics-fuzz.md "Why penetration reads 7%"). The baton arrives nearly
-- upright, lower end first, onto b1's top front edge; the blow lifts its turn to 53 rad/s
-- and it rolls over the edge as the kubb tips. With the contacts made only at the step's
-- start it went 12.5 mm in (25 mm with the real end alone). With the pair met again at the
-- pose the step's turn brings (atEnd) it stays within the check's 5 mm, and b1 falls.
return {
	name = "baton rolls over a kubb's top front edge (7:2, switches on)",
	tune = { world = { atTouch = 1 }, body = { batonEnd = 1 }, collide = { batonRound = 0.003 } },
	surface = "grass",
	stakes = true,
	pieces = {
		{ id = "b1", kind = "kubb", x = -2.0008688385465048, y = 7.9982753078716646, z = 0.074994407844317532, qw = 0.99999984896422833, qx = -8.9408430545072042e-05, qy = -3.2755021383544644e-06, qz = -0.00054227937841846985 },
		{ id = "b2", kind = "kubb", x = -1.0006339206249775, y = 8.0018555862539387, z = 0.074994862584929364, qw = 0.99999996877633701, qx = -8.290961942877573e-05, qy = -3.3397926035092605e-06, qz = 0.0002357162824255966 },
		{ id = "b4", kind = "kubb", x = 0.99947973986811567, y = 8.0018790101882757, z = 0.074994834376045649, qw = 0.99999997297628829, qx = -8.3312587357626299e-05, qy = -3.3384367428573106e-06, qz = 0.00021701449313977751 },
		{ id = "b5", kind = "kubb", x = 2.0016143612410495, y = 7.9989482446478224, z = 0.074995594694987913, qw = 0.99999994803967951, qx = -7.2457322775591968e-05, qy = -3.2990420803470246e-06, qz = -0.00031410140277971361 },
		{ id = "king", kind = "king", x = -8.6137143651953687e-06, y = 4.0000154452420738, z = 0.149996263281302, qw = 0.99999999804065554, qx = -3.3384359220814028e-05, qy = -3.852656604747184e-06, qz = 5.281411110271153e-05 },
		{ id = "d1", kind = "kubb", x = -0.41119943858161817, y = 6.1438877768362747, z = 0.03499895170515923, qw = 0.69448268412120739, qx = -0.69448860475331353, qy = 0.1329864883791303, qz = -0.13301869504767619, toppled = true },
	},
	throws = {
		{ groundSeed = 2043643513, state = { kind = "baton", id = "baton", exact = true, -2.0008688385465048, 0, 0.59999999999999998, 1, 0, 0, -0, 0, 9.5733277563503183, 3.8666184926708227, -3.580699640250236, 0, 0 } },
	},
	expect = { toppled = { "b1" }, clean = true },
}

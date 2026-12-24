-- What each answer to a training call is worth, measured (docs/TRAINING.md "The evidence").
-- Written by `make training` (tools/training.mjs); never edited by hand. batons: the mean a Pro
-- team took to clear, 7 when it did not, +- ci (95%), over `turns` seeded turns; takes: kubbs the
-- first baton took; shows: what the baton kept for WATCH takes, the commonest first baton.
import "core/tw"
tw.training = tw.training or {}
tw.training.evidence = {
	match = "4.1", signature = "27aa03ee",
	drills = {
		across = {
			closer = {
				across = { batons = 1.01, ci = 0.02, takes = 1.99, turns = 80, shows = 2,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 2.5653167213025476, speed = 9.17263262570491, swivel = 0.46080332208447844, tilt = -3, tip = 0.20902678018796222, tumble = 3.711689161287432 } },
				half = { batons = 1.97, ci = 0.05, takes = 1.04, turns = 80, shows = 1,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 2.5653167213025476, speed = 8.48607365101484, swivel = 0.2420123786259659, tilt = -3, tip = 0.20902678018796222, tumble = 3.7496403429902907 } },
				behind = { batons = 1.86, ci = 0.08, takes = 1.15, turns = 80, shows = 1,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 2.5653167213025476, speed = 8.241347444232746, swivel = -0.003016610292818044, tilt = -3, tip = 0.20902678018796222, tumble = 3.763274367583967 } },
			},
			real = {
				across = { batons = 1.11, ci = 0.07, takes = 1.85, turns = 80, shows = 2,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 11.086109453860573, speed = 9.400338992805601, swivel = 0.46109766477020026, tilt = -3, tip = 0.4757475784993524, tumble = 7.644661398338779 } },
				half = { batons = 2.05, ci = 0.08, takes = 1.01, turns = 80, shows = 1,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 11.086109453860573, speed = 8.86497515361568, swivel = 0.24241542558864937, tilt = -3, tip = 0.4757475784993524, tumble = 7.865322420803069 } },
				behind = { batons = 1.85, ci = 0.11, takes = 1.19, turns = 80, shows = 1,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 11.086109453860573, speed = 8.671248635119772, swivel = -0.002575591313647523, tilt = -3, tip = 0.4757475784993524, tumble = 7.947667277590418 } },
			},
			tighter = {
				across = { batons = 1.22, ci = 0.09, takes = 2.65, turns = 80, shows = 3,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 11.08610945386058, speed = 9.416370600957453, swivel = 0.4654574075462899, tilt = -5, tip = 0.47574757849935273, tumble = 7.662474296285285 } },
				half = { batons = 1.81, ci = 0.12, takes = 1.99, turns = 80, shows = 2,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 11.08610945386058, speed = 8.86497515361568, swivel = 0.2424154255886494, tilt = -3, tip = 0.47574757849935273, tumble = 7.865322420803065 } },
				behind = { batons = 1.95, ci = 0.13, takes = 1.35, turns = 80, shows = 1,
					aim = { on = "b1", x = 1, y = 4.6 },
					launch = { legal = true, loft = 11.08610945386058, speed = 8.671248635119772, swivel = -0.002575591313647505, tilt = -3, tip = 0.47574757849935273, tumble = 7.947667277590415 } },
			},
		},
	},
}

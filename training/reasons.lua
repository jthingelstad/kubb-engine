-- The one reason each training drill ends on (docs/TRAINING.md): our own words, whose idea
-- it is, and where they said it. The words are never a quotation and are not to be shown as
-- one. `source` and `cites` name entries of docs/reference; `make refcheck` holds that they
-- exist and that title and url are the source's own.
import "core/tw"

local T = tw.training or {}
tw.training = T

T.reasons = {
	["across.line"] = {
		text = "Stand where the second kubb hides behind the first.",
		who = "Kyle Weakland",
		source = "ko-2017-blasting",
		cites = { "ko-2017-blasting#p1.17", "ko-2017-blasting#p1.18" },
		title = "Blasting: Finesse Style",
		url = "https://kubbon.com/2017/04/07/blasting-finesse-style/",
	},
	["back.middle"] = {
		text = "Practice the middle distances too. They get forgotten.",
		who = "Kyle Weakland",
		source = "ko-2018-practice",
		cites = { "ko-2018-practice#p1.8" },
		title = "How I Practice: Kyle Weakland",
		url = "https://kubbon.com/2018/07/23/how-i-practice-kyle-weakland/",
	},
	["fortytwo.rate"] = {
		text = "Three in six from 8 meters is what it takes to compete.",
		who = "Chris Hodges",
		via = "Josh Feathers",
		source = "ko-2012-baseline",
		cites = { "ko-2012-baseline#p1.1", "ko-2012-baseline#p1.8" },
		title = "42 – The answer to life, the universe, and baseline percentages",
		url = "https://kubbon.com/2012/02/10/42-the-answer-to-life-the-universe-and-baseline-percentages/",
	},
}

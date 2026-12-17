-- Use the nominal masses from core/piece for both the planner and the
-- world. The legacy host overrides exceed the baton and King ranges.
tw.body.tune.realWeights = 0
tw.tune.faithfulplan.refreshDrag()
tw.plan.tune.flatHand = 1
tw.autothrow.tune.sharedHand = 1
tw.drill.tune.zeroSpin = 1
import "tools/fieldaim"
tw.drill.tune.measuredAim = tw.tune.fieldaim
tw.body.tune.rounded = 1
tw.body.tune.crown = 1
tw.body.tune.profileInertia = 1
tw.body.tune.recoverContact = 1
tw.world.tune.contactOnPressure = 1
tw.world.tune.contactFrame = 1
tw.world.tune.contactMomentum = 1
tw.world.tune.gravityClock = 1
tw.world.tune.freeTurn = 1
tw.world.tune.airSplit = 1
tw.web.throw.tune.fixedAimHeight = true
tw.web.throw.tune.carryArc = true
tw.world.tune.groundDisk = 1
tw.world.tune.supportPatch = 1
tw.world.tune.seatHistory = 1
tw.raising.tune.clearPlacements = 1
tw.outcome.tune.inkastLean = 1
tw.world.tune.contactIterations = 32
tw.world.tune.warmClosing = 1
tw.world.tune.releaseDig = 1
tw.world.tune.groundSub = 1
tw.web.throw.tune.timedLimit = true
tw.world.tune.supportDrag = 1
tw.world.tune.pairDisk = 1
tw.world.tune.coupledDig = 1
tw.world.tune.groundSplit = 1
tw.world.tune.blockSplit = 1
tw.world.tune.blockPatch = 1
tw.world.tune.supportGraph = 1
-- Provisional normal loading stiffness in N/m, only on practice grass.
tw.world.surfaces.grass.impactStiffness = 85000

import Foundation

// Verification harness. Run with `swift run WinampCheck`; exits non-zero on any
// failure. Each phase of PLAN.md adds its checks here.

let check = CheckRunner()

runSkinFileChecks(check)
runAtlasChecks(check)
runDecoderChecks(check)
runConfigChecks(check)
runBaseSkinChecks(check)
runSkinCorpusChecks(check)

check.finish()

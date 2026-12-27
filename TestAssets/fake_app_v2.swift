// Minimal Swift program used to create a "broken" test binary (version 2).
// test.sh compiles this as v2, signs it, then extracts the csreq blob from v1.
// Checking v2 against v1's csreq should return errSecCSReqFailed (-67050).
import Foundation
print("fake_app_v2")

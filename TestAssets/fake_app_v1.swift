// Minimal Swift program used to create a signed test binary (version 1).
// test.sh compiles this, signs it ad-hoc, then captures its csreq blob.
// The blob is then used to test that SignatureChecker returns .valid.
import Foundation
print("fake_app_v1")

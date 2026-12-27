import Foundation
import Security

enum SignatureResult: Equatable {
    case valid           // sig matches stored requirement
    case broken          // errSecCSReqFailed (-67050)
    case noRequirement   // csreq blob was NULL
    case appNotFound     // path does not exist
    case error(Int32)    // any other OSStatus
}

struct SignatureChecker {
    // The rule macOS would store if the app were approved today. Nil if the app is not signed.
    static func currentRule(appPath: String) -> Data? {
        var code: SecStaticCode?
        var rule: SecRequirement?
        var data: CFData?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: appPath) as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopyDesignatedRequirement(code, [], &rule) == errSecSuccess, let rule,
              SecRequirementCopyData(rule, [], &data) == errSecSuccess
        else { return nil }
        return data as Data?
    }

    // Compare the app's signature with the stored rule, without re-reading every file in the app.
    // The full check takes seconds on large apps and fails when an app has changed its own files,
    // which says nothing about its permissions. The last flag (kSecCSNoNetworkAccess, not visible
    // from Swift) keeps the check offline.
    private static let checkFlags = SecCSFlags(rawValue: kSecCSBasicValidateOnly | (1 << 29))

    // Checks whether the app at appPath still satisfies the stored csreq blob.
    // csreqData is the raw bytes from TCC.db. If nil, returns .noRequirement.
    static func check(appPath: String, csreqData: Data?) -> SignatureResult {
        guard FileManager.default.fileExists(atPath: appPath) else {
            return .appNotFound
        }
        guard let csreqData = csreqData, !csreqData.isEmpty else {
            return .noRequirement
        }

        let url = URL(fileURLWithPath: appPath) as CFURL
        var staticCode: SecStaticCode?
        let createStatus = SecStaticCodeCreateWithPath(url, [], &staticCode)
        guard createStatus == errSecSuccess, let code = staticCode else {
            return .error(createStatus)
        }

        var requirement: SecRequirement?
        let reqStatus = csreqData.withUnsafeBytes { ptr -> OSStatus in
            guard let basePtr = ptr.baseAddress else { return errSecParam }
            guard let cfData = CFDataCreate(nil, basePtr.assumingMemoryBound(to: UInt8.self), csreqData.count) else {
                return errSecParam
            }
            return SecRequirementCreateWithData(cfData, [], &requirement)
        }
        guard reqStatus == errSecSuccess, let req = requirement else {
            return .error(reqStatus)
        }

        let checkStatus = SecStaticCodeCheckValidity(code, checkFlags, req)
        let errSecCSReqFailed: OSStatus = -67050
        if checkStatus == errSecSuccess {
            return .valid
        } else if checkStatus == errSecCSReqFailed {
            return .broken
        } else {
            return .error(checkStatus)
        }
    }
}

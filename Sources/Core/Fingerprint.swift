import CryptoKit
import Foundation

// A small picture of a signature rule: 64 dots, on or off.
// The same rule always gives the same picture. A different rule gives a different one.
struct Fingerprint: Equatable {
    static let side = 8
    let dots: [Bool]

    init(_ rule: Data) {
        dots = SHA256.hash(data: rule)
            .prefix(Self.side)
            .flatMap { byte in (0..<8).map { byte >> $0 & 1 == 1 } }
    }
}

//
//  UIFixtures.swift
//  Trident
//
//  Debug builds only: fake devices and batches for checking the interface without a phone.
//

#if DEBUG
import Foundation

enum UIFixtures {
    /// The fixture named by `-UIFixture <name>`, or nil.
    static func requested() -> AppState? { nil }
}
#endif

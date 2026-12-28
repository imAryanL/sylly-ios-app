//
//  ScanCounter.swift
//  Sylly
//
//  Remembers how many free scans this student has used.
//

import Foundation

struct ScanCounter {

    // How many syllabi you can scan without Pro
    static let freeScans = 3

    private let saved = KeychainNumber(name: "freeScansUsed")

    func scansUsed() -> Int {
        return saved.read()
    }

    func addScan() {
        saved.addOne()
    }

    #if DEBUG
    func reset() {
        saved.reset()
    }
    #endif
}

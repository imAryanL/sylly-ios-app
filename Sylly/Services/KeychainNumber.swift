//
//  KeychainNumber.swift
//  Sylly
//
//  Saves one number in the Keychain, so it's still there after deleting the app and reinstalling.
//  ScanCounter and StudyPlanCounter both use it.
//

import Foundation
import Security

struct KeychainNumber {

    // Which number this is, e.g. "freeScansUsed"
    let name: String

    // MARK: - Where It's Saved
    // The Keychain finds things by these labels, like a name on a box
    private var box: [String: Any] {
        return [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "com.aryan.Sylly",
            kSecAttrAccount as String: name
        ]
    }

    // MARK: - Read
    func read() -> Int {
        // Same box, but this time we ask for what's inside
        var question = box
        question[kSecReturnData as String] = true

        var answer: AnyObject?
        let result = SecItemCopyMatching(question as CFDictionary, &answer)

        // Nothing saved yet = 0
        if result == errSecItemNotFound {
            return 0
        }

        // The Keychain only holds data, so turn it back into text, then a number
        guard let data = answer as? Data,
              let text = String(data: data, encoding: .utf8),
              let number = Int(text) else {
            print("Couldn't read \(name): \(result)")
            return 0
        }
        return number
    }

    // MARK: - Add One
    func addOne() {
        let newNumber = read() + 1
        let data = Data(String(newNumber).utf8)

        // Step 1: Change the number that's already there
        let change = [kSecValueData as String: data]
        var result = SecItemUpdate(box as CFDictionary, change as CFDictionary)

        // Step 2: First time ever, so there's nothing to change yet. Make the box.
        if result == errSecItemNotFound {
            var newBox = box
            newBox[kSecValueData as String] = data
            result = SecItemAdd(newBox as CFDictionary, nil)
        }

        if result != errSecSuccess {
            print("Couldn't save \(name): \(result)")
        }
    }

    // MARK: - Reset
    // Only for the TESTING section in Settings. DEBUG = never in the App Store version.
    #if DEBUG
    func reset() {
        let result = SecItemDelete(box as CFDictionary)

        // Not found is fine, it was already 0
        if result != errSecSuccess && result != errSecItemNotFound {
            print("Couldn't reset \(name): \(result)")
        }
    }
    #endif
}

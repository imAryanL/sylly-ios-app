//
//  ProStore.swift
//  Sylly
//
//  Knows if this student has Pro, and holds the two plans they can buy.
//

import Foundation
import StoreKit

@MainActor
@Observable     // Screens update by themselves when something in here changes
final class ProStore {

    // MARK: - Product IDs
    // Must match App Store Connect exactly, or Apple won't find the plans
    static let yearlyID = "com.aryan.Sylly.pro.yearly"
    static let lifetimeID = "com.aryan.Sylly.pro.lifetime"

    // MARK: - What It Remembers
    // Starts as the last answer we got, because Apple takes a moment to reply when Sylly opens.
    // NotificationService reads the same saved answer.
    var isPro = UserDefaults.standard.bool(forKey: "isPro")

    // Early user = had Sylly before Pro existed. They keep unlimited scans, as a thank you.
    // Saved once we know, so it also works without internet.
    var isEarlyUser = UserDefaults.standard.bool(forKey: "isEarlyUser")

    // True when Apple says they first downloaded 1.1 or later. They get the visitor pass.
    // Not early and not new = Apple hasn't answered, so no pass yet.
    var isNewUser = false

    // Pro and early users can scan as much as they want
    var hasNoScanLimit: Bool {
        return isPro || isEarlyUser
    }

    // True when the free study plan is used up. Early users only get unlimited scans, not plans.
    func needsProForStudyPlan() -> Bool {
        if isPro {
            return false
        }
        return StudyPlanCounter().plansMade() >= StudyPlanCounter.freePlans
    }

    // True when the free Sunday Review is used up. Only ask before writing a new one, a saved one always opens.
    func needsProForSundayReview() -> Bool {
        if isPro {
            return false
        }
        return SundayReviewCounter().reviewsUsed() >= SundayReviewCounter.freeReviews
    }

    // The last build where everything was free. 1.1 is build 12.
    static let lastFreeBuild = 11

    // Empty until the App Store sends them. A Product has the name and the price.
    var yearly: Product?
    var lifetime: Product?

    // True while a purchase is going through, so a double tap can't start a second one
    var isBusy = false

    // What the paywall says when something goes wrong
    var errorMessage: String?

    // MARK: - Load the Plans
    // Asks Apple for both plans. No internet = they stay empty, and we can try again later.
    func loadPlans() async {
        do {
            let plans = try await Product.products(for: [ProStore.yearlyID, ProStore.lifetimeID])

            // They can come back in any order, so check each one's ID
            for plan in plans {
                if plan.id == ProStore.yearlyID {
                    yearly = plan
                }
                if plan.id == ProStore.lifetimeID {
                    lifetime = plan
                }
            }
            print("Plans: yearly \(yearly?.displayPrice ?? "none"), lifetime \(lifetime?.displayPrice ?? "none")")
        } catch {
            print("Couldn't load the plans: \(error)")
        }
    }

    // MARK: - Check Pro
    // Looks at what this person owns right now. A refund or an ended year isn't on Apple's list.
    func checkPro() async {
        var ownsPlan = false

        for await purchase in Transaction.currentEntitlements {
            // Verified = Apple signed it, so it isn't a fake
            if case .verified(let transaction) = purchase {
                if transaction.productID == ProStore.yearlyID {
                    ownsPlan = true
                }
                if transaction.productID == ProStore.lifetimeID {
                    ownsPlan = true
                }
            }
        }

        savePro(ownsPlan)
    }

    // Changes it for every screen, and remembers it for the next launch
    private func savePro(_ ownsPlan: Bool) {
        isPro = ownsPlan
        UserDefaults.standard.set(ownsPlan, forKey: "isPro")
    }

    // MARK: - Check Saved Classes
    // Classes on the first open of 1.1 means they had Sylly before it.
    // Only runs once, or a new person could add a class and look like an early user.
    func checkSavedClasses(count: Int) {
        let alreadyChecked = UserDefaults.standard.bool(forKey: "checkedSavedClasses")
        if alreadyChecked {
            return
        }
        UserDefaults.standard.set(true, forKey: "checkedSavedClasses")

        if count > 0 {
            isEarlyUser = true
            UserDefaults.standard.set(true, forKey: "isEarlyUser")
        }
    }

    // MARK: - Check Early User
    // Apple remembers which build someone downloaded first, even on a new phone
    func checkEarlyUser() async {
        // Once it's yes, it's yes forever
        if isEarlyUser {
            return
        }

        do {
            let result = try await AppTransaction.shared

            if case .verified(let download) = result {
                // While testing, Apple says 1.0 for everyone, so count them as new.
                if download.environment != .production {
                    isNewUser = true
                    return
                }

                if isEarlyBuild(download.originalAppVersion) {
                    isEarlyUser = true
                    UserDefaults.standard.set(true, forKey: "isEarlyUser")
                } else {
                    isNewUser = true
                }
            }
        } catch {
            // No internet, so it tries again the next time Sylly opens
            print("Couldn't check the first build: \(error)")
        }
    }

    // Compares numbers, not text. As text, "9" is bigger than "12".
    func isEarlyBuild(_ build: String) -> Bool {
        guard let number = Int(build) else {
            return false
        }
        return number <= ProStore.lastFreeBuild
    }

    // MARK: - Buy
    // Opens Apple's buy sheet. Sends back true only if they bought it, so the paywall can say thanks.
    func buy(_ plan: Product) async -> Bool {
        if isBusy {
            return false
        }
        isBusy = true
        errorMessage = nil

        var bought = false
        do {
            let result = try await plan.purchase()

            switch result {
            case .success(let purchase):
                if case .verified(let transaction) = purchase {
                    savePro(true)
                    bought = true
                    // Tells Apple we gave them Pro, or it keeps sending us this purchase
                    await transaction.finish()
                } else {
                    errorMessage = "Apple couldn't confirm this purchase. Try Restore purchases."
                }
            case .pending:
                // Ask to Buy: a parent has to approve it first
                errorMessage = "Waiting for approval. Pro turns on as soon as it's approved."
            case .userCancelled:
                break       // They changed their mind, so say nothing
            @unknown default:
                break       // Swift wants this in case Apple adds a new ending
            }
        } catch {
            print("Couldn't buy: \(error)")
            errorMessage = "The purchase didn't go through. If you were charged, tap Restore purchases."
        }

        isBusy = false
        return bought
    }

    // MARK: - Restore
    // Brings Pro back, like on a new phone. Sends back true only if we found a plan.
    func restore() async -> Bool {
        if isBusy {
            return false
        }
        isBusy = true
        errorMessage = nil

        var found = false
        do {
            // Gets their purchases from the App Store again. It can ask them to sign in.
            try await AppStore.sync()
            await checkPro()

            if isPro {
                found = true
            } else {
                errorMessage = "No Sylly Pro purchase found on this Apple Account."
            }
        } catch StoreKitError.userCancelled {
            // They closed the sign in, so say nothing
        } catch {
            print("Couldn't restore: \(error)")
            errorMessage = "Couldn't reach the App Store. Try again in a moment."
        }

        isBusy = false
        return found
    }

    // MARK: - Listen for Updates
    // Runs the whole time the app is open. Catches a parent's approval, renewals and refunds.
    func listenForUpdates() async {
        for await update in Transaction.updates {
            if case .verified(let transaction) = update {
                await checkPro()
                await transaction.finish()

                // The paywall may still say "Waiting for approval"
                if isPro {
                    errorMessage = nil
                }
            }
        }
    }
}

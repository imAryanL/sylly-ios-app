//
//  PaywallView.swift
//  Sylly
//
//  Free next to Pro, the two plans, and the buy button. Buying itself happens in ProStore.
//

import SwiftUI
import StoreKit

struct PaywallView: View {

    // MARK: - Properties
    // Only set on the 4th scan. Changes the title and adds a way to add the class for free.
    var onAddByHand: (() -> Void)? = nil

    // True when they tapped "Make a study plan" and the free one is used up. Only changes the title.
    var isForStudyPlan: Bool = false

    // True when it opens from the Sunday Review. Only changes the title.
    var isForSundayReview: Bool = false

    // Only set by the Sunday Review, which has to do something when the paywall closes
    var onClose: (() -> Void)? = nil

    // MARK: - Environment
    @Environment(ProStore.self) private var proStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    // MARK: - State Properties
    @State private var pickedYearly = true
    @State private var showThanks = false
    @State private var pricesFailed = false

    private let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    private let privacyURL = URL(string: "https://imaryanl.github.io/sylly-privacy")!

    // MARK: - Body
    var body: some View {
        // After buying, the thank you takes over this screen
        if showThanks {
            ProThanksView {
                close()
            }
            .transition(.opacity)
        } else {
            paywall
        }
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private var paywall: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    header
                    table
                    if onAddByHand == nil {
                        developerNote
                    }
                    // Very large text: the buttons scroll too, or they'd cover the whole screen
                    if typeSize.isAccessibilitySize {
                        bottomPart
                            .padding(.top, 32)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(AppColors.background)
            // Always in sight, even on a small iPhone where the table scrolls
            .safeAreaInset(edge: .bottom) {
                if !typeSize.isAccessibilitySize {
                    bottomPart
                        .padding(.horizontal, 18)
                        .padding(.top, 14)
                        .background(AppColors.background)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close", systemImage: "xmark") {
                        close()
                    }
                    .tint(.primary)
                }
            }
        }
        .task {
            proStore.errorMessage = nil
            await loadPricesIfNeeded()
        }
        // A parent can approve it while this screen is still open
        .onChange(of: proStore.isPro) {
            if proStore.isPro {
                sayThanks()
            }
        }
    }

    // MARK: - Header
    // Sylly sits on the Pro column
    private var header: some View {
        HStack(alignment: .bottom, spacing: 0) {
            Text(title)
                .font(.title)
                .fontWeight(.bold)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 18)
                .accessibilityAddTraits(.isHeader)
                .layoutPriority(1)      // the title gets its room first, Sylly shrinks

            Image(decorative: "SyllyPro")
                .resizable()
                .scaledToFit()
                .frame(minWidth: 140, maxWidth: 200)
                .padding(.trailing, -6)
                .padding(.bottom, -5)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.leading, 4)
        .zIndex(1)      // the legs go in front of the table
    }

    private var title: String {
        if onAddByHand != nil {
            return "You've used\nyour 3 free\nscans."
        }
        if isForStudyPlan {
            return "You've used\nyour free\nstudy plan."
        }
        // Only if they really used it. The Worker can also turn the free ones off.
        let usedFreeReview = SundayReviewCounter().reviewsUsed() >= SundayReviewCounter.freeReviews
        if isForSundayReview && usedFreeReview {
            return "You've used\nyour free\nSunday\nReview."
        }
        return "You lock in.\nI'll handle\nthe rest."
    }

    // MARK: - Free and Pro Table
    // Only list features that are in the app
    private var table: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Spacer()
                Text("Free")
                    .foregroundStyle(.secondary)
                    .frame(width: PaywallRow.freeWidth(for: typeSize))
                Text("Pro")
                    .foregroundStyle(AppColors.proWords)
                    .frame(width: PaywallRow.proWidth(for: typeSize))
            }
            .font(.subheadline.weight(.semibold))
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(minHeight: 38)
            .accessibilityHidden(true)      // each row says Free and Pro itself

            PaywallRow(icon: "doc.viewfinder", color: AppColors.color(from: "blue"), name: "Syllabus scans", free: .words(freeScansWords), pro: .words("No limit"))
            PaywallRow(icon: AppIcons.study, color: AppColors.color(from: "red"), name: "Exam study plans", free: .words("\(StudyPlanCounter.freePlans)"), pro: .words("No limit"))
            PaywallRow(icon: "graduationcap.fill", color: AppColors.color(from: "purple"), name: "Canvas import", free: .no, pro: .yes)
            PaywallRow(icon: "square.grid.2x2.fill", color: AppColors.color(from: "green"), name: "Widgets", free: .no, pro: .yes)
            PaywallRow(icon: "calendar.badge.clock", color: AppColors.color(from: "orange"), name: "Sunday Review", free: .words("\(SundayReviewCounter.freeReviews)"), pro: .yes)
            PaywallRow(icon: "bell.fill", color: .gray, name: "Dates and reminders", free: .yes, pro: .yes)
        }
        // The gold Pro column, behind every row
        .background(alignment: .trailing) {
            AppColors.proGold
                .frame(width: PaywallRow.proWidth(for: typeSize))
        }
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    // Early users keep unlimited scans, even without Pro
    private var freeScansWords: String {
        if proStore.isEarlyUser {
            return "No\nlimit"     // the Free column is narrow
        }
        return "\(ScanCounter.freeScans)"
    }

    private var developerNote: some View {
        Text("Sylly is made by one developer who reads your feedback and keeps improving it. Pro helps pay for new updates.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 9)
    }

    // MARK: - Plans, Buy and Links
    private var bottomPart: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                PlanCard(name: "Yearly", price: proStore.yearly?.displayPrice, detail: "a year", badge: nil, isPicked: pickedYearly) {
                    pickedYearly = true
                }
                PlanCard(name: "Lifetime", price: proStore.lifetime?.displayPrice, detail: "once", badge: "All 4 years of college", isPicked: !pickedYearly) {
                    pickedYearly = false
                }
            }
            .allowsHitTesting(!proStore.isBusy)     // .disabled would make them see-through

            if let message = proStore.errorMessage {
                Text(message)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .padding(.top, 12)
            }

            if pricesFailed {
                Button("Couldn't load the prices. Try again") {
                    Task {
                        await loadPricesIfNeeded()
                    }
                }
                .font(.footnote.weight(.semibold))
                .tint(ClassInfoColors.pill)
                .padding(.top, 12)
            }

            buyButton

            if let onAddByHand {
                Button("Add this class by hand, free") {
                    close()
                    onAddByHand()
                }
                .font(.callout.weight(.semibold))
                .tint(ClassInfoColors.pill)
                .frame(minHeight: 44)
            }

            // Apple wants the renewal terms right by the buy button
            Text(terms)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, onAddByHand == nil ? 10 : 0)

            HStack(spacing: 24) {
                Button("Restore purchases") {
                    Task {
                        if await proStore.restore() {
                            sayThanks()
                        }
                    }
                }
                .disabled(proStore.isBusy)
                Link("Terms", destination: termsURL)
                Link("Privacy", destination: privacyURL)
            }
            .font(.footnote)
            .tint(.secondary)
            .frame(minHeight: 44)
        }
    }

    private var buyButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            Task {
                await buyPickedPlan()
            }
        } label: {
            Group {
                if proStore.isBusy {
                    ProgressView()
                        .tint(.white)
                        .accessibilityLabel("Working on it")
                } else {
                    Text("Get Sylly Pro")
                        .font(.headline)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(AppColors.deepBlue)
            .clipShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(pickedPlan == nil || proStore.isBusy)
        .opacity(pickedPlan == nil ? 0.5 : 1)
        .padding(.top, 14)
    }

    // MARK: - Helpers
    private var pickedPlan: Product? {
        if pickedYearly {
            return proStore.yearly
        }
        return proStore.lifetime
    }

    private var terms: String {
        if !pickedYearly {
            return "One payment. Nothing renews."
        }
        guard let yearly = proStore.yearly else {
            return "Renews every year until you cancel."
        }
        return "\(yearly.displayPrice) a year. Renews every year until you cancel."
    }

    private func buyPickedPlan() async {
        guard let plan = pickedPlan else {
            return
        }
        if await proStore.buy(plan) {
            sayThanks()
        }
    }

    // The prices load when Sylly opens. This is for when there was no internet then.
    private func loadPricesIfNeeded() async {
        if proStore.yearly == nil || proStore.lifetime == nil {
            pricesFailed = false
            await proStore.loadPlans()
        }
        pricesFailed = proStore.yearly == nil || proStore.lifetime == nil
    }

    private func sayThanks() {
        // Buying can call this twice, once from the button and once from isPro changing
        if showThanks {
            return
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation {
            showThanks = true
        }
    }
}

// MARK: - Table Row
struct PaywallRow: View {

    // What goes in the Free or Pro box
    enum Box {
        case yes
        case no
        case words(String)

        // What VoiceOver says
        var spoken: String {
            switch self {
            case .yes: return "yes"
            case .no: return "no"
            case .words(let text): return text
            }
        }
    }

    // Larger text needs wider columns, or Free and Pro run into each other
    static func freeWidth(for size: DynamicTypeSize) -> CGFloat {
        if size > .xLarge {
            return 66
        }
        if size == .xLarge {
            return 56
        }
        return 50
    }

    static func proWidth(for size: DynamicTypeSize) -> CGFloat {
        if size > .xLarge {
            return 104
        }
        if size == .xLarge {
            return 92
        }
        return 82
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    let icon: String
    let color: Color
    let name: String
    let free: Box
    let pro: Box

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .padding(.trailing, 11)

            Text(name)
                .font(.subheadline.weight(.medium))
                .padding(.vertical, 6)

            Spacer(minLength: 4)

            box(free, checkColor: ClassInfoColors.pill)
                .foregroundStyle(.secondary)
                .frame(width: PaywallRow.freeWidth(for: typeSize))
            box(pro, checkColor: AppColors.proWords)
                .foregroundStyle(AppColors.proWords)
                .frame(width: PaywallRow.proWidth(for: typeSize))
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)      // bigger breaks the words in half
        .padding(.leading, 12)
        .frame(minHeight: 44)
        .overlay(alignment: .top) {
            Divider()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name). Free: \(free.spoken). Pro: \(pro.spoken).")
    }

    @ViewBuilder
    private func box(_ value: Box, checkColor: Color) -> some View {
        switch value {
        case .yes:
            Image(systemName: "checkmark")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(checkColor)
        case .no:
            Image(systemName: "minus")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        case .words(let text):
            Text(text)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
        }
    }
}

// MARK: - Plan Card
// One of the two plans. The picked one gets a blue outline.
struct PlanCard: View {
    let name: String
    let price: String?      // nil while it loads
    let detail: String
    let badge: String?
    let isPicked: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 1) {
                Text(name)
                    .font(.subheadline.weight(.semibold))
                Text(price ?? "...")
                    .font(.title2.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .foregroundStyle(Color.primary)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color(.secondarySystemGroupedBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay {
                if isPicked {
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(ClassInfoColors.pill, lineWidth: 2.5)
                }
            }
            .overlay(alignment: .top) {
                if let badge {
                    Text(badge)
                        .font(.caption2.weight(.semibold))
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)     // bigger covers "Lifetime"
                        .foregroundStyle(AppColors.proWords)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(AppColors.proGold)
                        .clipShape(Capsule())
                        .offset(y: -11)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

// MARK: - Preview
#Preview("Paywall") {
    PaywallView()
        .environment(ProStore())
}

#Preview("4th scan") {
    PaywallView(onAddByHand: {})
        .environment(ProStore())
}

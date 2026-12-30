//
//  WhatsNewView.swift
//  Sylly
//
//  The pass people see once: a hall pass if they already had Sylly, a visitor pass if they're new.
//

import SwiftUI

struct WhatsNewView: View {

    // MARK: - Properties
    // true = visitor pass, false = hall pass
    var isNewUser: Bool = false

    // What "Scan my syllabus" does. Only the visitor pass has that button.
    var onScan: () -> Void = {}

    // MARK: - Environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    // MARK: - Body
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    // Sylly sits on the card. The picture has empty space under the legs
                    Image(decorative: isNewUser ? "SyllyWaving" : "SyllyProud")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 148)
                        .padding(.bottom, -28)
                        .zIndex(1)

                    if isNewUser {
                        visitorPass
                        whatYouGet
                            .padding(.top, 28)
                    } else {
                        hallPass
                        alsoNew
                            .padding(.top, 28)
                    }

                    // Very large text: the buttons scroll too, or they'd cover the whole screen
                    if typeSize.isAccessibilitySize {
                        bottomPart
                            .padding(.top, 32)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 22)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .background(AppColors.background)
            .safeAreaInset(edge: .bottom) {
                if !typeSize.isAccessibilitySize {
                    bottomPart
                        .padding(.horizontal, 24)
                        .padding(.top, 12)
                        .background(AppColors.background)
                }
            }
            .toolbar(.hidden, for: .navigationBar)      // only the full list needs one
        }
    }

    // MARK: - The Two Passes
    private var hallPass: some View {
        PassCard(
            name: "Hall pass",
            title: "Unlimited scans",
            // \u{2011} is a hyphen that keeps "3-scan" on one line
            message: "You had Sylly before this update, so no 3\u{2011}scan limit.",
            stamp: "Thank you"
        )
    }

    private var visitorPass: some View {
        PassCard(
            name: "Visitor pass",
            title: "\(ScanCounter.freeScans) free scans",
            message: "Hand me a syllabus.\nI got 8 arms for you.",
            stamp: "Welcome"
        )
    }

    // MARK: - What You Get (visitor pass)
    private var whatYouGet: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("What you get")
                .font(.title3)
                .fontWeight(.bold)
                .accessibilityAddTraits(.isHeader)

            WhatsNewRow(icon: "calendar", color: AppColors.primary, name: "Every due date", detail: "From one scan")
            WhatsNewRow(icon: "bell.fill", color: AppColors.color(from: "orange"), name: "Reminders", detail: "Before things are due")
            WhatsNewRow(icon: AppIcons.study, color: AppColors.color(from: "red"), name: "Exam study plans", detail: "Your first one is free")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Also New (hall pass)
    private var alsoNew: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Also new")
                .font(.title3)
                .fontWeight(.bold)
                .accessibilityAddTraits(.isHeader)

            WhatsNewRow(icon: "paintpalette.fill", color: AppColors.primary, name: "A brand new look", detail: "Home, Scan and Calendar")
            WhatsNewRow(icon: "doc.viewfinder", color: AppColors.color(from: "blue"), name: "A smarter scanner", detail: "Dates, grading, late rules and more")
            WhatsNewRow(icon: AppIcons.study, color: AppColors.color(from: "red"), name: "Exam study plans", detail: "Your first one is free")
            WhatsNewRow(icon: "graduationcap.fill", color: AppColors.proGold, iconColor: AppColors.proWords, name: "Sylly Pro", detail: "Canvas, widgets and more")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Buttons
    private var bottomPart: some View {
        VStack(spacing: 4) {
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                if isNewUser {
                    onScan()
                }
                dismiss()
            } label: {
                Text(isNewUser ? "Scan my syllabus" : "Continue")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(AppColors.deepBlue)
                    .clipShape(Capsule())
            }
            .buttonStyle(PressableButtonStyle())

            Group {
                if isNewUser {
                    // Only closes the pass, it doesn't go anywhere
                    Button("Look around first") {
                        dismiss()
                    }
                } else {
                    NavigationLink("See everything new") {
                        EverythingNewView()
                    }
                }
            }
            .font(.subheadline.weight(.semibold))
            .tint(ClassInfoColors.pill)
            .frame(minHeight: 44)
        }
    }
}

// MARK: - Row
struct WhatsNewRow: View {

    let icon: String
    let color: Color
    var iconColor: Color = .white       // dark on gold
    let name: String
    let detail: String

    // MARK: - Body
    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(iconColor)
                .frame(width: 44, height: 44)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 11))

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Pass Card
// Both passes use this, only the words change. Looks like paper, so it stays white in dark mode.
struct PassCard: View {

    let name: String        // e.g. "Hall pass"
    let title: String       // e.g. "Unlimited scans"
    let message: String
    let stamp: String       // e.g. "Thank you"

    private let messageColor = Color(red: 0x3D / 255, green: 0x52 / 255, blue: 0x61 / 255)
    private let stampRed = Color(red: 0xD7 / 255, green: 0x40 / 255, blue: 0x2F / 255)

    // MARK: - Body
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name)
                .font(.subheadline)
                .fontWeight(.bold)
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColors.deepBlue)

            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.title)
                    .fontWeight(.bold)
                    .foregroundStyle(AppColors.proWords)
                    .fixedSize(horizontal: false, vertical: true)

                // Side by side, so the message wraps before it reaches the stamp
                HStack(alignment: .bottom, spacing: 10) {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(messageColor)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    stampView
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 18)
        }
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        .rotationEffect(.degrees(-1.5))
        .accessibilityElement(children: .combine)
    }

    // MARK: - Stamp
    private var stampView: some View {
        Text(stamp)
            .font(.subheadline)
            .fontWeight(.heavy)
            .foregroundStyle(stampRed)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .stroke(stampRed, lineWidth: 2.5)
            }
            .fixedSize()
            .rotationEffect(.degrees(-11))
            .opacity(0.88)
            // Stops growing here, or very large text leaves no room for the message
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

// MARK: - Previews
#Preview("Hall pass") {
    Color.gray
        .sheet(isPresented: .constant(true)) {
            WhatsNewView()
        }
}

#Preview("Visitor pass") {
    Color.gray
        .sheet(isPresented: .constant(true)) {
            WhatsNewView(isNewUser: true)
        }
}

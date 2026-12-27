//
//  ProThanksView.swift
//  Sylly
//
//  The thank you after buying Pro, with a note from me.
//

import SwiftUI

struct ProThanksView: View {

    let onDone: () -> Void

    // MARK: - Body
    var body: some View {
        GeometryReader { screen in
            ScrollView {
                VStack(spacing: 0) {
                    Image(decorative: "SyllyProud")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 280)
                        // The picture has empty space under Sylly
                        .padding(.bottom, -28)

                    Text("Woah, you're Pro!")
                        .font(.title)
                        .fontWeight(.bold)

                    Text("You lock in. I'll be your wingman.")
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)

                    note
                        .padding(.top, 24)
                }
                .padding(.horizontal, 18)
                // Centered, and scrolls when it doesn't fit
                .frame(maxWidth: .infinity, minHeight: screen.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                onDone()
            } label: {
                Text("Let's go")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(AppColors.deepBlue)
                    .clipShape(Capsule())
            }
            .buttonStyle(PressableButtonStyle())
            .padding(.horizontal, 18)
            .padding(.bottom, 12)
        }
        .background(AppColors.background)
    }

    // MARK: - My Note
    // In its own card, so it doesn't sound like Sylly is the one talking
    private var note: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Thank you for supporting Sylly. I built it on my own, and this really helps.")
                .fixedSize(horizontal: false, vertical: true)
            Text("Aryan")
                .fontWeight(.semibold)
        }
        .font(.callout)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Preview
#Preview {
    ProThanksView(onDone: {})
}

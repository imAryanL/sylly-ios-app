//
//  AboutView.swift
//  Sylly
//
//  Sylly's own student ID, hanging on a lanyard. Tap it to flip it, drag it to swing it.
//

import SwiftUI

struct AboutView: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    // MARK: - State Properties
    @State private var isFlipped = false
    @State private var didCopy = false
    @State private var angle: Double = 16          // swings in from the side
    @State private var dropOffset: CGFloat = -620  // starts above the sheet

    private let email = "sylly.feedback@gmail.com"
    private let cardWidth: CGFloat = 256
    private let cardHeight: CGFloat = 416

    // MARK: - Body
    var body: some View {
        VStack(spacing: 0) {
            // On top, so the strap covers the card's edge
            lanyard
                .zIndex(1)
            card
                .padding(.top, -14)
        }
        .gesture(swing)
        .frame(maxHeight: .infinity, alignment: .top)
        .rotationEffect(.degrees(angle), anchor: .top)
        .offset(y: dropOffset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            Text("Tap my card")
                .font(.footnote)
                .foregroundStyle(ClassInfoColors.navy.opacity(0.75))
                .padding(.bottom, 8)
                .accessibilityHidden(true)
        }
        .dynamicTypeSize(.large)        // it's a picture of a card, so the words stay the same size
        .presentationDetents([.height(610)])
        .presentationDragIndicator(.hidden)     // the lanyard hangs right where it would be
        .presentationBackground(ClassInfoColors.card)
        .onAppear {
            dropIn()
        }
    }

    // MARK: - Lanyard
    private var lanyard: some View {
        VStack(spacing: -6) {
            // Extra length above the sheet, so it never shows a gap while it swings
            AppColors.deepBlue
                .frame(width: 30, height: 400)
                .frame(height: 86, alignment: .bottom)

            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.systemGray5))
                .strokeBorder(Color(.systemGray), lineWidth: 4)
                .frame(width: 20, height: 34)
        }
        .accessibilityHidden(true)
    }

    // MARK: - Card
    private var card: some View {
        ZStack {
            front
                .rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
                .opacity(isFlipped ? 0 : 1)
                .animation(.linear(duration: 0.01).delay(flipTime / 2), value: isFlipped)
                .accessibilityHidden(isFlipped)
            back
                .rotation3DEffect(.degrees(isFlipped ? 0 : -180), axis: (x: 0, y: 1, z: 0), perspective: 0.4)
                .opacity(isFlipped ? 1 : 0)
                .animation(.linear(duration: 0.01).delay(flipTime / 2), value: isFlipped)
                .accessibilityHidden(!isFlipped)
        }
        .animation(.easeInOut(duration: flipTime), value: isFlipped)
        .shadow(color: .black.opacity(0.18), radius: 14, y: 10)
        .onTapGesture {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            isFlipped.toggle()
        }
    }

    private var flipTime: Double {
        if reduceMotion {
            return 0
        }
        return 0.5
    }

    // MARK: - Front
    private var front: some View {
        VStack(spacing: 0) {
            Text("Student ID")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .padding(.top, 22)
                .frame(maxWidth: .infinity)
                .frame(height: 64)
                .background(AppColors.deepBlue)
                .overlay(alignment: .top) {
                    // The slot the clip goes through
                    Capsule()
                        .fill(ClassInfoColors.card)
                        .frame(width: 46, height: 10)
                        .padding(.top, 11)
                }

            Image(decorative: "SyllyMain")
                .resizable()
                .scaledToFit()
                .frame(width: 196, height: 196)
                .frame(width: 158, height: 158)
                .background(Color(red: 0xD3 / 255, green: 0xE9 / 255, blue: 0xF5 / 255))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .padding(.top, 16)

            VStack(spacing: 6) {
                line("Name", "Sylly")
                line("Major", "Reading syllabi")
                line("Minor", "Due dates")
                line("Version", AppConfig.version)
            }
            .padding(.top, 16)

            Spacer(minLength: 0)

            barcode
                .padding(.bottom, 18)
        }
        .padding(.horizontal, 0)
        .frame(width: cardWidth, height: cardHeight)
        .background(.white)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Student ID. Name: Sylly. Major: Reading syllabi. Minor: Due dates. Version \(AppConfig.version).")
        .accessibilityHint("Flips the card")
        .accessibilityAddTraits(.isButton)
    }

    private func line(_ title: String, _ value: String) -> some View {
        HStack(spacing: 0) {
            Text(title)
                .foregroundStyle(Color(white: 0.43))
                .frame(width: 70, alignment: .leading)
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(.black)
            Spacer(minLength: 0)
        }
        .font(.subheadline)
        .padding(.horizontal, 24)
    }

    // Just for looks, it doesn't scan
    private var barcode: some View {
        HStack(spacing: 2) {
            ForEach(0..<38, id: \.self) { bar in
                Rectangle()
                    .fill(navy)
                    .frame(width: [3, 1, 4, 2, 1, 5, 2][bar % 7], height: 30)
            }
        }
    }

    // MARK: - Back
    private var back: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("If found, return to Aryan.")
                .font(.title.weight(.bold))
            Text("Dude, I got lost in the syllabi world. Thanks for finding me!")

            Spacer(minLength: 0)

            Text("Got an idea? Tell Aryan.")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.bottom, -4)
            emailButton
        }
        .font(.body)
        .foregroundStyle(.white)
        .padding(.top, 64)
        .padding(.horizontal, 22)
        .padding(.bottom, 24)
        .frame(width: cardWidth, height: cardHeight)
        .background(AppColors.deepBlue)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }

    // Copies the address instead of opening Mail, since not everyone uses the Mail app
    private var emailButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            UIPasteboard.general.string = email
            Task {
                didCopy = true
                try? await Task.sleep(for: .seconds(2))
                didCopy = false
            }
        } label: {
            Text(didCopy ? "Copied!" : email)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(AppColors.deepBlue)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(.white)
                .clipShape(Capsule())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityHint("Copies the email address")
    }

    // The card looks the same in dark mode, like a real one would
    private let navy = Color(red: 0x16 / 255, green: 0x34 / 255, blue: 0x47 / 255)

    // MARK: - Motion
    private func dropIn() {
        if reduceMotion {
            angle = 0
            dropOffset = 0
            return
        }
        withAnimation(.spring(duration: 0.55, bounce: 0.2).delay(0.15)) {
            dropOffset = 0
        }
        // Low damping, so it keeps swinging a few times before it stops
        withAnimation(.interpolatingSpring(stiffness: 38, damping: 3).delay(0.3)) {
            angle = 0
        }
    }

    // Drag sideways to swing it, let go and it swings back
    private var swing: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { drag in
                // Mostly up or down = they're closing the sheet, not swinging the card
                if abs(drag.translation.height) > abs(drag.translation.width) {
                    return
                }
                let wanted = -drag.translation.width / 9
                angle = min(max(wanted, -22), 22)
            }
            .onEnded { drag in
                // The card gets the drag instead of the sheet, so close the sheet ourselves
                if drag.translation.height > 80 && drag.translation.height > abs(drag.translation.width) {
                    dismiss()
                    return
                }
                withAnimation(.interpolatingSpring(stiffness: 38, damping: 3)) {
                    angle = 0
                }
            }
    }
}

// MARK: - Preview
#Preview {
    Text("Settings")
        .sheet(isPresented: .constant(true)) {
            AboutView()
        }
}

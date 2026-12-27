//
//  SplashView.swift
//  Sylly
//
//  The launch animation: Sylly peeks up from the bottom, then pulls the page away to show Home.
//  LaunchScreen.storyboard draws the same first picture while the app loads, so change both together.
//

import SwiftUI

struct SplashView: View {

    @Binding var isFinished: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - State Properties
    @State private var syllyOffset: CGFloat = 0
    @State private var nameSize: CGFloat = 0.6
    @State private var nameOpacity: Double = 0
    @State private var pageOffset: CGFloat = 0
    @State private var pageOpacity: Double = 1

    // MARK: - Body
    var body: some View {
        GeometryReader { screen in
            ZStack {
                ClassInfoColors.card
                    .padding(.top, -60)     // a bit taller, so the dip never shows Home at the top

                Text("Sylly")
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .foregroundStyle(ClassInfoColors.navy)
                    .scaleEffect(nameSize)
                    .opacity(nameOpacity)
                    .position(x: screen.size.width / 2, y: screen.size.height * 0.42)

                // Same size and spot as in LaunchScreen.storyboard
                Image(decorative: "SyllyMain")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 430, height: 430)
                    .position(x: screen.size.width / 2, y: screen.size.height - 40)
                    .offset(y: syllyOffset)
            }
            .offset(y: pageOffset)
            .opacity(pageOpacity)
            .task {
                if reduceMotion {
                    await fadeOnly()
                } else {
                    await playPeek(screenHeight: screen.size.height)
                }
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Animation
    // About a second. Someone who only wants to check a date shouldn't have to wait.
    private func playPeek(screenHeight: CGFloat) async {
        // Step 1: Sylly pops up higher, and the name shows up
        withAnimation(.spring(duration: 0.4, bounce: 0.4)) {
            syllyOffset = -70
            nameSize = 1
            nameOpacity = 1
        }
        try? await Task.sleep(for: .seconds(0.6))

        // Step 2: A small dip, like getting ready to jump
        withAnimation(.easeOut(duration: 0.12)) {
            pageOffset = 24
        }
        try? await Task.sleep(for: .seconds(0.12))

        // Step 3: The whole page goes up, and Home is behind it
        withAnimation(.easeIn(duration: 0.36)) {
            pageOffset = -screenHeight - 40
        }
        try? await Task.sleep(for: .seconds(0.38))
        isFinished = true
    }

    // For people who turned on Reduce Motion in iOS Settings
    private func fadeOnly() async {
        nameSize = 1
        nameOpacity = 1
        try? await Task.sleep(for: .seconds(0.5))
        withAnimation(.easeInOut(duration: 0.3)) {
            pageOpacity = 0
        }
        try? await Task.sleep(for: .seconds(0.3))
        isFinished = true
    }
}

// MARK: - Preview
#Preview {
    SplashView(isFinished: .constant(false))
}

//
//  SplashView.swift
//  Sylly
//
//  The launch animation: Sylly looks at you, blinks once, and fades into Home.
//  LaunchScreen.storyboard draws the same first picture while the app loads, so change both together.
//

import SwiftUI

struct SplashView: View {

    @Binding var isFinished: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - State Properties
    @State private var eyesClosed = false
    @State private var syllySize: CGFloat = 1
    @State private var syllyOpacity: Double = 1
    @State private var pageOpacity: Double = 1

    // MARK: - Body
    var body: some View {
        GeometryReader { screen in
            let middle = CGPoint(x: screen.size.width / 2, y: screen.size.height / 2)

            ZStack {
                ClassInfoColors.card

                // Same sizes and spots as in LaunchScreen.storyboard
                sylly
                    .scaleEffect(syllySize)
                    .opacity(syllyOpacity)
                    .position(x: middle.x, y: middle.y - 62)

                // A picture, because the launch screen can't use the rounded font
                Image(decorative: "SyllyName")
                    .opacity(syllyOpacity)
                    .position(x: middle.x, y: middle.y + 121)
            }
            .opacity(pageOpacity)
            .task {
                await waitUntilReady()

                if reduceMotion {
                    await fadeOnly()
                } else {
                    await playBlink()
                }
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Sylly
    private var sylly: some View {
        ZStack {
            Image(decorative: "SyllyMain")
                .resizable()
                .scaledToFit()
                .frame(width: 330, height: 330)

            // Right on top of each eye in the picture
            eyelid
                .offset(x: -42, y: -19)
            eyelid
                .offset(x: 42, y: -19)
        }
    }

    // A circle in Sylly's blue that slides down over the eye, with a curved line for the closed eye
    private var eyelid: some View {
        ZStack {
            Circle()
                .fill(Color(red: 112 / 255, green: 178 / 255, blue: 212 / 255))
            Circle()
                .trim(from: 0.08, to: 0.42)     // only the bottom part of the circle
                .stroke(Color(red: 0.13, green: 0.13, blue: 0.13), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .frame(width: 30, height: 30)
        }
        .frame(width: 46, height: 46)
        .scaleEffect(x: 1, y: eyesClosed ? 1 : 0, anchor: .top)
    }

    // MARK: - Wait for Loading
    // Home loads behind this screen, and moving during that looks choppy.
    // A short nap that takes too long means the phone is still busy.
    private func waitUntilReady() async {
        var smoothNaps = 0
        var totalNaps = 0

        // 5 good naps in a row = ready. Never more than 100, so nobody gets stuck here.
        while smoothNaps < 5 && totalNaps < 100 {
            let start = Date()
            try? await Task.sleep(for: .seconds(0.016))
            let napTime = Date().timeIntervalSince(start)

            if napTime < 0.03 {
                smoothNaps += 1
            } else {
                smoothNaps = 0
            }
            totalNaps += 1
        }
    }

    // MARK: - Animation
    // About a second. Someone who only wants to check a date shouldn't have to wait.
    private func playBlink() async {
        // iOS is still fading out its own picture, and the open eyes would show through the blink
        try? await Task.sleep(for: .seconds(0.25))

        // Step 1: Close the eyes, and keep them closed for a moment
        withAnimation(.easeInOut(duration: 0.1)) {
            eyesClosed = true
        }
        try? await Task.sleep(for: .seconds(0.25))

        // Step 2: Open them again
        withAnimation(.easeInOut(duration: 0.12)) {
            eyesClosed = false
        }
        try? await Task.sleep(for: .seconds(0.18))

        // Step 3: Sylly fades out first, then the page, so the name never sits on top of Home
        withAnimation(.easeIn(duration: 0.17)) {
            syllySize = 1.15
            syllyOpacity = 0
        }
        withAnimation(.easeInOut(duration: 0.22).delay(0.09)) {
            pageOpacity = 0
        }
        try? await Task.sleep(for: .seconds(0.33))
        isFinished = true
    }

    // For people who turned on Reduce Motion in iOS Settings
    private func fadeOnly() async {
        try? await Task.sleep(for: .seconds(0.3))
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

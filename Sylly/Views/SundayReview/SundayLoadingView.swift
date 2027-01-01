//
//  SundayLoadingView.swift
//  Sylly
//
//  Shows while Sylly writes the Sunday Review. The top is the same as the cover.
//

import SwiftUI

struct SundayLoadingView: View {

    // MARK: - Properties
    let date: Date

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isLeaning = false

    // MARK: - Body
    var body: some View {
        VStack(spacing: 0) {
            NewspaperTop(date: date)

            Spacer()

            Image(decorative: "SyllyReporter")
                .resizable()
                .scaledToFit()
                .frame(height: 280)
                .rotationEffect(.degrees(isLeaning ? 2 : -2), anchor: .bottom)

            Text("Writing your Sunday Review...")
                .font(.system(.title2, design: .serif))
                .fontWeight(.bold)
                .multilineTextAlignment(.center)
                .padding(.top, 20)

            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(AppColors.ink)
        .background(AppColors.paper)
        .onAppear {
            // Reduce Motion: Sylly stays still
            if reduceMotion {
                return
            }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                isLeaning = true
            }
        }
    }
}

#Preview {
    SundayLoadingView(date: Date())
}

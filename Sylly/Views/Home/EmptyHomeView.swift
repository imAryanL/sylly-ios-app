//
//  EmptyHomeView.swift
//  Sylly
//
//  Created by aryan on 1/26/26.
//

import SwiftUI

struct EmptyHomeView: View {

    // MARK: - Navigation
    // Binding to navigation state
    @Binding var navigationState: NavigationState

    // MARK: - Body
    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            // First screen after install — a starting point, not an empty state.
            Image("SyllyWaving")
                .resizable()
                .scaledToFit()
                .frame(width: 180, height: 180)

            // Nav title already says Sylly.
            Text("What's up, let's get started")
                .font(.title2)
                .fontWeight(.semibold)
                .multilineTextAlignment(.center)

            // Says what they get, not just what to tap.
            Text("Scan your syllabus and I'll find your assignments and due dates.")
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Spacer()

            // MARK: - Scan Button
            // Navigate to scanning state when tapped
            Button(action: {
                navigationState = .scanning
            }) {
                Text("Scan your syllabus")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(AppColors.primary)
                    // Stays round at any height, unlike a fixed radius.
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 40)
            .padding(.bottom, 40)
        }
        .background(AppColors.background)
    }
}

// MARK: - Preview
#Preview {
    EmptyHomeView(navigationState: .constant(.home))
}

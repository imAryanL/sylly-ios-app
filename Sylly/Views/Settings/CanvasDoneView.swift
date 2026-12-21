//
//  CanvasDoneView.swift
//  Sylly
//
//  Last screen of connecting Canvas. Shows how many assignments were synced.
//

import SwiftUI

struct CanvasDoneView: View {

    // MARK: - Input
    let assignmentCount: Int

    // MARK: - Environment
    @Environment(\.dismiss) private var dismiss

    // MARK: - Body
    var body: some View {
        VStack(spacing: 12) {
            Spacer()

            // MARK: - Octo Icon
            Image("SyllyPhone")
                .resizable()
                .scaledToFit()
                .frame(width: 200, height: 200)

            // MARK: - Heading
            Text(headingText)
                .font(.title.bold())
                .multilineTextAlignment(.center)

            // MARK: - Subtitle
            Text("After this, new assignments and date changes will show up on their own.")
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
        // MARK: - Done Button
        // Pinned like Connect and Import
        .safeAreaInset(edge: .bottom) {
            Button {
                // Closes the whole sheet
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(AppColors.primary)
                    .clipShape(Capsule())
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(Color(.systemGroupedBackground))
        }
    }

    // MARK: - Heading Text
    // "Synced" and not "added", since scanned ones get linked instead of copied
    private var headingText: String {
        if assignmentCount == 1 {
            return "1 assignment synced\nfrom Canvas"
        }
        return "\(assignmentCount) assignments synced\nfrom Canvas"
    }
}

#Preview {
    CanvasDoneView(assignmentCount: 10)
}

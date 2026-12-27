//
//  EmptyScheduleView.swift
//  Sylly
//
//  Shows on Calendar when nothing is due from the picked day on.
//

import SwiftUI

struct EmptyScheduleView: View {
    // Off when Sylly's message is already on the screen
    var showMascot: Bool = true

    // MARK: - Body
    var body: some View {
        VStack(spacing: 16) {
            if showMascot {
                Image("SyllyRelaxed")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 140, height: 140)   // small enough to fit under the calendar
            }

            Text("Nothing coming up")
                .font(.title2)
                .fontWeight(.semibold)

            // Never claim they are caught up, something can still be overdue
            Text("When something is due, you'll see it here.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, showMascot ? 24 : 8)
        .padding(.bottom, 24)
    }
}

// MARK: - Preview
#Preview {
    EmptyScheduleView()
}

#Preview("Without Sylly") {
    EmptyScheduleView(showMascot: false)
}

//
//  SyllyMessage.swift
//  Sylly
//
//  A short note from Sylly at the top of Calendar.
//

import SwiftUI

struct SyllyMessage: View {
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 12) {
            Image(decorative: "SyllyPhone")
                .resizable()
                .scaledToFit()
                .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.callout)
                    .fontWeight(.bold)
                Text(detail)
                    .font(.footnote)
            }
            .foregroundColor(ClassInfoColors.navy)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(ClassInfoColors.card)
        .cornerRadius(18)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Preview
#Preview {
    SyllyMessage(title: "2 exams in the next 7 days", detail: "Calculus III is first, on Monday.")
        .padding()
}

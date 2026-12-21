//
//  EmptyCourseView.swift
//  Sylly
//
//  Shown when a course has no assignments at all (finished ones still show in Completed).
//

import SwiftUI

struct EmptyCourseView: View {
    var body: some View {
        VStack(spacing: 16) {
            Spacer()

            Image("SyllyMain")
                .resizable()
                .scaledToFit()
                .frame(width: 200, height: 200)

            Text("No assignments yet")
                .font(.title2)
                .fontWeight(.semibold)

            Text("Add one from the ••• menu\nat the top of this page")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview {
    EmptyCourseView()
}

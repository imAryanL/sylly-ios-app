//
//  SundayOfflineView.swift
//  Sylly
//
//  Shows when Sylly couldn't write the Sunday Review. They still see what's due.
//

import SwiftUI

struct SundayOfflineView: View {

    // MARK: - Properties
    let message: String         // why it couldn't be written
    let date: Date
    let due: [Assignment]
    let onTryAgain: () -> Void

    // MARK: - Body
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                newspaper
                SundayWeekList(date: date, due: due)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            SundayBottomButton(title: "Try again", action: onTryAgain)
        }
    }

    // MARK: - Newspaper
    private var newspaper: some View {
        VStack(alignment: .leading, spacing: 14) {
            NewspaperTop(date: date)
            Text(fullMessage)
                .font(.system(.title3, design: .serif))
        }
        .padding(20)
        .foregroundStyle(AppColors.ink)
        .background(AppColors.paper)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .shadow(color: .black.opacity(0.13), radius: 6, y: 2)
    }

    // Nothing due = there's no list to talk about
    private var fullMessage: String {
        if due.isEmpty {
            return message
        }
        return message + " Here's your week until then."
    }
}

#if DEBUG
#Preview {
    SundayOfflineView(message: "I need the internet to write this one.", date: Date(), due: [], onTryAgain: {})
        .background(AppColors.background)
}
#endif

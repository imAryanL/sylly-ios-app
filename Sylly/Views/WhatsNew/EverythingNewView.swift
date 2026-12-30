//
//  EverythingNewView.swift
//  Sylly
//
//  The full list of what's new. Opens from the hall pass and from Settings.
//

import SwiftUI

struct EverythingNewView: View {

    // MARK: - Body
    var body: some View {
        List {
            Section("Free for everyone") {
                EverythingNewRow(icon: AppIcons.study, color: AppColors.color(from: "red"), name: "Exam study plans", detail: "Your first one is free")
                EverythingNewRow(icon: "hand.draw.fill", color: AppColors.color(from: "orange"), name: "Study guides", detail: "Typed or handwritten")
                EverythingNewRow(icon: "square.and.arrow.up", color: AppColors.color(from: "green"), name: "Share a class", detail: "Send friends a one-page PDF")
                EverythingNewRow(icon: "square.and.pencil", color: .gray, name: "Add a class by hand", detail: "No syllabus needed")
                EverythingNewRow(icon: "book.fill", color: AppColors.color(from: "purple"), name: "Today on Home", detail: "What to study today")
                EverythingNewRow(icon: "bell.fill", color: AppColors.color(from: "orange"), name: "Notification switches", detail: "Turn on only what you want")
            }

            Section("Better than before") {
                EverythingNewRow(icon: "doc.viewfinder", color: AppColors.color(from: "blue"), name: "A smarter scanner", detail: "Dates, grading, late rules and more")
                EverythingNewRow(icon: "paintpalette.fill", color: AppColors.primary, name: "A brand new look", detail: "Home, Scan and Calendar")
                EverythingNewRow(icon: "house.fill", color: .gray, name: "Hold a class on Home", detail: "Edit or delete it")
            }

            // Gold means Pro, with dark icons on it
            Section("Sylly Pro") {
                EverythingNewRow(icon: "graduationcap.fill", color: AppColors.proGold, iconColor: AppColors.proWords, name: "Canvas", detail: "New assignments show up on their own")
                EverythingNewRow(icon: "square.grid.2x2.fill", color: AppColors.proGold, iconColor: AppColors.proWords, name: "Widgets", detail: "What's due next, at a glance")
                EverythingNewRow(icon: "calendar.badge.clock", color: AppColors.proGold, iconColor: AppColors.proWords, name: "Sunday Review", detail: "Every Sunday at 6PM, see what's due")
                EverythingNewRow(icon: AppIcons.study, color: AppColors.proGold, iconColor: AppColors.proWords, name: "More study plans", detail: "One for every exam")
            }

            Section("Just for fun") {
                EverythingNewRow(icon: "person.text.rectangle.fill", color: AppColors.primary, name: "My student ID", detail: "In Settings, under About Sylly")
            }
        }
        .navigationTitle("Everything new")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Row
struct EverythingNewRow: View {

    let icon: String
    let color: Color
    var iconColor: Color = .white       // dark on gold
    let name: String
    let detail: String

    // MARK: - Body
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(iconColor)
                .frame(width: 32, height: 32)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 7))

            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.callout)
                    .fontWeight(.semibold)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Preview
#Preview {
    NavigationStack {
        EverythingNewView()
    }
}

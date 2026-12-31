//
//  Constants.swift
//  Sylly
//

import SwiftUI

// MARK: - App Colors
struct AppColors {
    // Primary brand color (from Assets)
    static let primary = Color("BrandPrimary")

    // Darker blue for big cards, so white text is easy to read. Same in dark mode
    static let deepBlue = Color(red: 0x2A / 255, green: 0x71 / 255, blue: 0x99 / 255)

    // Even darker, for blue classes in the Sunday Review
    static let reviewBlue = Color(red: 0x1E / 255, green: 0x59 / 255, blue: 0x7B / 255)

    // Gold means Pro, everywhere in the app. Same in dark mode, with dark words on it
    static let proGold = Color(red: 0xDD / 255, green: 0xB2 / 255, blue: 0x43 / 255)
    static let proWords = Color(red: 0x12 / 255, green: 0x29 / 255, blue: 0x3A / 255)

    // The Sunday Review's newspaper: warm white paper, dark ink. Same in dark mode
    static let paper = Color(red: 0xFC / 255, green: 0xFB / 255, blue: 0xF7 / 255)
    static let ink = Color(red: 0x19 / 255, green: 0x19 / 255, blue: 0x19 / 255)

    // Background colors
    static let background = Color(.systemGroupedBackground)

    // MARK: - Color from String
    // Converts a color name string (stored in the database) to an actual SwiftUI Color.
    // Used everywhere a course's color needs to be displayed.
    // This is the SINGLE source of truth — don't duplicate this elsewhere!
    static func color(from name: String) -> Color {
        switch name.lowercased() {
        case "brandprimary": return Color("BrandPrimary")
        case "red": return .red
        case "green": return .green
        case "orange": return .orange
        case "blue": return Color("ICON_Blue")
        case "pink": return Color("ICON_Pink")
        case "purple": return Color("ICON_Purple")
        case "yellow": return Color(red: 0xD0 / 255, green: 0x9A / 255, blue: 0x00 / 255)   // gold, white text is hard to read on real yellow
        case "black": return .black
        case "gray": return .gray
        default: return Color("BrandPrimary")
        }
    }

    // MARK: - Tile Color
    // Same colors, but a black tile would disappear on the black background in dark mode
    static func tileColor(from name: String, isDark: Bool) -> Color {
        if name.lowercased() == "black" && isDark {
            return Color(.systemGray5)
        }
        return color(from: name)
    }

    // MARK: - Color for a New Course
    // The order new courses get their color in
    static let newCourseColors = ["brandprimary", "red", "green", "purple", "orange", "blue", "pink", "yellow", "gray", "black"]

    // Picks the color used the least, so a new course doesn't match one you already have
    static func nextCourseColor(for courses: [Course]) -> String {
        var bestColor = "brandprimary"
        var lowestCount = Int.max

        for colorName in newCourseColors {
            // Step 1: Count the courses that already have this color
            var count = 0
            for course in courses {
                if course.color.lowercased() == colorName {
                    count += 1
                }
            }

            // Step 2: Keep it if it's used less than the best one so far
            if count < lowestCount {
                bestColor = colorName
                lowestCount = count
            }
        }
        return bestColor
    }
}

// MARK: - SF Symbols for Courses
struct AppIcons {   // icons that will be used in this app for courses 
    static let courseIcons: [String] = [
        "book.closed.fill",           // Book/Reading
        "brain.head.profile",         // Psychology/AI
        "function",                   // Math f(x)
        "flask.fill",                 // Chemistry/Science
        "laptopcomputer",             // Computer Science
        "lightbulb.fill",             // Ideas/General
        "puzzlepiece.fill",           // Problem Solving
        "globe.americas.fill",        // Geography/World
        "text.book.closed.fill",      // Literature
        "bubble.left.fill",           // Communications/Language
        "music.note",                 // Music
        "gearshape.fill",             // Engineering
        "chart.bar.fill",             // Statistics/Business
        "briefcase.fill",             // Business
        "building.columns.fill",      // History/Government
        "newspaper.fill",             // Journalism/News
        "video.fill",                 // Film/Video
        "theatermasks.fill",          // Theater/Drama
        "stethoscope",                // Health/Medical
        "leaf.fill",                  // Biology/Nature
        "figure.run",                 // Physical Education
        "banknote.fill",              // Finance/Accounting
        "wrench.and.screwdriver.fill", // Shop/Engineering
        "bolt.fill",                  // Electrical/Physics
        "pill.fill",                  // Pharmacy/Health
        

        
        // Page 2 (25 icons)
        "star.fill",                  // General/Favorite
        "camera.fill",                // Photography
        "creditcard.fill",            // Finance/Economics
        "paintpalette.fill",          // Art
        "pencil.and.outline",         // Writing
        "graduationcap.fill",         // Education
        "atom",                       // Physics
        "heart.fill",                 // Health/Wellness
        "pencil.line",                // Writing/English
        "sportscourt.fill",           // Physical Education
        "plus.forwardslash.minus",    // Math/Calculator
        "allergens",                 // Biology/Lab Science
        "scalemass.fill",             // Physics/Measurements
        "cpu.fill",                   // Computer Hardware
        "network",                    // Networking/IT
        "dollarsign.circle.fill",     // Economics/Money
        "person.3.fill",              // Sociology/Groups
        "waveform.path.ecg",          // Biology/Health
        "testtube.2",                 // Lab Science
        "books.vertical.fill",        // Library/Research
        "doc.text.fill",              // Research/Documents
        "square.and.pencil",          // Essay/Notes
        "quote.bubble.fill",          // Speech/Debate
        "clock.fill",                 // History/Time
        "map.fill",                   // Geography/Maps
    ]
        
    // Tab bar icons
    static let homeTab = "house.fill"
    static let scanTab = "doc.viewfinder"
    static let calendarTab = "calendar"
    
    // Common UI icons
    static let settings = "gearshape"
    static let chevronRight = "chevron.right"
    static let chevronLeft = "chevron.left"
    static let checkmark = "checkmark.circle.fill"
    static let circle = "circle"
    static let trash = "trash"
    static let camera = "camera.fill"
    static let photo = "photo"
    static let close = "xmark"
    static let sparkles = "sparkles"
    static let study = "highlighter"   // study plans, sessions and reminders
}

// MARK: - App Config
struct AppConfig {
    // App is live on the App Store (approved 2026-03-05)
    static let isOnAppStore = true

    // Read from the bundle so the footer follows the version I set in Xcode.
    // It was hardcoded to 1.0.0 and stayed wrong through four releases.
    static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
}

//
//  ScannerView.swift
//  Sylly
//
//  This view lets users scan their syllabus using Apple's
//  multi-page document scanner or pick from photo library
//

import SwiftUI
import VisionKit
import PhotosUI
import PDFKit                  // Convert PDF pages → images
import UniformTypeIdentifiers  // UTType.pdf for file picker filter
import UIKit                   // For haptic feedback

// Syllabi run 2–10 pages. Past this it's a course packet, and rendering every
// page at 2x will exhaust memory long before it finds anything useful.
// Applies to both PDF import and photo selection.
let maxImportPages = 20

// Study guides can run longer. A real one from a professor was 22 pages.
let maxStudyGuidePages = 30

struct ScannerView: View {

    // MARK: - Navigation
    // Single binding to control entire navigation
    @Binding var navigationState: NavigationState

    // MARK: - State Properties
    @State private var showDocumentScanner = false  // Shows Apple's multi-page scanner
    @State private var showPhotoLibrary = false     // Shows photo picker (multi-select)
    @State private var showFilePicker = false       // Shows Files app picker for PDFs
    @State private var showAddCourse = false        // Shows the New course sheet
    @State private var newCourse: Course?           // The course just added by hand, opens its page
    @State private var capturedPages: [ScannedPage]   // All scanned/selected/imported pages
    @State private var selectedPage = 0             // Which page the carousel is showing
    @State private var showRescanAlert = false      // Confirms throwing away every page
    @State private var showImportError = false      // True when photos or a PDF couldn't be brought in
    @State private var importErrorMessage = ""

    // previewImages only exists so the canvas can open on the preview screen.
    // The app always calls this with no images.
    init(navigationState: Binding<NavigationState>, previewImages: [UIImage] = []) {
        self._navigationState = navigationState

        var pages: [ScannedPage] = []
        for image in previewImages {
            pages.append(ScannedPage(image: image))
        }
        self._capturedPages = State(initialValue: pages)
    }

    // MARK: - Body
    var body: some View {
        NavigationStack {
            Group {
                if capturedPages.isEmpty {
                    // No images yet — show the 3 import option cards
                    launchPadView
                } else {
                    // Images captured — show preview with Rescan/Continue
                    previewView
                }
            }
            .navigationTitle(scannerTitle)
            .navigationBarTitleDisplayMode(capturedPages.isEmpty ? .large : .inline)
            .toolbar {
                // Delete lives in the bar, not stuck on the page itself.
                if !capturedPages.isEmpty {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(role: .destructive) {
                            deleteCurrentPage()
                        } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
            }
            .background(AppColors.background)
            // Opens when newCourse is set. Going back sets it to nil again.
            .navigationDestination(item: $newCourse) { course in
                CourseDetailView(course: course, navigationState: $navigationState)
            }
            // Rescan drops every page, so this is the one worth confirming.
            .confirmationDialog(
                "Discard \(capturedPages.count) page\(capturedPages.count == 1 ? "" : "s")?",
                isPresented: $showRescanAlert,
                titleVisibility: .visible
            ) {
                Button("Discard", role: .destructive) {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    capturedPages = []
                    // The carousel points at a page that no longer exists unless this resets too.
                    selectedPage = 0
                }
                Button("Cancel", role: .cancel) { }
            }
        }

        // Leaving the tab closes the course page, so Scan always opens on its cards
        .onDisappear {
            newCourse = nil
        }

        // MARK: - Reset After Flow Completes
        // When the user finishes the scan pipeline (Success → Home),
        // clear the captured images so the Launch Pad shows again.
        // Check navigationState.isHome instead of the enum directly
        // because NavigationState can't easily conform to Equatable
        // (it carries complex types like [UIImage] and Course).
        .onChange(of: navigationState.isHome) { _, isHome in
            if isHome {
                capturedPages = []
                selectedPage = 0
            }
        }

        // MARK: - Document Scanner Sheet
        // Apple's built-in multi-page scanner (like in Notes app)
        .fullScreenCover(isPresented: $showDocumentScanner) {
            DocumentScannerView(scannedPages: $capturedPages)
                .ignoresSafeArea()
        }

        // MARK: - Photo Library Sheet
        // Multi-select photo picker for syllabus screenshots
        .sheet(isPresented: $showPhotoLibrary) {
            PhotoLibraryPicker(
                capturedPages: $capturedPages,
                errorMessage: $importErrorMessage,
                showError: $showImportError
            )
        }

        // MARK: - Import Failure
        // Shared by the photo picker, the PDF picker, and the page cap on Continue.
        // Title stays vague on purpose — it covers "couldn't load" and "too many".
        .alert("Check your pages", isPresented: $showImportError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(importErrorMessage)
        }

        // MARK: - Add Course Sheet
        .sheet(isPresented: $showAddCourse) {
            AddCourseSheet(onAdded: { course in
                newCourse = course
            })
        }

        // MARK: - File Picker Sheet
        // Opens the Files app so users can pick a PDF syllabus
        .sheet(isPresented: $showFilePicker) {
            FilePicker(
                capturedPages: $capturedPages,
                errorMessage: $importErrorMessage,
                showError: $showImportError
            )
        }
    }

    // MARK: - Add Course Row
    // For adding a course by hand. Lighter than the blue cards, since it isn't a scan.
    private var addCourseRow: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            showAddCourse = true
        } label: {
            HStack(spacing: 12) {
                Image(decorative: "SyllyUmbrella")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 50, height: 50)
                    // White in dark mode too, so the navy umbrella shows
                    .background(Color.white)
                    .cornerRadius(10)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Can't upload your syllabus?")
                        .font(.headline)
                        .foregroundColor(.primary)
                    Text("Add a course manually")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                Image(systemName: AppIcons.chevronRight)
                    .foregroundColor(.gray)
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 16)
            .background(Color(UIColor.secondarySystemBackground))
            .cornerRadius(14)
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(UIColor.systemBackground))
    }

    // MARK: - Launch Pad View
    // Three cards that let the user choose how to import their syllabus
    private var launchPadView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {

                // Subtitle explaining what this screen does
                Text("Scan your syllabus or import a file")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .padding(.horizontal)

                // Card 1: Scan Document (opens the camera scanner)
                // Hidden on Mac — no document camera there, and creating the
                // scanner without this check crashes the app.
                if VNDocumentCameraViewController.isSupported {
                    scannerCard(
                        icon: "doc.viewfinder",
                        shade: -0.10,
                        title: "Scan Document",
                        description: "Use your camera to scan pages"
                    ) {
                        showDocumentScanner = true
                    }
                }

                // Card 2: Photo Library (pick photos from your library)
                scannerCard(
                    icon: "photo.on.rectangle",
                    shade: -0.05,
                    title: "Photo Library",
                    description: "Select photos from your library"
                ) {
                    showPhotoLibrary = true
                }

                // Card 3: Import PDF (pick a PDF from Files app)
                scannerCard(
                    icon: "doc.richtext",
                    shade: 0,
                    title: "Import PDF",
                    description: "Import a PDF from Files"
                ) {
                    showFilePicker = true
                }
            }
            .padding(.vertical)
        }
        .background(Color(UIColor.systemBackground))
        // Pinned above the tab bar, so it shows on every iPhone size
        .safeAreaInset(edge: .bottom, spacing: 0) {
            addCourseRow
        }
    }

    // MARK: - Scanner Card Helper
    // Builds one vertical card — icon on top, title + description below
    // Reusable helper — called 3 times with different values instead of copy-pasting
    // shade darkens the brand colour. Only darker — white text needs the contrast.
    private func scannerCard(
        icon: String,
        shade: Double,
        title: String,
        description: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            // Haptic feedback — medium impact vibration when pressed
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            action()
        } label: {
            VStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 48))
                    .foregroundColor(.white)
                    .frame(width: 60, height: 60)

                VStack(spacing: 4) {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                    Text(description)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.85))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
            // Gradient sits under the content so it doesn't wash out the text.
            .background(
                ZStack {
                    AppColors.primary.brightness(shade)
                    // The dark bottom is what reads as curved, not just lit.
                    LinearGradient(
                        stops: [
                            .init(color: Color.white.opacity(0.32), location: 0.0),
                            .init(color: Color.clear, location: 0.55),
                            .init(color: Color.black.opacity(0.12), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            )
            .cornerRadius(14)
        }
        // Custom style handles the scale + opacity press animation
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal)
    }

    // "1 of 3" while reviewing pages, the screen name otherwise.
    private var scannerTitle: String {
        if capturedPages.isEmpty {
            return "Scan"
        }
        return "\(selectedPage + 1) of \(capturedPages.count)"
    }

    // Removes the page on screen, then keeps the carousel on a page that still exists.
    private func deleteCurrentPage() {
        guard capturedPages.indices.contains(selectedPage) else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        withAnimation(.snappy) {
            // remove(at:) hands back the page it deleted, and nothing needs it.
            _ = capturedPages.remove(at: selectedPage)
        }

        if selectedPage >= capturedPages.count {
            selectedPage = max(capturedPages.count - 1, 0)
        }
    }

    // MARK: - Preview View
    // Shows captured images in a swipeable carousel with Rescan/Continue buttons
    private var previewView: some View {
        VStack(spacing: 0) {

            // Swipeable carousel of all scanned/selected images
            TabView(selection: $selectedPage) {
                ForEach(Array(capturedPages.enumerated()), id: \.offset) { index, page in
                    Image(uiImage: page.image)
                        .resizable()
                        .scaledToFit()
                        .padding(10)
                        .background(Color(UIColor.secondarySystemGroupedBackground))
                        .cornerRadius(12)
                        .shadow(color: .black.opacity(0.05), radius: 5)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 8)
                        .tag(index)
                }
            }
            // White dots that enable moving previews
            .tabViewStyle(.page(indexDisplayMode: .automatic))
            // The dots are built for photos, so they vanish on a light background.
            // The pill is a system material, so it adapts in both modes on its own.
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .frame(maxHeight: .infinity)

            // Continue is what happens nearly every time, so it gets the width.
            VStack(spacing: 12) {
                // Continue — sends images to OCR/Claude pipeline
                Button(action: {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()

                    // Last gate before we spend money and memory on these pages.
                    // The document scanner has no page limit of its own, so this is
                    // the only place all three import paths are guaranteed to pass.
                    if capturedPages.count > maxImportPages {
                        let extra = capturedPages.count - maxImportPages
                        importErrorMessage = "Sylly reads up to \(maxImportPages) pages. Remove \(extra) with the trash button."
                        showImportError = true
                        return
                    }

                    navigationState = .loading(capturedPages)
                }) {
                    Text("Continue")
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(AppColors.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(PressableButtonStyle())

                // Rescan — throws away every page, so it is quiet and confirmed
                Button(action: {
                    showRescanAlert = true
                }) {
                    Text("Rescan")
                        .font(.body)
                        .foregroundColor(AppColors.primary)
                        .padding(.vertical, 6)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .padding(.top, 12)
        }
    }
}

// MARK: - Document Scanner (UIKit Wrapper)
// Wraps Apple's VNDocumentCameraViewController for multi-page scanning
// This is the same scanner used in the Notes app
struct DocumentScannerView: UIViewControllerRepresentable {
    // Store all scanned pages
    @Binding var scannedPages: [ScannedPage]
    // Ability to close the scanner
    @Environment(\.dismiss) private var dismiss

    // Step 1: Create the scanner
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let scanner = VNDocumentCameraViewController()
        // Connect scanner to Coordinator so it can send events back
        scanner.delegate = context.coordinator
        return scanner
    }

    // Step 2: Update scanner (not needed, leave empty)
    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    // Step 3: Create the event listener
    func makeCoordinator() -> Coordinator {
        // Pass 'self' so Coordinator can talk back to this view
        Coordinator(self)
    }

    // Handles scanner events (like when user scans pages)
    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        // Reference back to SwiftUI view
        let parent: DocumentScannerView

        init(_ parent: DocumentScannerView) {
            self.parent = parent
        }

        // User tapped "Save" - extract all scanned pages
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            var pages: [ScannedPage] = []
            // Get each page from the scan
            for pageIndex in 0..<scan.pageCount {
                pages.append(ScannedPage(image: shrinkPhoto(scan.imageOfPage(at: pageIndex))))
            }
            // Send all pages back to SwiftUI
            parent.scannedPages = pages
            // Close the scanner
            parent.dismiss()
        }

        // Scanning failed - just close
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            print("Document scan failed: \(error.localizedDescription)")
            parent.dismiss()
        }

        // User tapped "Cancel" - close
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.dismiss()
        }
    }
}

// MARK: - Shrink a Photo
// Phone photos are much bigger than Sylly needs to read text, and 30 of them use too much memory.
// nonisolated = photos load in the background, so this has to work there too
nonisolated func shrinkPhoto(_ photo: UIImage) -> UIImage {
    // Goes by the short side, so a really long screenshot stays readable
    let biggestShortSide: CGFloat = 1800
    let shortSide = min(photo.size.width, photo.size.height)

    // Already small enough
    if shortSide <= biggestShortSide {
        return photo
    }

    let amount = biggestShortSide / shortSide
    let newSize = CGSize(width: photo.size.width * amount, height: photo.size.height * amount)

    // If iOS can't shrink it, the big one still works
    guard let smallPhoto = photo.preparingThumbnail(of: newSize) else {
        return photo
    }
    return smallPhoto
}

// MARK: - Photo Library Picker (Multi-Select)
// Wraps Apple's PHPickerViewController for selecting multiple photos at once
// Great for when students have multiple screenshots of their syllabus
struct PhotoLibraryPicker: UIViewControllerRepresentable {
    // true = picking a study guide, which can have more pages
    var isStudyGuide: Bool = false
    // Store all selected photos
    @Binding var capturedPages: [ScannedPage]
    // Message + flag for the shared import alert on ScannerView
    @Binding var errorMessage: String
    @Binding var showError: Bool
    // Ability to close the picker
    @Environment(\.dismiss) private var dismiss

    // Step 1: Create the photo picker
    func makeUIViewController(context: Context) -> PHPickerViewController {
        // Set up the picker configuration
        var config = PHPickerConfiguration()
        config.filter = .images          // Only show images (no videos)
        config.selectionLimit = isStudyGuide ? maxStudyGuidePages : maxImportPages  // Picker itself blocks going over
        // .current is fine — HEIC loads on device. It only fails in the Simulator,
        // which can't produce a HEIC representation. Don't "fix" this again.
        config.preferredAssetRepresentationMode = .current

        let picker = PHPickerViewController(configuration: config)
        // Connect picker to Coordinator so it can send events back
        picker.delegate = context.coordinator
        return picker
    }

    // Step 2: Update picker (not needed, leave empty)
    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}

    // Step 3: Create the event listener
    func makeCoordinator() -> Coordinator {
        // Pass 'self' so Coordinator can talk back to this view
        Coordinator(self)
    }

    // Handles picker events (like when user selects photos)
    class Coordinator: NSObject, PHPickerViewControllerDelegate {
        // Reference back to SwiftUI view
        let parent: PhotoLibraryPicker

        init(_ parent: PhotoLibraryPicker) {
            self.parent = parent
        }

        // User tapped "Add" - load all selected photos asynchronously
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            // If user cancelled (no selections), just close
            guard !results.isEmpty else {
                parent.dismiss()
                return
            }

            // Load each selected photo asynchronously
            // One slot per photo, filled by index. These finish in whatever order
            // they finish, so appending would put the pages in the wrong order.
            var images = [UIImage?](repeating: nil, count: results.count)
            // DispatchGroup waits for all image loads to complete before continuing
            let group = DispatchGroup()
            // Serial queue so only one photo writes at a time (prevents crash when multiple photos load simultaneously)
            let imageQueue = DispatchQueue(label: "com.sylly.imageload")

            for (index, result) in results.enumerated() {
                // Mark the start of an async task
                group.enter()
                result.itemProvider.loadObject(ofClass: UIImage.self) { object, error in
                    if let image = object as? UIImage {
                        // Shrink each one as it loads, so the big ones never pile up
                        let smallImage = shrinkPhoto(image)
                        imageQueue.sync { images[index] = smallImage }
                    } else if let error = error {
                        print("Photo \(index + 1) failed to load: \(error.localizedDescription)")
                    }
                    // Mark the end of this async task
                    group.leave()
                }
            }

            // Once all photos are loaded, send them back to SwiftUI and close
            group.notify(queue: .main) {
                // Any slot still empty is a photo that failed to load
                let loaded = images.compactMap { $0 }

                if loaded.isEmpty {
                    self.parent.errorMessage = "None of those photos could be loaded. Please try again."
                    self.parent.showError = true
                } else if loaded.count < results.count {
                    // Refuse a partial set rather than importing it, same as the PDF page cap —
                    // the missing page could be the one with the final exam on it.
                    self.parent.errorMessage = "Only \(loaded.count) of \(results.count) photos could be loaded. Please try again."
                    self.parent.showError = true
                } else {
                    // Append so a second trip to the picker doesn't wipe earlier pages
                    var pages: [ScannedPage] = []
                    for image in loaded {
                        pages.append(ScannedPage(image: image))
                    }
                    self.parent.capturedPages.append(contentsOf: pages)
                }
                self.parent.dismiss()
            }
        }
    }
}

// MARK: - File Picker (PDF Import)
// Wraps Apple's UIDocumentPickerViewController to let users pick a PDF from Files
// Each PDF page becomes a picture for the preview, plus its own text for the scan
// Those pages then go into the same capturedPages array as camera/library
struct FilePicker: UIViewControllerRepresentable {
    // true = picking a study guide, which can have more pages
    var isStudyGuide: Bool = false
    // Gives back the file's name before the pages are ready
    var onFileName: (String) -> Void = { _ in }
    // Store all pages (same array the other pickers use)
    @Binding var capturedPages: [ScannedPage]
    // Message + flag for the shared import alert on ScannerView
    @Binding var errorMessage: String
    @Binding var showError: Bool
    // Ability to close the picker
    @Environment(\.dismiss) private var dismiss

    // Step 1: Create the file picker, filtered to PDFs only
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        // UTType.pdf tells the picker "only show PDF files"
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.pdf])
        // Only allow picking one PDF at a time
        picker.allowsMultipleSelection = false
        // Connect picker to Coordinator so it can send events back
        picker.delegate = context.coordinator
        return picker
    }

    // Step 2: Update picker (not needed, leave empty)
    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    // Step 3: Create the event listener
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    // Handles file picker events (like when user picks a PDF)
    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let parent: FilePicker

        init(_ parent: FilePicker) {
            self.parent = parent
        }

        // User picked a PDF — convert each page to an image
        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            // Get the first URL (only one file allowed)
            guard let url = urls.first else { return }

            // iOS requires permission to access the file from Files app
            // startAccessingSecurityScopedResource() / stopAccessingSecurityScopedResource()
            // is like saying "I need to read this file now" and "I'm done reading"
            let didStart = url.startAccessingSecurityScopedResource()

            // Make sure to stop accessing when done (even if something fails)
            defer {
                if didStart { url.stopAccessingSecurityScopedResource() }
            }

            // Try to open the PDF. Loads the whole file now, while we're allowed to read it.
            guard let fileData = try? Data(contentsOf: url),
                  let pdfDocument = PDFDocument(data: fileData),
                  pdfDocument.pageCount > 0 else {
                parent.errorMessage = "That PDF couldn't be opened. It may be damaged or password protected."
                parent.showError = true
                return
            }

            if parent.isStudyGuide && pdfDocument.pageCount > maxStudyGuidePages {
                parent.errorMessage = "This PDF has \(pdfDocument.pageCount) pages. Sylly reads study guides up to \(maxStudyGuidePages) pages."
                parent.showError = true
                return
            }

            // Refuse oversized files rather than reading the first 20 pages —
            // the schedule is often near the end, so a partial read would quietly
            // hand back a syllabus with assignments missing.
            if !parent.isStudyGuide && pdfDocument.pageCount > maxImportPages {
                parent.errorMessage = "This PDF has \(pdfDocument.pageCount) pages. Sylly reads syllabi up to \(maxImportPages) pages — try importing just the schedule pages."
                parent.showError = true
                return
            }

            // The study guide's loading card shows as soon as it gets the name
            parent.onFileName(url.lastPathComponent)

            // Make the pages in the background, so the screen doesn't freeze
            Task {
                let pages = await Self.makePages(from: pdfDocument)
                parent.capturedPages.append(contentsOf: pages)
            }
        }

        // Convert each PDF page into a ScannedPage
        // @concurrent = runs in the background
        @concurrent
        static func makePages(from pdfDocument: PDFDocument) async -> [ScannedPage] {
            var pages: [ScannedPage] = []
            for pageIndex in 0..<pdfDocument.pageCount {
                // Get the page
                guard let page = pdfDocument.page(at: pageIndex) else { continue }

                // Get the page size (in points)
                let pageRect = page.bounds(for: .mediaBox)

                // Render at 2x resolution for crisp OCR results
                // (like taking a retina screenshot of each page)
                let scale: CGFloat = 2.0
                let renderSize = CGSize(
                    width: pageRect.width * scale,
                    height: pageRect.height * scale
                )

                // 1 = stay at 2x. iOS would multiply it by the screen's 3x too, and long PDFs use too much memory.
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1

                // UIGraphicsImageRenderer draws the PDF page into a UIImage
                let renderer = UIGraphicsImageRenderer(size: renderSize, format: format)
                let image = renderer.image { context in
                    // White background (PDFs can have transparent backgrounds)
                    UIColor.white.set()
                    context.fill(CGRect(origin: .zero, size: renderSize))

                    // Scale up and flip the coordinate system
                    // (PDF uses bottom-left origin, UIKit uses top-left)
                    context.cgContext.translateBy(x: 0, y: renderSize.height)
                    context.cgContext.scaleBy(x: scale, y: -scale)

                    // Draw the PDF page
                    page.draw(with: .mediaBox, to: context.cgContext)
                }

                // Keeps table rows together, where OCR can mix up the columns
                pages.append(ScannedPage(image: image, pdfText: page.string))
            }
            return pages
        }

        // User tapped "Cancel" — nothing to do, picker closes automatically
        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            // Picker dismisses itself
        }
    }
}

// MARK: - Pressable Button Style
// Custom ButtonStyle that scales down + dims when pressed, then springs back
// SwiftUI gives "configuration.isPressed" for free — no @State needed
// This is reusable on any Button in the app
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

// MARK: - Preview
#Preview("Launch pad") {
    ScannerView(navigationState: .constant(.home))
}

#Preview("Preview state") {
    let page = UIImage(named: "TestSyllabus")
    return ScannerView(
        navigationState: .constant(.home),
        previewImages: [page, page, page].compactMap { $0 }
    )
}

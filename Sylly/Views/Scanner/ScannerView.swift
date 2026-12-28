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

    // Knows if this student has Pro
    @Environment(ProStore.self) private var proStore

    // MARK: - State Properties
    @State private var showDocumentScanner = false  // Shows Apple's multi-page scanner
    @State private var showPhotoLibrary = false     // Shows photo picker (multi-select)
    @State private var showFilePicker = false       // Shows Files app picker for PDFs
    @State private var showAddCourse = false        // Shows the New course sheet
    @State private var showPaywall = false          // Opens when the free scans are used up
    @State private var freeScansLeft = ScanCounter.freeScans   // For the gold message
    @State private var wantsAddByHand = false       // They tapped "Add this class by hand" on the paywall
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
                    // No images yet — show the ways to import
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

        .onAppear {
            countFreeScans()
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
                countFreeScans()    // a class may have just been saved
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

        // MARK: - Paywall
        // onDismiss runs once the paywall is gone. Two sheets can't be open at the same time.
        .fullScreenCover(isPresented: $showPaywall, onDismiss: openAddCourseIfNeeded) {
            if freeScansLeft == 0 {
                PaywallView(onAddByHand: {
                    wantsAddByHand = true
                })
            } else {
                // They tapped Get Pro early, so it's the normal paywall
                PaywallView()
            }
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

    // MARK: - Free Scan Check
    // True when all the free scans are used up. Never for Pro or early users.
    private func needsPro() -> Bool {
        if proStore.hasNoScanLimit {
            return false
        }
        return ScanCounter().scansUsed() >= ScanCounter.freeScans
    }

    private func countFreeScans() {
        freeScansLeft = ScanCounter.freeScans - ScanCounter().scansUsed()
        if freeScansLeft < 0 {
            freeScansLeft = 0
        }
    }

    // MARK: - After the Paywall Closes
    // Closing it with the X does nothing here, only the "by hand" button does
    private func openAddCourseIfNeeded() {
        if wantsAddByHand {
            wantsAddByHand = false
            showAddCourse = true
        }
    }

    // MARK: - Launch Pad View
    // Sylly on top, then the ways to bring in a syllabus. PDF is the big one.
    private var launchPadView: some View {
        ScrollView {
            VStack(spacing: 12) {
                // No gap, so Sylly sits on the card
                VStack(spacing: 0) {
                    syllyHeader
                    pdfCard
                }

                HStack(spacing: 12) {
                    // Hidden on Mac — no document camera there, and creating the
                    // scanner without this check crashes the app.
                    if VNDocumentCameraViewController.isSupported {
                        smallCard(icon: "doc.viewfinder", title: "Use the camera", detail: "For a paper syllabus") {
                            if needsPro() {
                                showPaywall = true
                            } else {
                                showDocumentScanner = true
                            }
                        }
                    }

                    smallCard(icon: "photo.fill.on.rectangle.fill", title: "Choose photos", detail: "Screenshots work too") {
                        if needsPro() {
                            showPaywall = true
                        } else {
                            showPhotoLibrary = true
                        }
                    }
                }

                if !proStore.hasNoScanLimit {
                    freeScansRow
                }

                addCourseRow
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    // MARK: - Sylly Header
    // The words on the left, a big Sylly sitting on the PDF card on the right
    private var syllyHeader: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Show me your syllabus")
                    .font(.title2)
                    .fontWeight(.bold)
                Text("I'll take it from here.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.bottom, 24)

            Spacer(minLength: 0)

            Image(decorative: "SyllyMagnify")
                .resizable()
                .scaledToFit()
                .frame(height: 136)
                .padding(.trailing, 12)
                .offset(y: 5)   // the legs hang over the edge a little
        }
        .padding(.leading, 4)
        .zIndex(1)   // in front of the card
    }

    // MARK: - PDF Card
    private var pdfCard: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            if needsPro() {
                showPaywall = true
            } else {
                showFilePicker = true
            }
        } label: {
            VStack(spacing: 2) {
                Image(systemName: "doc.fill")
                    .font(.system(size: 46))

                Spacer(minLength: 12)

                Text("Import a PDF")
                    .font(.title2)
                    .fontWeight(.bold)
                Text("From the Files app")
                    .font(.subheadline)
            }
            .foregroundColor(.white)
            .padding(18)
            .frame(maxWidth: .infinity, minHeight: 160, alignment: .center)
            .background(AppColors.deepBlue)
            .cornerRadius(20)
        }
        .buttonStyle(PressableButtonStyle())
    }

    // MARK: - Small Card
    // Camera and photos, side by side under the PDF card
    private func smallCard(icon: String, title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            action()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon)
                    .font(.system(size: 38))
                    .frame(height: 46)   // same height, so both titles line up
                    .foregroundColor(ClassInfoColors.pill)

                Spacer(minLength: 12)

                Text(title)
                    .font(.callout)
                    .fontWeight(.bold)
                Text(detail)
                    .font(.footnote)
            }
            .foregroundColor(ClassInfoColors.navy)
            .multilineTextAlignment(.center)
            .padding(15)
            .frame(maxWidth: .infinity, minHeight: 130, alignment: .center)
            .background(ClassInfoColors.card)
            .cornerRadius(20)
        }
        .buttonStyle(PressableButtonStyle())
    }

    // MARK: - Free Scans Row
    // One little page for each free scan, faded once it's used. Tapping it opens the paywall.
    private var freeScansRow: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            showPaywall = true
        } label: {
            HStack(spacing: 12) {
                HStack(spacing: 3) {
                    ForEach(0..<ScanCounter.freeScans, id: \.self) { page in
                        Image(systemName: "doc.fill")
                            .font(.system(size: 21))
                            .opacity(page < freeScansLeft ? 1 : 0.25)
                    }
                }
                .accessibilityHidden(true)      // the words say it already

                VStack(alignment: .leading, spacing: 1) {
                    Text(freeScansText)
                        .font(.headline)
                    if freeScansLeft == 0 {
                        Text("You can still add by hand.")
                            .font(.footnote)
                    }
                }
                .multilineTextAlignment(.leading)

                Spacer(minLength: 0)

                Text("Get Pro")
                    .font(.callout)
                    .fontWeight(.bold)
            }
            .foregroundColor(AppColors.proWords)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 60)
            .background(AppColors.proGold)
            .cornerRadius(18)
        }
        .buttonStyle(PressableButtonStyle())
    }

    private var freeScansText: String {
        if freeScansLeft == 0 {
            return "No free scans left"
        }
        if freeScansLeft == 1 {
            return "1 free scan left"
        }
        return "\(freeScansLeft) free scans left"
    }

    // MARK: - Add Course Row
    // For adding a course by hand. Quieter than the cards, since it isn't a scan.
    private var addCourseRow: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            showAddCourse = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "square.and.pencil")
                    .font(.title3)
                    .foregroundColor(ClassInfoColors.pill)
                    .frame(width: 44, height: 44)
                    .background(ClassInfoColors.card)
                    .cornerRadius(12)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Can't upload your syllabus?")
                        .font(.callout)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    Text("Add a course manually")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }

                Spacer(minLength: 0)

                Image(systemName: AppIcons.chevronRight)
                    .font(.footnote)
                    .foregroundColor(.gray)
            }
            .padding(12)
            .background(Color(.secondarySystemGroupedBackground))
            .cornerRadius(18)
        }
        .buttonStyle(PressableButtonStyle())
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
        .environment(ProStore())
}

#Preview("Preview state") {
    let page = UIImage(named: "TestSyllabus")
    return ScannerView(
        navigationState: .constant(.home),
        previewImages: [page, page, page].compactMap { $0 }
    )
    .environment(ProStore())
}

//
//  ScannerService.swift
//  Sylly
//
//  This service handles OCR (Optical Character Recognition)
//  It takes the scanned pages and pulls the readable text out of them
//

import SwiftUI
import Vision

// MARK: - Scanned Page
// One page from the camera, photos or a PDF
// nonisolated = it can be made in the background too
nonisolated struct ScannedPage {
    let image: UIImage
    var pdfText: String? = nil    // Only PDFs have this

    // A scanned PDF has little or no text of its own, so that page still needs OCR
    var hasRealText: Bool {
        let text = pdfText ?? ""
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedText.count >= 200
    }
}

// MARK: - Scanner Service
// I'm using a class here to handle OCR logic for reading text from images
// Classes work better with the Vision framework for this purpose
class ScannerService {
    
    // MARK: - Multi-Page Text
    // Uses a PDF page's own text when it has some, and OCR for everything else
    // Returns one big combined string with all the text from every page
    // findHandwriting also looks for notes a professor wrote on top of a typed PDF
    // onPage gives back the page it's on, for "Page 3 of 20"
    func extractText(
        from pages: [ScannedPage],
        findHandwriting: Bool = false,
        onPage: (Int) -> Void = { _ in }
    ) async throws -> String {
        var allText: [String] = []
        var pageNumber = 0

        for page in pages {
            pageNumber += 1
            onPage(pageNumber)

            if page.hasRealText, let pdfText = page.pdfText {
                allText.append(pdfText)
                if findHandwriting {
                    let extraLines = await handwrittenLines(on: page, typedText: pdfText)
                    allText.append(contentsOf: extraLines)
                }
                continue
            }

            do {
                let pageText = try await extractText(from: page.image)
                // Skip blank or picture-only pages — they cost Claude tokens and
                // carry nothing. Safe to drop because empty really is empty.
                if pageText.trimmingCharacters(in: .whitespacesAndNewlines).count >= 20 {
                    allText.append(pageText)
                }
            } catch ScannerError.noTextFound {
                // A page with zero text throws instead of returning "", so without this
                // one blank page would fail the whole scan. Skip it and keep going.
                continue
            }
        }

        let combined = allText.joined(separator: "\n\n")

        if combined.isEmpty {
            throw ScannerError.noTextFound
        }

        return combined
    }

    // MARK: - Handwriting on a Typed Page
    // Reads the picture of the page and keeps only the lines that aren't in the typed text
    private func handwrittenLines(on page: ScannedPage, typedText: String) async -> [String] {
        // Nothing extra to find, the typed text is already saved
        guard let pictureText = try? await extractText(from: page.image) else {
            return []
        }

        let typedLetters = lettersOnly(typedText)
        var extraLines: [String] = []
        for line in pictureText.components(separatedBy: "\n") {
            let letters = lettersOnly(line)
            // Under 3 letters is usually a smudge or a page number
            if letters.count >= 3 && !typedLetters.contains(letters) {
                extraLines.append(line)
            }
        }
        return extraLines
    }

    // "Chapter 7: Mitosis" → "chapter7mitosis", so spaces and line breaks don't matter
    private func lettersOnly(_ text: String) -> String {
        var letters = ""
        for character in text.lowercased() {
            if character.isLetter || character.isNumber {
                letters.append(character)
            }
        }
        return letters
    }

    // MARK: - Single Image OCR
    // I call this function from other parts of the app when I need to scan an image
    // - async: This takes time to run, so my app won't freeze while processing
    // - throws: If something goes wrong, I throw an error
    // - @concurrent: Runs in the background. Without it the loading animation freezes.
    @concurrent
    func extractText(from image: UIImage) async throws -> String {
        
        // Step 1: Convert UIImage to CGImage
        // Vision framework needs CGImage format, not UIImage
        guard let cgImage = image.cgImage else {
            throw ScannerError.invalidImage
        }
        
        // Step 2: Create a request to find text in the image
        // telling Vision: "Scan this image and find all the text"
        // I'll store the found text in this array
        var recognizedText: [String] = []
        
        // Step 3: Set up the text recognition request
        // VNRecognizeTextRequest is Apple's built-in text reader
        let request = VNRecognizeTextRequest { request, error in
            
            // If something went wrong, I'll just return (I'll handle errors later)
            if let error = error {
                print("Vision error: \(error.localizedDescription)")
                return
            }
            
            // Get the results from Vision
            // Vision returns "observations" - each observation is a piece of text it found
            guard let observations = request.results as? [VNRecognizedTextObservation] else {
                return
            }
            
            // Loop through each piece of text Vision found
            for observation in observations {
                // Get the top candidate (Vision's best guess for what the text says)
                if let topCandidate = observation.topCandidates(1).first {
                    // Add this text to my array
                    recognizedText.append(topCandidate.string)
                }
            }
        }
        
        // Step 4: Configure the request for accuracy
        // .accurate = slower but better quality (good for documents)
        // .fast = faster but might miss some text
        request.recognitionLevel = .accurate
        
        // Enable language correction (helps fix spelling mistakes)
        request.usesLanguageCorrection = true
        
        // Step 5: Create a handler to process the image
        // The handler takes my image and runs the request on it
        // Creating handler with my image with no special options or no options at all
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        
        // Step 6: Run the request
        // This is where the actual text recognition happens
        // "try" because it might fail (blurry image, no text found, etc.)
        try handler.perform([request])
        
        // Step 7: Combine all the text pieces into one string
        // joined(separator: "\n") puts each piece of text on a new line
        let fullText = recognizedText.joined(separator: "\n")
        
        // Step 8: Return the result
        // If I didn't find any text, I throw an error
        if fullText.isEmpty {
            throw ScannerError.noTextFound
        }
        
        return fullText
    }
}

// MARK: - Scanner Errors
// Custom error types so I know what went wrong
// Error - real Swift error (can be thrown) 
// LocalizedError - showing human-readable messages to users
enum ScannerError: Error, LocalizedError {
    case invalidImage      // The image couldn't be processed
    case noTextFound       // Vision didn't find any text in the image

    // Human-readable error messages I show to the user
    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Could not process the image. Please try again."
        case .noTextFound:
            return "No text found in the image. Please try a clearer photo."
        }
    }
}

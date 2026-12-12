import SwiftUI
import PhotosUI
import Vision
import CoralMath
import CoralEngine
#if canImport(FoundationModels)
import FoundationModels
#endif

struct MathScannerView: View {
    @Bindable var vm: CalculatorViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var selectedPhotoItem: PhotosPickerItem? = nil
    @State private var showingCamera = false
    @State private var scannedImage: UIImage? = nil
    @State private var recognizedText: String = ""
    @State private var isScanning = false
    @State private var scanError: String? = nil

    private var evaluatedPreview: CalcValue? {
        let trimmed = recognizedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let res = AlgebraicEvaluator.evaluateString(
            trimmed,
            angleMode: vm.engine.angleMode,
            ans: vm.engine.currentValue,
            variables: vm.engine.variables
        )
        if case .error = res { return nil }
        return res
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    // Capture / Pick controls
                    HStack(spacing: 10) {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            Button {
                                showingCamera = true
                            } label: {
                                Label("Camera", systemImage: "camera.fill")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Choose Photo", systemImage: "photo.on.rectangle")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    if let img = scannedImage {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(maxHeight: 180)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "camera.viewfinder")
                                .font(.system(size: 36))
                                .foregroundStyle(.secondary)
                            Text("Scan a printed or handwritten equation. Recognition runs on your device.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(24)
                        .frame(maxWidth: .infinity)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    if !Self.modelCanRead {
                        Label("This iPhone can't use Apple Intelligence to read photos (it needs iOS 27 or later with Apple Intelligence turned on), so Coral uses basic text recognition. Symbols such as π, √, exponents and stacked fractions often won't be recognized: type or fix them in the expression below.", systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if isScanning {
                        ProgressView("Recognizing math…")
                    }

                    if let err = scanError {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recognized Expression (editable)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        TextField("e.g. (3*pi/2) + 4/5", text: $recognizedText)
                            .font(.system(.title3, design: .monospaced))
                            .padding(12)
                            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        Label("Recognition can misread symbols, especially handwriting, and how far a √ or fraction bar reaches. Check the expression before you use the result.", systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let val = evaluatedPreview {
                            HStack {
                                Text("=")
                                    .font(.system(.title3, design: .monospaced))
                                    .foregroundStyle(Color.accentColor)
                                MathPrettyView(
                                    text: vm.engine.format(val),
                                    fontSize: 24,
                                    weight: .semibold,
                                    color: Color.accentColor
                                )
                                Spacer()
                            }
                            .padding(.top, 4)

                            HStack(spacing: 10) {
                                Button("Push Result to X") {
                                    vm.perform(.pushValue(val))
                                    dismiss()
                                }
                                .buttonStyle(.borderedProminent)
                                .frame(maxWidth: .infinity)

                                Button("Load in ALG") {
                                    vm.switchInputMode(to: .algebraic)
                                    vm.engine.algebraic.clear()
                                    for tok in AlgebraicEvaluator.tokenize(recognizedText) {
                                        vm.engine.algebraic.insertToken(tok)
                                    }
                                    dismiss()
                                }
                                .buttonStyle(.bordered)
                                .frame(maxWidth: .infinity)
                            }
                            .padding(.top, 4)
                        }
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Math Scanner")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let uiImg = UIImage(data: data) {
                        await MainActor.run {
                            scannedImage = uiImg
                        }
                        runVisionOCR(on: uiImg)
                    }
                }
            }
            .sheet(isPresented: $showingCamera) {
                CameraCaptureSheet { image in
                    scannedImage = image
                    runVisionOCR(on: image)
                }
            }
            #if DEBUG
            .onAppear {
                if DebugDemo.name == "scanner" {
                    let renderer = UIGraphicsImageRenderer(size: CGSize(width: 900, height: 320))
                    scannedImage = renderer.image { ctx in
                        UIColor(red: 0.98, green: 0.97, blue: 0.94, alpha: 1).setFill()
                        ctx.fill(CGRect(x: 0, y: 0, width: 900, height: 320))
                        let para = NSMutableParagraphStyle()
                        para.alignment = .center
                        let attrs: [NSAttributedString.Key: Any] = [
                            .font: UIFont.systemFont(ofSize: 78, weight: .medium),
                            .foregroundColor: UIColor(white: 0.12, alpha: 1),
                            .paragraphStyle: para
                        ]
                        ("(3π / 2) + 4/5" as NSString).draw(in: CGRect(x: 20, y: 112, width: 860, height: 110), withAttributes: attrs)
                    }
                    recognizedText = "(3*pi/2) + 4/5"
                }
            }
            #endif
        }
    }

    private func runVisionOCR(on image: UIImage) {
        guard let cgImage = image.cgImage else {
            scanError = "Could not read image."
            return
        }
        // Camera photos are stored sideways and tagged with an orientation; cgImage drops the tag.
        let orientation = CGImagePropertyOrientation(image.imageOrientation)
        isScanning = true
        scanError = nil

        Task.detached(priority: .userInitiated) {
            do {
                // Prefer whichever read evaluates, model first; otherwise keep the model's text to edit.
                let model = await Self.readWithModel(cgImage, orientation)
                let cleaned: String
                if let model, Self.evaluates(model) {
                    cleaned = model
                } else {
                    let vision = try Self.readWithVision(cgImage, orientation)
                    cleaned = Self.evaluates(vision) || (model ?? "").isEmpty ? vision : model!
                }
                await MainActor.run {
                    recognizedText = cleaned
                    isScanning = false
                    if cleaned.isEmpty {
                        scanError = "No text detected—try a clearer photo."
                    }
                }
            } catch {
                await MainActor.run {
                    scanError = "OCR error: \(error.localizedDescription)"
                    isScanning = false
                }
            }
        }
    }

    /// True when the on-device Apple Intelligence model can read images (iOS 27+, Apple Intelligence on).
    nonisolated private static var modelCanRead: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 27.0, *) {
            let model = SystemLanguageModel.default
            if case .available = model.availability, model.capabilities.contains(.vision) { return true }
        }
        #endif
        return false
    }

    /// Apple Intelligence reads the image itself, so stacked fractions, π and √ survive.
    /// Returns nil when the on-device model can't see images or gives no answer.
    nonisolated private static func readWithModel(_ cgImage: CGImage, _ orientation: CGImagePropertyOrientation) async -> String? {
        #if canImport(FoundationModels)
        guard #available(iOS 27.0, *), modelCanRead else { return nil }
        let session = LanguageModelSession(model: .default, instructions: "You transcribe handwritten or printed math from images into LaTeX, exactly as written.")
        guard let reply = try? await session.respond(to: Prompt {
            // LaTeX is the model's native form and comes back stable; asking for calculator syntax didn't.
            "Transcribe the expression in this image as LaTeX. Copy it exactly: do not simplify, evaluate or rewrite it. Leave out a trailing =. Output only the LaTeX."
            Attachment(cgImage, orientation: orientation)
        }) else { return nil }
        let expr = ScannedMath.cleanModelOutput(reply.content)
        return expr.isEmpty ? nil : expr
        #else
        return nil
        #endif
    }

    nonisolated private static func evaluates(_ expr: String) -> Bool {
        if case .error = AlgebraicEvaluator.evaluateString(expr, angleMode: .rad, ans: CalcValue(0), variables: [:]) { return false }
        return true
    }

    /// Text OCR: reads lines of text only (π comes back as "т", √ as "V"), so it is the fallback.
    nonisolated private static func readWithVision(_ cgImage: CGImage, _ orientation: CGImagePropertyOrientation) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:]).perform([request])
        // Vision's boxes are in the upright (oriented) image's space, origin bottom-left.
        let lines = (request.results ?? []).compactMap { obs -> ScannedMath.Line? in
            guard let text = obs.topCandidates(1).first?.string else { return nil }
            let b = obs.boundingBox
            return ScannedMath.Line(text: text, minX: b.minX, maxX: b.maxX, minY: b.minY, maxY: b.maxY)
        }
        return ScannedMath.expression(from: lines)
    }
}

private extension CGImagePropertyOrientation {
    init(_ o: UIImage.Orientation) {
        switch o {
        case .up: self = .up
        case .upMirrored: self = .upMirrored
        case .down: self = .down
        case .downMirrored: self = .downMirrored
        case .left: self = .left
        case .leftMirrored: self = .leftMirrored
        case .right: self = .right
        case .rightMirrored: self = .rightMirrored
        @unknown default: self = .up
        }
    }
}

private struct CameraCaptureSheet: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: CameraCaptureSheet
        init(parent: CameraCaptureSheet) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let img = info[.originalImage] as? UIImage {
                parent.onImage(img)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

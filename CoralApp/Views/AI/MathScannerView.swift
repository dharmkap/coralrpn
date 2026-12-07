import SwiftUI
import PhotosUI
import Vision
import CoralMath
import CoralEngine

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
                            Text("Scan a printed or handwritten equation on-device with Apple Vision OCR.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(24)
                        .frame(maxWidth: .infinity)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
                let args = ProcessInfo.processInfo.arguments
                if let idx = args.firstIndex(of: "-coralDemo"), idx + 1 < args.count, args[idx + 1] == "scanner" {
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
        isScanning = true
        scanError = nil

        Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false

            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
                let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
                let joined = lines.joined(separator: " ")
                let cleaned = Self.normalizeMathOCR(joined)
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

    nonisolated private static func normalizeMathOCR(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/")
            .replacingOccurrences(of: "−", with: "-")
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "=", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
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

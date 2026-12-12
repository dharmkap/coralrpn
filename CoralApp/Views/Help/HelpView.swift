import SwiftUI

struct HelpView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Secondary Functions (Amber Labels)") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Text("2nd")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(CoralTheme.shiftAmber, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            Image(systemName: "arrow.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("x!")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(CoralTheme.shiftAmber)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(CoralTheme.shiftAmberFill, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }

                        Text("Every amber label above a key (like **x!**, **√x**, **sin⁻¹**, **nCr**, or **%**) is a secondary function. There are two ways to trigger it:")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Label {
                            Text("**Tap `2nd`**, then tap the key (for example, `5`, `2nd`, `1/x` computes `5!`). While `2ND` is armed, every amber label above the keys lights up.")
                                .font(.subheadline)
                        } icon: {
                            Image(systemName: "hand.tap")
                                .foregroundStyle(CoralTheme.shiftAmber)
                        }

                        Label {
                            Text("**Press and hold** any key with an amber label to trigger its secondary function directly without tapping `2nd` first.")
                                .font(.subheadline)
                        } icon: {
                            Image(systemName: "hand.point.up.left")
                                .foregroundStyle(CoralTheme.shiftAmber)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Display Controls") {
                    Label {
                        Text("Tap **DEG / RAD / GRAD**, **NORM / FIX / SCI / ENG**, or **EXACT / DEC** in the top bar of the display to cycle modes.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "slider.horizontal.3")
                            .foregroundStyle(Color.accentColor)
                    }

                    Label {
                        Text("**Press and hold** the display to copy the current value to the clipboard.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "doc.on.doc")
                            .foregroundStyle(Color.accentColor)
                    }

                    Label {
                        Text("**Tap any upper stack row** (`Y`, `Z`, `T`, `L2+`) to pull a copy down into `X`. **Swipe left** on the display to backspace, **swipe right** to swap `x↔y` (or undo in ALG), and use the **Undo** arrow in the top bar anytime.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "hand.draw")
                            .foregroundStyle(Color.accentColor)
                    }
                }

                Section("RPN vs. Algebraic Mode") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("RPN (Reverse Polish Notation)")
                            .font(.subheadline.weight(.semibold))
                        Text("Enter numbers first, then the operator. Example: `3`, `ENTER`, `4`, `+` gives `7`. Use `x↔y`, `R↓`, and `2nd` + `ENTER` (`LASTx`) to manipulate the stack.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)

                    VStack(alignment: .leading, spacing: 6) {
                        Text("ALG (Algebraic)")
                            .font(.subheadline.weight(.semibold))
                        Text("Type full expressions with parentheses and live preview, then tap `=`. Example: `sin(30) + 5!`")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }

                Section("On-Device AI, Scanner & Explanations") {
                    Label {
                        Text("Open the **AI** tab to ask math, unit, or finance questions in plain English, see RPN keystrokes, and push verified results to `X`.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "sparkles")
                            .foregroundStyle(Color.accentColor)
                    }

                    Label {
                        Text("Tap the **camera icon** inside **AI** to scan printed or handwritten equations on-device. Check the recognized expression before using it: handwriting can be misread.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "camera.viewfinder")
                            .foregroundStyle(Color.accentColor)
                    }

                    Label {
                        Text("Tap the **✨ button** next to any entry in **History** for a step-by-step explanation, or use **AI** inside **PROG** to generate custom formulas and RPN macros.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "clock.arrow.circlepath")
                            .foregroundStyle(Color.accentColor)
                    }
                }

                Section("Shortcuts, Widget, Sync & Sharing") {
                    Label {
                        Text("Say **\"Calculate with Coral\"** or **\"Run hyp in Coral\"** to Siri, or find both actions in the **Shortcuts** app.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "mic")
                            .foregroundStyle(Color.accentColor)
                    }

                    Label {
                        Text("Add the **Last Result** widget to your Home Screen to see your latest answer at a glance.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "rectangle.on.rectangle")
                            .foregroundStyle(Color.accentColor)
                    }

                    Label {
                        Text("Turn on **Settings → Sync → iCloud Sync** to share history, variables, formulas, and programs across your devices.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "icloud")
                            .foregroundStyle(Color.accentColor)
                    }

                    Label {
                        Text("In **Programs & Formulas**, tap **⋯** to export or import formulas and programs as a file.")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "square.and.arrow.up")
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
            .navigationTitle("Quick Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

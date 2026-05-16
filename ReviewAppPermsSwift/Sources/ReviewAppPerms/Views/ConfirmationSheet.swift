import SwiftUI

/// A reusable confirmation sheet for destructive actions.
///
/// Present this as a `.sheet` or `.confirmationDialog` overlay.
/// The caller receives `true` when the user taps the confirm button,
/// and `false` (or nothing) when they cancel.
struct ConfirmationSheet: View {

    // MARK: - Configuration

    let title: String
    let message: String
    let confirmLabel: String
    let onConfirm: () -> Void
    let onCancel: () -> Void

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {

            // Title row
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
                    .font(.title2)
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
            }

            Divider()

            // Message
            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Divider()

            // Buttons
            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(confirmLabel, action: onConfirm)
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(minWidth: 420, maxWidth: 520)
    }
}

#Preview {
    ConfirmationSheet(
        title: "Revoke Permission",
        message: "Remove Camera access from Safari?\n\nThe app will need to request permission again next time.",
        confirmLabel: "Yes, Revoke",
        onConfirm: {},
        onCancel: {}
    )
}

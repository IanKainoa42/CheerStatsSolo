import SwiftUI

/// Banner view for undoing a quick log action
struct QuickLogUndoView: View {
    let skillName: String
    let onUndo: () -> Void
    let onDismiss: () -> Void
    
    @State private var timer: Timer?
    
    var body: some View {
        HStack {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
            
            Text("Logged \(skillName)")
                .font(.subheadline)
                .foregroundColor(.primary)
            
            Spacer()
            
            Button(action: {
                onUndo()
                onDismiss()
            }) {
                Text("Undo")
                    .font(.subheadline)
                    .bold()
                    .foregroundColor(.blue)
            }
        }
        .padding()
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(radius: 4)
        .padding(.horizontal)
        .onAppear {
            // Auto-dismiss after 5 seconds
            timer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: false) { _ in
                onDismiss()
            }
        }
        .onDisappear {
            timer?.invalidate()
        }
    }
}


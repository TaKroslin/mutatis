import SwiftUI

/// 带一点纸色打底的液态玻璃：玻璃是真的，文字始终清晰。
struct RadialGlassBackdrop<S: Shape>: View {
    let shape: S
    let tint: Color
    var legibility: Double = 0.32

    var body: some View {
        ZStack {
            shape
                .fill(Color.clear)
                .glassEffect(.regular.tint(tint), in: shape)
            shape.fill(Color(nsColor: .windowBackgroundColor).opacity(legibility))
        }
    }
}

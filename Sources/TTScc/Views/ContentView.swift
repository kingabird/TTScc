import SwiftUI

struct ContentView: View {
    @Bindable var store: TaskStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("TTScc")
                .font(.largeTitle.bold())
            Text("Local IndexTTS long text workflow")
                .foregroundStyle(.secondary)
        }
        .padding(24)
    }
}

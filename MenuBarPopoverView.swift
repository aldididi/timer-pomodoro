import SwiftUI

struct MenuBarPopoverView: View {
    @ObservedObject var viewModel: PomodoroViewModel
    let openMainWindow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ProgressView(value: viewModel.progress)
            Text(viewModel.modeTitle)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(viewModel.formattedTime)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .monospacedDigit()

            if !viewModel.taskName.isEmpty {
                Text(viewModel.taskName)
                    .font(.caption)
                    .lineLimit(1)
            }

            Button(viewModel.state == .running ? "Pause" : "Start") {
                viewModel.toggleStartPause()
            }
            .buttonStyle(.borderedProminent)

            Button("Open Main Window") {
                openMainWindow()
            }

            Toggle("Sound", isOn: Binding(
                get: { viewModel.soundEnabled },
                set: { viewModel.toggleSoundEnabled($0) }
            ))
        }
        .frame(width: 240)
        .padding()
    }
}

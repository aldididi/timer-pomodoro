//
//  ContentView.swift
//  Timer-Pomodoro
//
//  Created by aldy heryana on 09/04/26.
//

import SwiftUI

struct ContentView: View {
    @ObservedObject var viewModel: PomodoroViewModel

    var body: some View {
        VStack(spacing: 16) {
            Picker("Phase", selection: Binding(get: { viewModel.mode }, set: { viewModel.selectMode($0) })) {
                ForEach(TimerMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            PomodoroRing(progress: viewModel.progress, label: viewModel.formattedTime, phaseTitle: viewModel.modeTitle)

            HStack(spacing: 8) {
                ForEach(0..<4, id: \.self) { index in
                    Circle()
                        .fill(index < (viewModel.completedPomodoros % 4) ? Color.accentColor : Color.gray.opacity(0.3))
                        .frame(width: 9, height: 9)
                }
            }

            HStack {
                TextField("Task name", text: $viewModel.taskName)
                    .textFieldStyle(.roundedBorder)
                    .disabled(viewModel.hasActiveTask)
                Button("Analytics") {
                    viewModel.isAnalyticsPresented = true
                }
            }

            HStack {
                Stepper("Focus: \(viewModel.focusMinutes)m", value: Binding(get: {
                    viewModel.focusMinutes
                }, set: { viewModel.updateFocusMinutes($0) }), in: 1...180)
                Stepper("Short: \(viewModel.shortBreakMinutes)m", value: Binding(get: {
                    viewModel.shortBreakMinutes
                }, set: { viewModel.updateShortBreakMinutes($0) }), in: 1...180)
                Stepper("Long: \(viewModel.longBreakMinutes)m", value: Binding(get: {
                    viewModel.longBreakMinutes
                }, set: { viewModel.updateLongBreakMinutes($0) }), in: 1...180)
            }
            .font(.caption)

            HStack(spacing: 12) {
                Button(viewModel.state == .running ? "Pause" : "Start") {
                    viewModel.toggleStartPause()
                }
                .keyboardShortcut(.space, modifiers: [])

                Button(viewModel.hasActiveTask ? "Stop" : "Reset") {
                    viewModel.hasActiveTask ? viewModel.stopTask() : viewModel.reset()
                }

                Button("Skip") {
                    viewModel.skip()
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(minWidth: 360, minHeight: 500)
        .padding(24)
        .sheet(isPresented: $viewModel.isAnalyticsPresented) {
            AnalyticsView(viewModel: viewModel)
                .frame(minWidth: 480, minHeight: 480)
        }
    }
}

struct PomodoroRing: View {
    let progress: Double
    let label: String
    let phaseTitle: String

    var body: some View {
        ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: 12)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 6) {
                Text(phaseTitle)
                    .font(.headline)
                Text(label)
                    .font(.system(size: 42, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .frame(width: 220, height: 220)
    }
}

struct AnalyticsView: View {
    @ObservedObject var viewModel: PomodoroViewModel

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.sessions.isEmpty {
                    ContentUnavailableView("No Sessions Yet", systemImage: "chart.bar")
                } else {
                    List {
                        Section("Today") {
                            Text("Focus Time: \(todayFocusMinutes)m")
                            Text("Pomodoros: \(todayPomodoroCount)")
                            Text("Unique Tasks: \(todayUniqueTasks)")
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack {
                                    ForEach(Array(todayTasks), id: \.self) { task in
                                        Text(task)
                                            .font(.caption)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(.quaternary, in: Capsule())
                                    }
                                }
                            }
                        }
                        ForEach(groupedByDay, id: \.key) { group in
                            Section(dayTitle(for: group.key)) {
                                ForEach(group.value) { session in
                                    HStack {
                                        Text(session.phase?.title ?? session.phaseRaw)
                                            .font(.caption.bold())
                                        Text(session.taskName.isEmpty ? "-" : session.taskName)
                                        Spacer()
                                        if session.wasSkipped {
                                            Text("Skipped").foregroundStyle(.orange)
                                        }
                                        Text(session.completedAt, style: .time)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        if let elapsed = session.elapsedSeconds {
                                            Text("\(elapsed)s")
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .toolbar {
                Button("Clear all") {
                    viewModel.clearAllSessions()
                }
            }
        }
    }

    private var todaySessions: [PomodoroSession] {
        let cal = Calendar.current
        return viewModel.sessions.filter { cal.isDateInToday($0.completedAt) }
    }

    private var todayFocusMinutes: Int {
        let seconds = todaySessions
            .filter { $0.phaseRaw == TimerMode.focus.rawValue }
            .compactMap(\.elapsedSeconds)
            .reduce(0, +)
        return seconds / 60
    }

    private var todayPomodoroCount: Int {
        todaySessions.filter { $0.phaseRaw == TimerMode.focus.rawValue && !$0.wasSkipped }.count
    }

    private var todayUniqueTasks: Int {
        Set(todaySessions.map(\.taskName).filter { !$0.isEmpty }).count
    }

    private var todayTasks: Set<String> {
        Set(todaySessions.map(\.taskName).filter { !$0.isEmpty })
    }

    private var groupedByDay: [(key: Date, value: [PomodoroSession])] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: viewModel.sessions) {
            cal.startOfDay(for: $0.completedAt)
        }
        return grouped
            .map { ($0.key, $0.value.sorted { $0.completedAt > $1.completedAt }) }
            .sorted { $0.key > $1.key }
    }

    private func dayTitle(for day: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: day)
    }
}

#Preview {
    ContentView(viewModel: PomodoroViewModel())
}

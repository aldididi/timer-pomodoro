//
//  Timer_PomodoroApp.swift
//  Timer-Pomodoro
//
//  Created by aldy heryana on 09/04/26.
//

import SwiftUI

@main
struct Timer_PomodoroApp: App {
    @StateObject private var viewModel = PomodoroViewModel()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup("Pomodoro", id: "main") {
            ContentView(viewModel: viewModel)
        }
        .defaultSize(width: 360, height: 500)

        MenuBarExtra(viewModel.menuBarTitle, systemImage: "timer") {
            MenuBarPopoverView(viewModel: viewModel) {
                openWindow(id: "main")
            }
        }
        .menuBarExtraStyle(.window)
    }
}

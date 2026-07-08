import SwiftUI
import UIKit

@main
struct TeleoperationApp: App {
    @StateObject private var viewModel = TeleopViewModel()

    init() {
        UIApplication.shared.isIdleTimerDisabled = true
    }

    var body: some Scene {
        WindowGroup {
            ZStack{
                Color.white
                    .edgesIgnoringSafeArea(.all)
                JointControlPanel()
                ContentView()
            }
            .environmentObject(viewModel)
        }
    }
}

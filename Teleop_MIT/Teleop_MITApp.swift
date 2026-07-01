import SwiftUI

@main
struct TeleoperationApp: App {
    @StateObject private var viewModel = TeleopViewModel()

    var body: some Scene {
        WindowGroup {   
            ZStack{
             
                ContentView()
                JointControlPanel()
            }
            .environmentObject(viewModel)
        }
    }
}

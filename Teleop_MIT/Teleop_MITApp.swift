import SwiftUI

@main
struct TeleoperationApp: App {
    var body: some Scene {
        WindowGroup {
            ZStack{
                ContentView()
                JointControlPanel()
            }
        }
    }
}

import SwiftUI

struct StartTeleopButton: View {
    @EnvironmentObject var viewModel: TeleopViewModel
    @GestureState private var isDetectingPress = false // Tracks physical touch on the button

    var body: some View {
        Text("Start Teleop")
            .bold()
            .frame(width: 200, height: 100)
            .background(isDetectingPress ? Color.gray : Color.blue)
            .foregroundColor(.white)
            .cornerRadius(10)
            .scaleEffect(isDetectingPress ? 0.9 : 1.0)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($isDetectingPress) { _, state, _ in
                        state = true
                    }
                    .onChanged { _ in
                        if !viewModel.startTrack {
                            print("Start Teleop button pressed")
                            viewModel.startTracking()
                        }
                    }
            )
            // @GestureState resets to false on both normal release and interruption (e.g. incoming call),
            // so this handles both cases — unlike onEnded which only fires on a clean release.
            .onChange(of: isDetectingPress) { pressing in
                if !pressing, viewModel.startTrack {
                    print("Start Teleop button released")
                    viewModel.stopTracking()
                }
            }
            .animation(.easeInOut(duration: 0.1), value: isDetectingPress)
    }
}

import SwiftUI

struct ControlButtons: View {
    @EnvironmentObject var viewModel: TeleopViewModel
    
    var body: some View {
        VStack {
            Button(action: {
                viewModel.toggleGripper()
            }) {
                Text(viewModel.isGripperOpen ? "Close Gripper" : "Open Gripper")
                    .frame(width: 150)
                    .padding()
                    .background(Color.orange)
                    .foregroundColor(.white)
                    .cornerRadius(8)
            }
            .padding()
            
            Button(action: {
                viewModel.sendCommand(.reset)
            }) {
                Text("Reset")
                    .frame(width: 150)
                    .padding()
                    .background(Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(8)
            }
            .padding()
            
            
        }
    }
}

import SwiftUI

struct ControlButtons: View {
    @EnvironmentObject var viewModel: TeleopViewModel
    
    var body: some View {
        VStack {
            Button(action: {
                viewModel.toggleGripper()
            }) {
                Text(viewModel.isGripperOpen ? "Close Gripper" : "Open Gripper")
                    .font(.system(size: 18, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(viewModel.isGripperOpen ? Color.orange : Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(8)
            }
            .padding(.vertical, 8)

            Button(action: {
                viewModel.reset()
            }) {
                Text("Reset")
                    .font(.system(size: 18, weight: .bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(Color.red)
                    .foregroundColor(.white)
                    .cornerRadius(8)
            }
            .padding(.vertical, 8)
            
            
        }
    }
}

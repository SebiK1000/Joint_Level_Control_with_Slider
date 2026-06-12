import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = TeleopViewModel()
    @State private var showSettings = false
    
    var body: some View {
        ZStack {
            ARViewContainer(session: viewModel.session)
                .edgesIgnoringSafeArea(.all)
                
            VStack {
                HStack {
                    Circle()
                        .fill(viewModel.isConnected ? Color.green : Color.red)
                        .frame(width: 12, height: 12)
                    Text(viewModel.isConnected ? "Connected" : "Disconnected")
                        .foregroundColor(.white)
                        .font(.caption)
                        .bold()
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.6))
                        .cornerRadius(8)
                    
                    Spacer()
                    
                    Button(action: {
                        withAnimation {
                            showSettings.toggle()
                        }
                    }) {
                        Image(systemName: "gearshape.fill")
                            .foregroundColor(.white)
                            .padding(10)
                            .background(Color.black.opacity(0.6))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal)
                
                if showSettings {
                    VStack(spacing: 12) {
                        TextField("IP Address", text: $viewModel.serverIP)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                        TextField("Port", text: $viewModel.serverPort)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .keyboardType(.numberPad)
                        Button("Connect") {
                            viewModel.connect()
                            withAnimation {
                                showSettings = false
                            }
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 16)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                    }
                    .padding()
                    .background(Color.white.opacity(0.95))
                    .cornerRadius(12)
                    .padding(.horizontal)
                }
                
                ControlButtons()
                    .padding(.top, 24)
                Spacer()
                StartTeleopButton()
                    .padding(.bottom, 64)
            }
        }
        .environmentObject(viewModel)
        .onAppear {
            viewModel.connect()
        }
    }
}

#Preview {
    ContentView()
}

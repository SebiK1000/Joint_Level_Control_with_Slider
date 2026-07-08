import SwiftUI

struct ContentView: View {
    @EnvironmentObject var viewModel: TeleopViewModel
    @State private var showSettings = false
    @State private var isTimerRunning = false
    @State private var elapsedSeconds = 0
    @State private var timerTask: Task<Void, Never>?

    private var formattedElapsedTime: String {
        let minutes = elapsedSeconds / 60
        let seconds = elapsedSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private func toggleTimer() {
        if isTimerRunning {
            timerTask?.cancel()
            timerTask = nil
            isTimerRunning = false
        } else {
            elapsedSeconds = 0
            isTimerRunning = true
            timerTask = Task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    if Task.isCancelled { break }
                    elapsedSeconds += 1
                }
            }
        }
    }

    var body: some View {
        VStack {
            ZStack {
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

                HStack(spacing: 8) {
                    Button(action: {
                        toggleTimer()
                    }) {
                        Text(isTimerRunning ? "Stop" : "Start")
                            .foregroundColor(.white)
                            .font(.caption)
                            .bold()
                    }
                    Text(formattedElapsedTime)
                        .foregroundColor(.white)
                        .font(.caption)
                        .bold()
                        .monospacedDigit()
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.6))
                .cornerRadius(8)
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

            Spacer()
        }
        .onAppear {
            viewModel.connect()
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(TeleopViewModel())
}

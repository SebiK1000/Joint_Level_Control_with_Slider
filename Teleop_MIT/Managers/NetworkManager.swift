import Foundation

class NetworkManager: NSObject, ObservableObject, StreamDelegate {
    private var socket: OutputStream?
    
    @Published var serverIP: String {
        didSet { UserDefaults.standard.set(serverIP, forKey: "serverIP") }
    }
    @Published var serverPort: String {
        didSet { UserDefaults.standard.set(serverPort, forKey: "serverPort") }
    }
    
    @Published var isConnected = false
    
    override init() {
        self.serverIP = UserDefaults.standard.string(forKey: "serverIP") ?? "10.10.10.201"
        self.serverPort = UserDefaults.standard.string(forKey: "serverPort") ?? "6789"
        super.init()
    }
    
    deinit {
        disconnect()
    }
    
    func connect() {
        disconnect()

        guard let port = UInt16(serverPort) else {
            print("Invalid port (must be 1–65535)")
            return
        }

        var readStream: Unmanaged<CFReadStream>?
        var writeStream: Unmanaged<CFWriteStream>?

        CFStreamCreatePairWithSocketToHost(nil, serverIP as CFString, UInt32(port), &readStream, &writeStream)
        readStream?.release() // Not used — release to avoid leak

        socket = writeStream?.takeRetainedValue()
        socket?.delegate = self
        socket?.schedule(in: .main, forMode: .default)
        socket?.open()
    }
    
    func disconnect() {
        if let socket = socket {
            socket.close()
            socket.remove(from: .main, forMode: .default)
            socket.delegate = nil
        }
        socket = nil
        DispatchQueue.main.async {
            self.isConnected = false
        }
    }
    
    func sendData(_ data: String) {
        guard let socket = socket, socket.hasSpaceAvailable else {
            print("Socket not available for sending data")
            return
        }

        // Append newline delimiter so the receiver can frame individual messages
        guard let dataToSend = (data + "\n").data(using: .utf8) else {
            print("Failed to encode data as UTF-8")
            return
        }
        dataToSend.withUnsafeBytes {
            let bytes = $0.bindMemory(to: UInt8.self).baseAddress!
            let written = socket.write(bytes, maxLength: dataToSend.count)
            if written < 0 {
                print("Socket write failed: \(socket.streamError?.localizedDescription ?? "unknown error")")
            }
        }
    }
    
    func sendCommand(_ command: TeleopCommand) {
        sendData(command.rawValue)
    }
    
    func stream(_ aStream: Stream, handle eventCode: Stream.Event) {
        switch eventCode {
        case .openCompleted:
            print("Socket connection established")
            DispatchQueue.main.async { self.isConnected = true }
        case .errorOccurred:
            print("Socket error occurred")
            DispatchQueue.main.async { self.disconnect() }
        case .endEncountered:
            print("Socket end encountered")
            DispatchQueue.main.async { self.disconnect() }
        default:
            break
        }
    }
}

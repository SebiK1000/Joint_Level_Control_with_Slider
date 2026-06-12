import Foundation
import ARKit
import Combine

/// ViewModel that wires ARTrackingService and NetworkManager together
/// and exposes all state the views need.
class TeleopViewModel: ObservableObject {
    private let trackingService: ARTrackingService
    private let networkManager: NetworkManager
    private var cancellables = Set<AnyCancellable>()

    /// Exposed for ARViewContainer; the session is owned by ARTrackingService.
    var session: ARSession { trackingService.session }

    // MARK: UI State
    @Published var startTrack = false
    @Published var isGripperOpen = true

    // MARK: Network Passthroughs
    @Published var isConnected = false
    @Published var serverIP: String = "" {
        didSet { networkManager.serverIP = serverIP }
    }
    @Published var serverPort: String = "" {
        didSet { networkManager.serverPort = serverPort }
    }

    init() {
        let nm = NetworkManager()
        let ts = ARTrackingService()
        networkManager = nm
        trackingService = ts

        // Route pose updates from the tracking service to the network layer
        ts.onPoseUpdate = { [weak nm] poseData in
            nm?.sendData(poseData)
        }

        // Keep isConnected in sync with NetworkManager
        nm.$isConnected
            .sink { [weak self] value in self?.isConnected = value }
            .store(in: &cancellables)

        // Prime the passthrough properties from NetworkManager's persisted values.
        // Assigned after phase-1 init; didSet fires but is a no-op (same value).
        serverIP = nm.serverIP
        serverPort = nm.serverPort
    }

    // MARK: Actions

    func connect() {
        networkManager.connect()
    }

    func startTracking() {
        startTrack = true
        trackingService.startTracking()
    }

    func stopTracking() {
        startTrack = false
        trackingService.stopTracking()
        networkManager.sendCommand(.end)
    }

    func toggleGripper() {
        isGripperOpen.toggle()
        print(isGripperOpen ? "Opening Gripper" : "Closing Gripper")
        networkManager.sendCommand(.gripper)
    }

    func sendCommand(_ command: TeleopCommand) {
        networkManager.sendCommand(command)
    }
}

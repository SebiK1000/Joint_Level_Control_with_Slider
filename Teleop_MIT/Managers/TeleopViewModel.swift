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

    /// Seven joint angles shown in the on-screen JointControlPanel.
    /// These are the values streamed with every <Start>/<Track> message.
    @Published var joints: [JointControlPanel.Joint] = JointControlPanel.Joint.franka

    /// True for 5 s after the Reset button is pressed; while true the slider
    /// is locked and a "Resetting" overlay is shown.
    @Published var isResetting = false

    /// True while a timed task trial is in progress. Toggled by `beginTask` /
    /// `endTask`; used by the top-bar task button to switch its label.
    @Published var taskInProgress = false
    private var taskStartTime: Date?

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

        // Keep isConnected in sync with NetworkManager
        nm.$isConnected
            .sink { [weak self] value in self?.isConnected = value }
            .store(in: &cancellables)

        // Emit <Track> with the seven joint angles whenever any joint value changes,
        // but only while the user is actively teleoperating (holding Start Teleop).
        $joints
            .dropFirst()
            .sink { [weak self] newJoints in
                guard let self = self, self.startTrack else { return }
                self.networkManager.sendData(self.payload(for: .track, joints: newJoints))
            }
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
        // Engage marker: one <Start> with the current joint values.
        // Subsequent <Track> updates are driven by the $joints sink in init.
        networkManager.sendData(payload(for: .start, joints: joints))
    }

    func stopTracking() {
        startTrack = false
        networkManager.sendData(payload(for: .end, joints: joints))
    }

    private func payload(for command: TeleopCommand, joints: [JointControlPanel.Joint]) -> String {
        let angles = joints
            .map { String(format: "%.1f", $0.angle) }
            .joined(separator: " ")
        return "\(command.rawValue) \(angles)"
    }

    func toggleGripper() {
        isGripperOpen.toggle()
        print(isGripperOpen ? "Opening Gripper" : "Closing Gripper")
        networkManager.sendCommand(.gripper)
    }

    func sendCommand(_ command: TeleopCommand) {
        networkManager.sendCommand(command)
    }

    /// Mark the start of a timed task trial. Emits `<TaskStart> <unixEpoch>`;
    /// ROS1 side should timestamp receipt with `rospy.Time.now()` for accurate
    /// cross-topic correlation (iOS/ROS clocks are not synchronized).
    func beginTask() {
        let now = Date()
        taskStartTime = now
        taskInProgress = true
        networkManager.sendData("\(TeleopCommand.taskStart.rawValue) \(now.timeIntervalSince1970)")
    }

    /// Mark the end of a timed task trial. Emits `<TaskEnd> <unixEpoch> <elapsedSeconds>`.
    /// The elapsed value is iOS-local (from the matching `beginTask` call).
    func endTask() {
        guard let start = taskStartTime else { return }
        let now = Date()
        let elapsed = now.timeIntervalSince(start)
        networkManager.sendData(
            "\(TeleopCommand.taskEnd.rawValue) \(now.timeIntervalSince1970) \(String(format: "%.3f", elapsed))"
        )
        taskStartTime = nil
        taskInProgress = false
    }

    /// Reset all joint angles to the configured home pose and notify the robot.
    /// Builds the new array up front so the `$joints` sink only fires once,
    /// then locks the slider for 5 s while the robot performs the reset.
    func reset() {
        var newJoints = joints
        for i in 0..<newJoints.count where i < JointControlPanel.Joint.resetAngles.count {
            newJoints[i].angle = newJoints[i].clamp(JointControlPanel.Joint.resetAngles[i])
        }
        joints = newJoints
        networkManager.sendCommand(.reset)

        isResetting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in
            self?.isResetting = false
        }
    }
}

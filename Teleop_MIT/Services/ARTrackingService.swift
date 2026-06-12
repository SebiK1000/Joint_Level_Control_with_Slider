import ARKit

/// Owns the ARSession and handles all AR tracking concerns.
/// Delivers pose payloads via a callback; has no knowledge of networking or UI.
class ARTrackingService: NSObject, ARSessionDelegate {
    let session = ARSession()
    private var isTracking = false
    private var initialPoseSent = false

    /// Called on every AR frame when tracking is active and accurate.
    var onPoseUpdate: ((String) -> Void)?

    override init() {
        super.init()
        session.delegate = self
        session.run(ARWorldTrackingConfiguration())
    }

    func startTracking() {
        isTracking = true
        initialPoseSent = false
    }

    func stopTracking() {
        isTracking = false
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard isTracking else { return }

        let pose = frame.camera.transform
        let t = SIMD3<Float>(pose.columns.3.x, pose.columns.3.y, pose.columns.3.z)
        let r = simd_quatf(pose)
        let command: TeleopCommand = initialPoseSent ? .track : .start

//        let poseData = "\(command.rawValue) \(t.x) \(t.y) \(t.z) \(r.vector.w) \(r.vector.x) \(r.vector.y) \(r.vector.z)"
        
        
        
        
        let poseData = "\(command.rawValue) \(1) \(2) \(3) \(4) \(r.vector.x) \(r.vector.y) \(r.vector.z)"
        
        
        print(poseData)

        if case .normal = frame.camera.trackingState {
            onPoseUpdate?(poseData)
        }

        if !initialPoseSent { initialPoseSent = true }
    }
}

import ARKit

/// Owns the ARSession used by the on-screen AR view.
/// Teleop messages are no longer frame-driven — they're sent in response
/// to joint-value changes from the UI — so this type just runs the session.
class ARTrackingService: NSObject {
    let session = ARSession()

    override init() {
        super.init()
        session.run(ARWorldTrackingConfiguration())
    }
}

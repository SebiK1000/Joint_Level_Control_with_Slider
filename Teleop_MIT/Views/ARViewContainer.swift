import SwiftUI
import ARKit

struct ARViewContainer: UIViewRepresentable {
    let session: ARSession
    
    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView()
        view.session = session
        return view
    }
    
    // Intentionally empty: the ARSession is managed externally by ARTrackingService,
    // so SwiftUI state diffs don't need to drive any view updates here.
    func updateUIView(_ uiView: ARSCNView, context: Context) {}
}

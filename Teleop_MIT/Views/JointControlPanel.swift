import SwiftUI
import CoreMotion

/// Reads device tilt around the device's lateral (X) axis using CoreMotion's fused gravity vector.
/// Drift-free (gravity-referenced) and unaffected by ARKit's session state.
final class TiltMonitor: ObservableObject {
    private let manager = CMMotionManager()
    /// Pitch angle in radians around the device's lateral (X) axis.
    /// Positive when the top edge of the phone (portrait) tips toward the user.
    private(set) var pitch: Double = 0
    /// False until CoreMotion delivers its first live sample after `start()`.
    /// Callers should gate on this to avoid using stale/zero readings.
    private(set) var hasFreshSample: Bool = false

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        hasFreshSample = false
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let self = self, let motion = motion else { return }
            // Gravity in device coordinates; portrait upright gives (0, -1, 0).
            // Project onto the Y/Z plane to get rotation about the lateral X axis.
            // Positive Z gravity component means the screen faces downward → top
            // edge tipped toward the user.
            self.pitch = atan2(motion.gravity.z, -motion.gravity.y)
            self.hasFreshSample = true
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
        hasFreshSample = false
    }
}

/// Self-contained joint control panel.
/// Drop this single file into any SwiftUI app — no external dependencies on Theme/Joint/ViewModel.
/// State (joint angles + current selection) lives in memory for the lifetime of the view; nothing
/// is persisted or pushed to a callback.
struct JointControlPanel: View {

    // MARK: - Nested model

    struct Joint: Identifiable, Equatable {
        let id: Int
        var angle: Double
        let minAngle: Double
        let maxAngle: Double

        var name: String { Self.labels[id] ?? "J\(id)" }
        var angleText: String { String(format: "%.1f", angle) }
        var rangeText: String { "\(Self.fmt(minAngle))° to \(Self.fmt(maxAngle))°" }
        func clamp(_ v: Double) -> Double { min(max(v, minAngle), maxAngle) }
        private static func fmt(_ v: Double) -> String { String(format: "%.0f", v) }

        private static let labels: [Int: String] = [
            1: "BASE",
            2: "SHOULDER",
            3: "ELBOW",
            4: "WRIST 1",
            5: "WRIST 2",
            6: "WRIST 3",
            7: "J7",
        ]

        static let franka: [Joint] = [
            Joint(id: 1, angle: -35, minAngle: -360, maxAngle: 360),
            Joint(id: 2, angle:  30, minAngle: -360, maxAngle: 360),
            Joint(id: 3, angle:  75, minAngle: -360, maxAngle: 360),
            Joint(id: 4, angle: -90, minAngle: -360, maxAngle: 360),
            Joint(id: 5, angle:  45, minAngle: -360, maxAngle: 360),
            Joint(id: 6, angle:  10, minAngle: -360, maxAngle: 360),
            Joint(id: 7, angle:   0, minAngle: -360, maxAngle: 360),
        ]

        /// Target joint angles applied by the Reset button.
        /// J1..J6 mirror a UR home-style pose (shoulder_pan, shoulder_lift, elbow,
        /// wrist_1, wrist_2, wrist_3); J7 is parked at 0°.
        static let resetAngles: [Double] = [-93.4, -84.8, 119.7, -124.9, -88.2, 2.3, 0.0]
    }

    // MARK: - State

    @EnvironmentObject var viewModel: TeleopViewModel
    @StateObject private var tilt = TiltMonitor()
    @State private var selectedID: Int = 1

    private var joints: [Joint] { viewModel.joints }

    // MARK: - Inlined styling (matches the current app look)

    private let accent       = Color(red: 0x1E/255, green: 0x5F/255, blue: 0xEB/255)
    private let title        = Color(red: 0x0F/255, green: 0x1E/255, blue: 0x3D/255)
    private let cardBorder   = Color(red: 0xE2/255, green: 0xE5/255, blue: 0xEB/255)
    private let subtleText   = Color(red: 0x8A/255, green: 0x93/255, blue: 0xA3/255)
    private let trackFill    = Color(red: 0xF1/255, green: 0xF3/255, blue: 0xF7/255)
    private let cornerRadius: CGFloat = 14

    // MARK: - Derived

    private var selectedIndex: Int { joints.firstIndex { $0.id == selectedID } ?? 0 }
    private var selected: Joint { joints[selectedIndex] }

    /// Joints rendered on the robot picture. J7 is intentionally hidden but still
    /// part of `viewModel.joints` so the network payload remains 7 angles wide.
    private var visibleJoints: [Joint] { joints.filter { $0.id <= 6 } }

    /// Relative (0–1) anchor positions for each joint card over the robot picture.
    /// Origin is top-left of the image. Cards sit next to each joint (not on top of
    /// it) in empty space around the arm.
    private static let anchors: [Int: CGPoint] = [
        1: CGPoint(x: 0.65, y: 0.85),   // BASE — right of the base plate
        2: CGPoint(x: 0.62, y: 0.55),   // SHOULDER — right of the shoulder joint
        3: CGPoint(x: 0.13, y: 0.20),   // ELBOW — above-left of the elbow joint
        4: CGPoint(x: 0.42, y: 0.05),   // WRIST 1 — above wrist 1
        5: CGPoint(x: 0.80, y: 0.05),   // WRIST 2 — above wrist 2
        6: CGPoint(x: 0.92, y: 0.62),   // WRIST 3 — below the gripper (safest clear spot)
    ]

    /// Native aspect ratio (width / height) of the RobotArm asset (802 × 1077).
    private let robotAspect: CGFloat = 802.0 / 1077.0

    // MARK: - Body

    var body: some View {
        VStack(spacing: 12) {
            ControlButtons()
                .padding(.top, 56)
            Spacer().frame(height: 24)
            HStack(spacing: 12) {
                robotWithJoints
                tiltIndicator
                    .frame(width: 40)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            holdButton
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 16)
    }

    // MARK: - Robot picture + joint overlay

    private var robotWithJoints: some View {
        GeometryReader { geo in
            ZStack {
                Image("RobotArm")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: geo.size.width, height: geo.size.height)

                ForEach(visibleJoints) { joint in
                    jointCard(for: joint)
                        .position(
                            x: (Self.anchors[joint.id]?.x ?? 0.5) * geo.size.width,
                            y: (Self.anchors[joint.id]?.y ?? 0.5) * geo.size.height
                        )
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                selectedID = joint.id
                            }
                        }
                }
            }
        }
        .aspectRatio(robotAspect, contentMode: .fit)
    }

    @ViewBuilder
    private func jointCard(for joint: Joint) -> some View {
        let isSelected = joint.id == selectedID
        VStack(spacing: 2) {
            Text(joint.name)
                .font(.system(size: 12, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.9)
            Text("\(joint.angleText)°")
                .font(.system(size: 11, weight: .heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.9)
        }
        .foregroundColor(isSelected ? .white : title)
        .padding(.horizontal, 5)
        .padding(.vertical, 4)
        .frame(width: 86, height: 42)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isSelected ? accent : Color.white)
                .shadow(color: Color.black.opacity(0.18), radius: 3, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isSelected ? Color.clear : cardBorder, lineWidth: 1.5)
        )
    }

    // MARK: - Tilt jog (velocity-mode: device pitch commands °/s)

    @State private var jogTimer: Timer? = nil
    @State private var lastTick: Date? = nil
    @State private var currentPitch: Double = 0
    /// Pitch (radians) captured from CoreMotion on the first fresh sample after
    /// engagement. `nil` while waiting for that sample; once set, all jog logic
    /// works on `tilt.pitch - zeroPitch` so the dot always starts centered.
    @State private var zeroPitch: Double? = nil

    /// Max angular velocity at full tilt, in degrees per second.
    /// Matches the robot's max_joint_delta / duration (10° / 0.7 s) so the on-screen
    /// angle can never advance faster than the real robot can follow.
    private let maxJogSpeed: Double = 10.0 / 0.7
    /// Phone pitch (radians) past the deadzone that maps to full jog speed (at 45° tilt).
    private let maxTilt: Double = 45.0 * .pi / 180.0
    /// Pitch deadzone (radians) around the captured zero where no motion is commanded.
    private let deadzone: Double = 10.0 * .pi / 180.0

    private var isJogging: Bool { jogTimer != nil }

    private var tiltIndicator: some View {
        VStack(spacing: 10) {
            Image(systemName: "minus.circle.fill")
                .font(.system(size: 18))
                .foregroundColor(subtleText)

            GeometryReader { geo in
                let usable = geo.size.height - 20
                let deadzoneHeight = CGFloat(deadzone / maxTilt) * usable
                let delta = currentPitch
                let normalized = max(-1.0, min(1.0, delta / maxTilt))
                // Positive pitch (top edge tipped toward the user) drives the
                // dot upward toward the "−" icon; the joint angle is decreased
                // in that direction (see the sign flip in tickJog()).
                let dotOffset = -CGFloat(normalized) * (usable / 2)

                ZStack {
                    Capsule()
                        .fill(trackFill)
                        .frame(width: 18)
                    Rectangle()
                        .fill(subtleText.opacity(0.25))
                        .frame(width: 18, height: deadzoneHeight)
                    Rectangle()
                        .fill(subtleText.opacity(0.5))
                        .frame(width: 18, height: 2)
                    Circle()
                        .fill(isJogging ? accent : subtleText)
                        .frame(width: 20, height: 20)
                        .offset(y: dotOffset)
                        .animation(.linear(duration: 0.05), value: dotOffset)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }

            Image(systemName: "plus.circle.fill")
                .font(.system(size: 18))
                .foregroundColor(subtleText)
        }
    }

    private var holdButton: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(isJogging ? accent : Color.white)
                .frame(height: 96)
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius)
                        .stroke(isJogging ? Color.clear : cardBorder, lineWidth: 1.5)
                )
                .shadow(color: accent.opacity(isJogging ? 0.4 : 0), radius: 6, y: 2)

            HStack(spacing: 10) {
                Image(systemName: "hand.tap.fill")
                    .font(.system(size: 20, weight: .bold))
                Text(isJogging ? "JOGGING" : "HOLD TO JOG")
                    .font(.system(size: 18, weight: .bold))
            }
            .foregroundColor(isJogging ? .white : title)

            if viewModel.isResetting {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(Color.black.opacity(0.75))
                    .frame(height: 96)
                    .overlay(
                        Text("Resetting…")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)
                    )
            }
        }
        .contentShape(Rectangle())
        .gesture(holdGesture)
        .allowsHitTesting(!viewModel.isResetting)
    }

    private var holdGesture: some Gesture {
        // minimumDistance: 0 — pressing the button engages teleop immediately
        // (matches the prior slider's touch-to-engage behavior).
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard jogTimer == nil else { return }
                tilt.start()
                // Leave currentPitch at 0 (dot centered) until CoreMotion delivers
                // its first live sample — see the guard in tickJog(). zeroPitch
                // is captured from that first sample so the dot starts centered.
                currentPitch = 0
                zeroPitch = nil
                viewModel.startTracking()
                startJogTimer()
            }
            .onEnded { _ in
                stopJogTimer()
                tilt.stop()
                viewModel.stopTracking()
                currentPitch = 0
                zeroPitch = nil
            }
    }

    private func startJogTimer() {
        lastTick = Date()
        jogTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { _ in
            tickJog()
        }
    }

    private func stopJogTimer() {
        jogTimer?.invalidate()
        jogTimer = nil
        lastTick = nil
    }

    private func tickJog() {
        // Wait for CoreMotion's first live sample after start() before applying
        // any velocity — otherwise a stale/zero `tilt.pitch` causes the dot to
        // jump on engagement.
        guard tilt.hasFreshSample else {
            lastTick = Date()
            return
        }
        let now = Date()
        let dt = lastTick.map { now.timeIntervalSince($0) } ?? (1.0 / 60.0)
        lastTick = now

        // Capture the phone's pitch at engagement as the neutral reference,
        // so any starting orientation maps to a centered dot / zero velocity.
        let zero = zeroPitch ?? tilt.pitch
        if zeroPitch == nil { zeroPitch = zero }

        let delta = tilt.pitch - zero
        currentPitch = delta

        let signed: Double
        if abs(delta) <= deadzone {
            signed = 0
        } else {
            signed = delta - (delta > 0 ? deadzone : -deadzone)
        }
        let range = maxTilt - deadzone
        let linear = max(-1.0, min(1.0, signed / range))
        // Tilting the top of the phone toward the user decreases the joint
        // angle; tilting it away increases it. The dot direction is preserved,
        // so the dot moves toward the "−" icon at the top when angle is
        // decreasing and toward the "+" icon at the bottom when increasing.
        let velocity = -linear * maxJogSpeed

        let current = selected.angle
        let newAngle = selected.clamp(current + velocity * dt)
        if newAngle != current {
            viewModel.joints[selectedIndex].angle = newAngle
        }
    }

}



#Preview {
    JointControlPanel()
        .environmentObject(TeleopViewModel())
}

import SwiftUI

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

        var name: String { "J\(id)" }
        var angleText: String { String(format: "%.1f", angle) }
        var rangeText: String { "\(Self.fmt(minAngle))° to \(Self.fmt(maxAngle))°" }
        func clamp(_ v: Double) -> Double { min(max(v, minAngle), maxAngle) }
        private static func fmt(_ v: Double) -> String { String(format: "%.0f", v) }

        static let franka: [Joint] = [
            Joint(id: 1, angle: -35, minAngle: -166, maxAngle: 166),
            Joint(id: 2, angle:  30, minAngle: -101, maxAngle: 101),
            Joint(id: 3, angle:  75, minAngle: -166, maxAngle: 166),
            Joint(id: 4, angle: -90, minAngle: -176, maxAngle:  -4),
            Joint(id: 5, angle:  45, minAngle: -166, maxAngle: 166),
            Joint(id: 6, angle:  10, minAngle:   -1, maxAngle: 215),
            Joint(id: 7, angle:   0, minAngle: -166, maxAngle: 166),
        ]

        /// Target joint angles applied by the Reset button.
        /// J1..J6 mirror a UR home-style pose (shoulder_pan, shoulder_lift, elbow,
        /// wrist_1, wrist_2, wrist_3); J7 is parked at 0°.
        static let resetAngles: [Double] = [-93.4, -84.8, 119.7, -124.9, -88.2, 2.3, 0.0]
    }

    // MARK: - State

    @EnvironmentObject var viewModel: TeleopViewModel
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

    // MARK: - Body

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                jointList
                    .frame(maxWidth: .infinity)
                ControlButtons()
                    .frame(maxWidth: .infinity)
            }
            jogSlider
        }
        .padding(16)
    }

    // MARK: - Joint list

    private var jointList: some View {
        VStack(spacing: 8) {
            ForEach(joints) { joint in
                row(for: joint)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            selectedID = joint.id
                        }
                    }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    @ViewBuilder
    private func row(for joint: Joint) -> some View {
        let isSelected = joint.id == selectedID
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(joint.name)
                    .font(.system(size: 18, weight: .bold))
                Spacer(minLength: 0)
                Text("\(joint.angleText)°")
                    .font(.system(size: 18, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            Text(joint.rangeText)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundColor(isSelected ? Color.white.opacity(0.85) : subtleText)
        }
        .foregroundColor(isSelected ? .white : title)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: cornerRadius)
                .fill(isSelected ? accent : Color.white)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(isSelected ? Color.clear : cardBorder, lineWidth: 1.5)
        )
    }

    // MARK: - Jog slider (velocity-mode: thumb offset commands °/s)

    @State private var dragOffset: CGFloat = 0
    @State private var jogTimer: Timer? = nil
    @State private var lastTick: Date? = nil

    private let thumbSize: CGFloat = 64
    private let maxTravel: CGFloat = 110
    /// Max angular velocity at full thumb travel, in degrees per second.
    private let maxJogSpeed: Double = 60.0

    private var jogSlider: some View {
        VStack(spacing: 10) {
            Text("ADJUST ANGLE OF SELECTED JOINT")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(accent)

            GeometryReader { geo in
                ZStack {
                    Capsule()
                        .fill(trackFill)
                        .overlay(
                            DottedTrack()
                                .stroke(subtleText.opacity(0.5),
                                        style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 16]))
                                .padding(.horizontal, 28)
                        )
                        .frame(height: 52)

                    Circle()
                        .fill(accent)
                        .frame(width: thumbSize, height: thumbSize)
                        .overlay(
                            Image(systemName: "arrow.left.and.right")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(.white)
                        )
                        .shadow(color: accent.opacity(0.4), radius: 6, y: 2)
                        .offset(x: dragOffset)
                        .gesture(dragGesture)
                        .allowsHitTesting(!viewModel.isResetting)

                    if viewModel.isResetting {
                        Capsule()
                            .fill(Color.black.opacity(0.75))
                            .frame(height: 52)
                            .overlay(
                                Text("Resetting…")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundColor(.white)
                            )
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .frame(height: 64)
        }
    }

    private var dragGesture: some Gesture {
        // minimumDistance: 0 — gesture activates the moment the finger lands on the thumb,
        // so touching the slider is what engages teleop (no separate Start button needed).
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                dragOffset = max(-maxTravel, min(maxTravel, value.translation.width))
                if jogTimer == nil {
                    viewModel.startTracking()
                    startJogTimer()
                }
            }
            .onEnded { _ in
                stopJogTimer()
                viewModel.stopTracking()
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    dragOffset = 0
                }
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
        let now = Date()
        let dt = lastTick.map { now.timeIntervalSince($0) } ?? (1.0 / 60.0)
        lastTick = now
        let velocity = (Double(dragOffset) / Double(maxTravel)) * maxJogSpeed
        let current = selected.angle
        let newAngle = selected.clamp(current + velocity * dt)
        if newAngle != current {
            viewModel.joints[selectedIndex].angle = newAngle
        }
    }

    private struct DottedTrack: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            let y = rect.midY
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
            return path
        }
    }
}


#Preview {
    JointControlPanel()
        .environmentObject(TeleopViewModel())
}



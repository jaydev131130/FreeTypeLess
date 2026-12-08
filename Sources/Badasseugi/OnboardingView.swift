import DictationCore
import SwiftUI

/// "설정 및 안내" 창의 내용. 한 줄 세로 열.
struct OnboardingView: View {
    @ObservedObject var coordinator: AppCoordinator
    @State private var microphone: PermissionStatus
    @State private var accessibility: PermissionStatus
    @State private var globeConflict: Bool
    @State private var testText = ""

    static let width: CGFloat = 520
    private static let refreshSeconds: Double = 1
    private static let testFieldHeight: CGFloat = 80
    private let timer = Timer.publish(every: OnboardingView.refreshSeconds, on: .main, in: .common).autoconnect()

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        _microphone = State(initialValue: coordinator.dependencies.permissions.microphone)
        _accessibility = State(initialValue: coordinator.dependencies.permissions.accessibility)
        _globeConflict = State(initialValue: coordinator.globeKeyConflict)
    }

    private var permissions: any PermissionProviding { coordinator.dependencies.permissions }
    private var settings: DictationCore.Settings { coordinator.state.settings }
    private var model: ModelState { coordinator.state.model }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                microphoneStep
                modelStep
                accessibilityStep
                if settings.hotkey == .fn { globeKeyStep }
                testStep
                Divider()
                notes
                Button(UIText.refresh, action: refresh)
            }
            .padding(24)
            .frame(width: Self.width, alignment: .leading)
        }
        .onReceive(timer) { _ in refresh() }
    }

    private func refresh() {
        coordinator.refreshAccessibility()
        microphone = permissions.microphone
        accessibility = permissions.accessibility
        globeConflict = coordinator.globeKeyConflict
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(AppText.appName).font(.title2.weight(.semibold))
            Text("\(UIText.currentHotkey): \(AppText.hotkeySummary(settings))").foregroundStyle(.secondary)
            if settings.hotkey == .fn {
                Text(AppText.fnKeyboardAdvice).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var microphoneStep: some View {
        StepRow(title: UIText.stepMicrophone, isDone: microphone == .granted) {
            Text(microphone == .granted ? UIText.granted : UIText.notGranted).foregroundStyle(.secondary)
            if microphone == .notDetermined {
                Button(UIText.requestMicrophone) {
                    Task {
                        _ = await permissions.requestMicrophone()
                        refresh()
                    }
                }
            } else if microphone == .denied {
                Button(UIText.openSettings) { permissions.openSettings(.microphone) }
            }
        }
    }

    private var modelStep: some View {
        StepRow(title: UIText.stepModel, isDone: model == .ready) {
            Text(model.statusText).foregroundStyle(.secondary)
            if case let .downloading(fraction) = model { ProgressView(value: fraction) }
            if model == .loading { ProgressView().controlSize(.small) }
            if model == .failed { Button(UIText.retry) { coordinator.startPrepare() } }
        }
    }

    private var accessibilityStep: some View {
        StepRow(title: UIText.stepAccessibility, isDone: accessibility == .granted) {
            Text(UIText.accessibilityExplain).font(.callout)
            Text(UIText.rebuildNote).font(.callout).foregroundStyle(.secondary)
            HStack {
                Button(UIText.promptAccessibility) { permissions.promptAccessibility() }
                Button(UIText.openSettings) { permissions.openSettings(.accessibility) }
            }
        }
    }

    private var globeKeyStep: some View {
        StepRow(title: UIText.stepGlobeKey, isDone: !globeConflict) {
            Text(globeConflict ? AppText.globeKeyAdvice : UIText.globeKeyDone).font(.callout)
            if globeConflict {
                Button(UIText.openKeyboardSettings) { GlobeKeySetting.openKeyboardSettings() }
            }
        }
    }

    private var testStep: some View {
        StepRow(title: UIText.stepTest, isDone: !testText.isEmpty) {
            Text(UIText.testHint).font(.callout)
            TextEditor(text: $testText)
                .font(.body)
                .frame(height: Self.testFieldHeight)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.4)))
        }
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(AppText.disclaimerLocal).font(.callout)
            Text(UIText.limitsTitle).font(.headline).padding(.top, 6)
            ForEach(UIText.limits, id: \.self) { line in
                Text("· \(line)").font(.callout).foregroundStyle(.secondary)
            }
        }
    }
}

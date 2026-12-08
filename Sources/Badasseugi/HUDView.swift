import DictationCore
import SwiftUI

/// 작은 알약 모양 표시의 내용. 시스템 글꼴과 SF Symbol만 쓴다.
struct HUDView: View {
    @ObservedObject var model: HUDModel

    private static let spacing: CGFloat = 10
    private static let horizontalPadding: CGFloat = 16
    private static let verticalPadding: CGFloat = 10
    private static let maxTextWidth: CGFloat = 420
    private static let barWidth: CGFloat = 56
    private static let barHeight: CGFloat = 4

    var body: some View {
        HStack(spacing: Self.spacing) {
            Image(systemName: model.content.symbolName)
                .foregroundStyle(model.content == .recording ? Color.red : Color.white)
            Text(model.content.text)
                .lineLimit(2)
                .frame(maxWidth: Self.maxTextWidth, alignment: .leading)
                .fixedSize(horizontal: true, vertical: false)
            accessory
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(Color.white)
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.vertical, Self.verticalPadding)
        .fixedSize()
    }

    @ViewBuilder private var accessory: some View {
        switch model.content {
        case .recording:
            LevelBar(level: model.level, width: Self.barWidth, height: Self.barHeight)
            ElapsedLabel(since: model.recordingStartedAt)
        case .transcribing:
            ProgressView().controlSize(.small).colorScheme(.dark)
        default:
            EmptyView()
        }
    }
}

private struct LevelBar: View {
    let level: Float
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(0.25))
            Capsule().fill(Color.white).frame(width: width * CGFloat(level))
        }
        .frame(width: width, height: height)
        .animation(.linear(duration: 0.08), value: level)
    }
}

/// 녹음 중에만 만들어지므로 대기 중에는 타이머가 없다.
private struct ElapsedLabel: View {
    let since: Date
    private static let tickSeconds: Double = 0.5

    var body: some View {
        TimelineView(.periodic(from: since, by: Self.tickSeconds)) { context in
            let seconds = max(0, Int(context.date.timeIntervalSince(since)))
            Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                .monospacedDigit()
        }
    }
}

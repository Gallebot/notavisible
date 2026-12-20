import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

struct NoteLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NoteActivityAttributes.self) { context in
            LiveActivityContent(state: context.state)
                .activityBackgroundTint(context.state.color.color)
                .activitySystemActionForegroundColor(context.state.color.foreground)
                .widgetURL(DeepLink.url(for: context.state.noteID))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 4) {
                        Text("📌")
                        Text("reReminder")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Button(intent: EndNoteActivityIntent()) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .frame(width: 28, height: 28)
                            .background(.white.opacity(0.15), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.text)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 6)
                }
            } compactLeading: {
                Text("📌")
            } compactTrailing: {
                // Solo el 📌 a la izquierda; sin texto.
                EmptyView()
            } minimal: {
                Text("📌")
            }
            .widgetURL(DeepLink.url(for: context.state.noteID))
            .keylineTint(context.state.color.border)
        }
        // Vista propia para el Smart Stack del Apple Watch.
        .supplementalActivityFamilies([.small])
    }
}

private struct LiveActivityContent: View {
    let state: NoteActivityAttributes.ContentState
    @Environment(\.activityFamily) private var family
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        if family == .small {
            watchCard
        } else {
            lockScreenCard
        }
    }

    private var lockScreenCard: some View {
        ReminderCard(text: state.text, color: state.color, isBlurred: isLuminanceReduced) {
            Button(intent: EndNoteActivityIntent()) {
                CloseCircle(color: state.color)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .overlay(ContainerRelativeShape().strokeBorder(state.color.border, lineWidth: 2))
    }

    /// Apple Watch: texto grande centrado y 📌 en la esquina inferior derecha.
    private var watchCard: some View {
        ZStack(alignment: .bottomTrailing) {
            Text(state.text)
                .font(.system(size: 28, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .blur(radius: isLuminanceReduced ? 8 : 0)
            Text("📌")
                .font(.system(size: 14))
        }
        .padding(10)
        .foregroundStyle(state.color.foreground)
        .background(state.color.color)
    }
}

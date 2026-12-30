import SwiftUI

/// 偽裝極簡黑底時鐘畫面：
/// 外觀像一般低調 OLED 電子錶面，觀眾瞥到完全不會起疑；
/// 輕點右半邊（62%）＝下一步、輕點左半邊（38%）＝上一步；
/// 最底部以極淡微小字低調提示目前步驟與連線狀態。
struct StealthClockView: View {
    @EnvironmentObject var session: WatchSessionManager
    @Environment(\.scenePhase) private var scenePhase

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_Hant_TW")
        f.dateFormat = "M月d日 E"
        return f
    }()

    private var stealthStatusText: String {
        if !session.isReachable {
            return "未連線"
        }
        if session.locked {
            return "已鎖定"
        }
        if session.totalSteps > 0 {
            let stepNum = min(session.stepIndex + 1, session.totalSteps)
            return session.effectName.isEmpty
                ? "\(stepNum)/\(session.totalSteps)"
                : "\(stepNum)/\(session.totalSteps) \(session.effectName)"
        }
        return "待命"
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // 偽裝極簡電子錶面
            TimelineView(.periodic(from: .now, by: 1.0)) { context in
                VStack(spacing: 2) {
                    Spacer(minLength: 6)

                    Text(Self.dateFormatter.string(from: context.date))
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.42))

                    Text(Self.timeFormatter.string(from: context.date))
                        .font(.system(size: 46, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(Color.white.opacity(0.92))
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 6)

                    // 底部極小淡灰進度提示（低調如系統微元件，僅魔術師看得懂）
                    HStack(spacing: 5) {
                        Circle()
                            .fill(session.isReachable
                                  ? (session.locked ? Color.orange.opacity(0.55) : Color.green.opacity(0.55))
                                  : Color.gray.opacity(0.35))
                            .frame(width: 5, height: 5)
                        Text(stealthStatusText)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(Color.white.opacity(0.28))
                            .lineLimit(1)
                    }
                    .padding(.bottom, 2)
                }
                .padding(.horizontal, 8)
            }
            .allowsHitTesting(false)

            // 全畫面隱形左右熱區（左 38% 上一步／右 62% 下一步）
            GeometryReader { geo in
                HStack(spacing: 0) {
                    Color.black.opacity(0.001)
                        .frame(width: geo.size.width * 0.38, height: geo.size.height)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            session.sendStepCommand("prev")
                        }

                    Color.black.opacity(0.001)
                        .frame(width: geo.size.width * 0.62, height: geo.size.height)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            session.sendStepCommand("next")
                        }
                }
            }
            .ignoresSafeArea()
        }
        .navigationBarHidden(true)
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                session.requestSync()
            }
        }
    }
}

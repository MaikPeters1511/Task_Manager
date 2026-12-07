import AppKit
import SwiftUI
import TaskManagerCore

// MARK: - Animated Startup Splash

@MainActor
struct SplashView: View {
    var language: AppLanguage = .german
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var logoScale: CGFloat = 0.78
    @State private var logoOpacity: Double = 0
    @State private var glowPulse: Bool = false
    @State private var textOpacity: Double = 0

    private var logoImage: NSImage? {
        guard let path = Bundle.main.path(forResource: "AppLogo", ofType: "png") else {
            return nil
        }
        return NSImage(contentsOfFile: path)
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.indigo.opacity(0.55), Color.black.opacity(0.92)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .background(.ultraThickMaterial)

            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .fill(Color.cyan.opacity(glowPulse ? 0.34 : 0.14))
                        .frame(width: 260, height: 260)
                        .blur(radius: 46)

                    if let logoImage {
                        Image(nsImage: logoImage)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: 168, height: 168)
                            .shadow(color: Color.cyan.opacity(0.5), radius: 24)
                    } else {
                        Image(systemName: "waveform.path.ecg.rectangle.fill")
                            .font(.system(size: 96))
                            .foregroundStyle(Color.cyan)
                    }
                }
                .scaleEffect(logoScale)
                .opacity(logoOpacity)
                .accessibilityHidden(true)

                VStack(spacing: 6) {
                    Text(language.text("Task-Manager", "Task Manager"))
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text(language.text("Prozesse · Leistung · Dienste", "Processes · Performance · Services"))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .opacity(textOpacity)

                ProgressView()
                    .controlSize(.small)
                    .opacity(textOpacity)
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text("Task-Manager wird gestartet", "Starting Task Manager"))
        .onAppear {
            if reduceMotion {
                logoScale = 1
                logoOpacity = 1
                textOpacity = 1
            } else {
                withAnimation(.spring(response: 0.7, dampingFraction: 0.72)) {
                    logoScale = 1
                    logoOpacity = 1
                }
                withAnimation(.easeOut(duration: 0.6).delay(0.35)) {
                    textOpacity = 1
                }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    glowPulse = true
                }
            }
        }
    }
}

#Preview("Splash") {
    SplashView()
        .frame(width: 900, height: 580)
}

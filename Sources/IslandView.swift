import SwiftUI

private let mint = Color(red: 0.39, green: 0.95, blue: 0.76)
private let apricot = Color(red: 1, green: 0.68, blue: 0.32)

private struct Silhouette: Shape {
    let floating: Bool
    let expanded: Bool

    func path(in r: CGRect) -> Path {
        let radius: CGFloat = expanded ? 25 : 15
        if floating { return Path(roundedRect: r, cornerRadius: radius) }
        let w = r.width
        let h = r.height
        let ear: CGFloat = 8
        var p = Path()
        p.move(to: .zero)
        p.addQuadCurve(to: CGPoint(x: ear, y: ear), control: CGPoint(x: ear, y: 0))
        p.addLine(to: CGPoint(x: ear, y: h - radius))
        p.addQuadCurve(to: CGPoint(x: ear + radius, y: h), control: CGPoint(x: ear, y: h))
        p.addLine(to: CGPoint(x: w - ear - radius, y: h))
        p.addQuadCurve(to: CGPoint(x: w - ear, y: h - radius), control: CGPoint(x: w - ear, y: h))
        p.addLine(to: CGPoint(x: w - ear, y: ear))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - ear, y: 0))
        p.closeSubpath()
        return p
    }
}

struct IslandView: View {
    @ObservedObject var island: Island
    @ObservedObject var audio: Audio
    private var clock: Countdown { island.countdown }
    private var expanded: Bool { island.mode == .open }
    private var outputIcon: String {
        if audio.isHeadphones { return audio.device.contains("AirPods") ? "airpods" : "headphones" }
        return audio.volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill"
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if expanded {
                controls.transition(.opacity.combined(with: .move(edge: .top)))
            } else if case .notice(let symbol, let text) = island.mode {
                Label(text, systemImage: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(mint).lineLimit(1).padding(.horizontal, 26)
                    .frame(height: 38)
            }
        }
        .frame(width: island.size.width, height: island.size.height, alignment: .top)
        .background(.black)
        .clipShape(Silhouette(floating: island.floating, expanded: island.mode != .small))
        .contentShape(Rectangle())
        .onHover(perform: island.hover)
        .animation(.smooth(duration: Island.transitionTime), value: island.mode)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
        .buttonStyle(.plain)
        .onChange(of: audio.device) { old, new in
            if !old.isEmpty && !new.isEmpty { island.notify(outputIcon, new) }
        }
        .onChange(of: audio.volume) { old, new in
            if let old, let new, abs(old - new) > 0.005 {
                island.notify(outputIcon, "Громкость · \(Int((new * 100).rounded()))%", duration: .seconds(1))
            }
        }
        .alert("Не удалось открыть Яндекс Музыку", isPresented: $island.launchError) {
            Button("Закрыть") {}
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            Group {
                if expanded {
                    Label("Cove", systemImage: "waveform").foregroundStyle(mint)
                } else if !clock.idle {
                    Text(clock.text).monospacedDigit().foregroundStyle(apricot)
                } else {
                    Image(systemName: outputIcon).foregroundStyle(mint)
                }
            }.frame(maxWidth: .infinity)
            Color.clear.frame(width: island.gap)
            HStack(spacing: 3) {
                if let battery = island.battery {
                    Text("\(battery.percent)%").monospacedDigit()
                    if battery.pluggedIn {
                        Image(systemName: battery.charging ? "bolt.fill" : "powerplug.fill")
                    }
                } else {
                    Image(systemName: "timer")
                }
            }
            .foregroundStyle((island.battery?.percent ?? 100) < 20 ? apricot : mint)
            .frame(maxWidth: .infinity)
        }
        .font(.system(size: 12, weight: .semibold, design: .rounded))
        .frame(height: island.top)
        .padding(.horizontal, island.floating ? 4 : 9)
        .contentShape(Rectangle())
        .onTapGesture { island.present(expanded ? .small : .open) }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(
                        clock.finished
                            ? "Время вышло" : clock.idle ? "Таймер" : clock.running ? "Осталось" : "Пауза"
                    )
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                    Text(clock.text)
                        .font(.system(size: 36, weight: .medium, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                }
                Spacer()
                Button {
                    island.reset()
                } label: {
                    Image(systemName: "arrow.counterclockwise").frame(width: 34, height: 34)
                        .background(.white.opacity(0.11), in: Circle())
                }.help("Сбросить таймер").disabled(clock.idle)
                Button {
                    island.toggle()
                } label: {
                    ZStack {
                        Circle().fill(apricot.opacity(0.14))
                        Circle().trim(from: 0, to: clock.progress)
                            .stroke(apricot, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName: clock.running ? "pause.fill" : "play.fill")
                            .foregroundStyle(apricot).font(.system(size: 18))
                    }.frame(width: 47, height: 47)
                }.help(clock.running ? "Пауза" : "Запустить таймер")
            }
            HStack(spacing: 6) {
                minuteButton(-1)
                ForEach([5, 15, 25, 45], id: \.self) { minutes in
                    Button {
                        island.reset(minutes)
                    } label: {
                        Text("\(minutes) мин").font(.system(size: 12, weight: .medium))
                            .frame(maxWidth: .infinity, minHeight: 28)
                            .background(
                                clock.minutes == minutes ? apricot.opacity(0.22) : .white.opacity(0.1),
                                in: Capsule()
                            )
                            .foregroundStyle(clock.minutes == minutes ? apricot : .white)
                    }.disabled(!clock.idle)
                }
                minuteButton(1)
            }
            Divider().overlay(.white.opacity(0.12))
            HStack(spacing: 10) {
                Button(action: openMusic) {
                    HStack(spacing: 7) {
                        Image(systemName: "music.note").foregroundStyle(.black)
                            .frame(width: 28, height: 28).background(.yellow, in: Circle())
                        Text("Яндекс Музыка").font(.system(size: 12, weight: .semibold))
                    }
                }.help("Открыть Яндекс Музыку")
                Spacer(minLength: 4)
                Image(systemName: outputIcon).font(.system(size: 13)).foregroundStyle(mint)
                if let level = audio.volume, audio.canSetVolume {
                    Slider(value: Binding(get: { audio.volume ?? level }, set: audio.setVolume), in: 0...1)
                        .tint(mint).frame(width: 100).controlSize(.small)
                        .accessibilityLabel("Громкость")
                } else {
                    Text("Внешний звук").font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack {
                Text(
                    audio.volumeError
                        ? "Громкость не изменилась" : audio.device.isEmpty ? "Аудиовыход не выбран" : audio.device
                ).lineLimit(1)
                Spacer()
                Button("Выйти из Cove") { NSApplication.shared.terminate(nil) }
            }
            .font(.system(size: 12)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 29).padding(.top, 5)
    }

    private func minuteButton(_ step: Int) -> some View {
        Button {
            island.reset(clock.minutes + step)
        } label: {
            Image(systemName: step > 0 ? "plus" : "minus").frame(width: 26, height: 28)
        }.disabled(!clock.idle || !(1...99).contains(clock.minutes + step))
    }

    private func openMusic() {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "ru.yandex.desktop.music")
        else {
            island.launchError = true
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: .init()) { _, error in
            if error != nil { Task { @MainActor in island.launchError = true } }
        }
    }
}

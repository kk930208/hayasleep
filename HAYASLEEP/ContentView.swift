import SwiftUI
import AVFoundation
import GoogleMobileAds
import AppTrackingTransparency
import StoreKit

// MARK: - Sound Engine
@Observable
class SoundEngine {
    static let shared = SoundEngine()
    private var audioPlayer: AVAudioPlayer? = nil
    private var noisePlayer: AVAudioPlayerNode? = nil
    private var noiseEngine: AVAudioEngine? = nil
    var currentType: SoundType? = nil
    var isPlaying = false
    var volume: Float = 0.8
    var timer: Timer? = nil
    var remainingSeconds: Int = 0
    var timerActive = false

    enum SoundType: String, CaseIterable {
        case fan      = "扇風機"
        case binaural = "バイノーラル"
        case campfire = "焚き火"
        case rain   = "雨音"
        case river  = "川のせせらぎ"
        case wave   = "波音"
        case forest = "森の朝"
        case train  = "電車の揺れ"

        var description: String {
            switch self {
            case .fan:      return "心地よい風のざわめき"
            case .binaural: return "脳波を眠りへ誘う音"
            case .campfire: return "パチパチ弾ける炎"
            case .rain:   return "降り注ぐ雨のリズム"
            case .river:  return "流れるせせらぎ"
            case .wave:   return "打ち寄せる波"
            case .forest: return "鳥のさえずりと風"
            case .train:  return "ガタンゴトンの揺れ"
            }
        }
        var icon: String {
            switch self {
            case .fan:      return "wind"
            case .binaural: return "waveform.badge.magnifyingglass"
            case .campfire: return "flame"
            case .rain:   return "cloud.rain"
            case .river:  return "drop"
            case .wave:   return "water.waves"
            case .forest: return "leaf"
            case .train:  return "tram.fill"
            }
        }

        var fileName: String? {
            switch self {
            case .fan:       return "fan2"
            case .binaural:  return "binaural"
            case .rain:      return "rain"
            case .river:  return "river"
            case .wave:   return "wave"
            case .forest: return "forest2"
            case .train:  return "train"
            case .campfire:  return "campfire"
            default: return nil
            }
        }
    }

    func play(_ type: SoundType) {
        stop()
        currentType = type
        if let fileName = type.fileName {
            playFile(fileName)
        } else {
            playNoise(type: type)
        }
        isPlaying = true
    }

    func stop() {
        timer?.invalidate(); timer = nil; timerActive = false; remainingSeconds = 0
        audioPlayer?.stop(); audioPlayer = nil
        noisePlayer?.stop(); noiseEngine?.stop()
        noisePlayer = nil; noiseEngine = nil
        isPlaying = false; currentType = nil
    }

    func setVolume(_ v: Float) {
        volume = v
        audioPlayer?.volume = v
        noisePlayer?.volume = v
    }

    func setTimer(minutes: Int) {
        timer?.invalidate()
        remainingSeconds = minutes * 60; timerActive = true
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.remainingSeconds > 0 { self.remainingSeconds -= 1 } else { self.stop() }
        }
    }

    func cancelTimer() { timer?.invalidate(); timer = nil; timerActive = false; remainingSeconds = 0 }
    var timerLabel: String { String(format: "%02d:%02d", remainingSeconds/60, remainingSeconds%60) }

    private func playFile(_ name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3") else {
            print("File not found: \(name).mp3"); return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer?.numberOfLoops = -1
            audioPlayer?.volume = (name == "forest" ? min(volume * 2.5, 1.0) : volume)
            audioPlayer?.play()
        } catch { print("Player error: \(error)") }
    }

    private func playNoise(type: SoundType) {
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        let SR: Float = 44100
        let format = AVAudioFormat(standardFormatWithSampleRate: Double(SR), channels: 1)!
        engine.connect(player, to: engine.mainMixerNode, format: format)
        player.volume = volume

        let N = Int(SR * 8)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(N)) else { return }
        buf.frameLength = AVAudioFrameCount(N)
        guard let ch = buf.floatChannelData?[0] else { return }

        switch type {
        case .fan:
            for i in 0..<N { ch[i] = Float.random(in: -1...1) * 0.38 }
        case .binaural:
            var b0:Float=0,b1:Float=0,b2:Float=0,b3:Float=0,b4:Float=0,b5:Float=0,b6:Float=0
            for i in 0..<N {
                let w = Float.random(in: -1...1)
                b0=0.99886*b0+w*0.0555179; b1=0.99332*b1+w*0.0750759
                b2=0.96900*b2+w*0.1538520; b3=0.86650*b3+w*0.3104856
                b4=0.55000*b4+w*0.5329522; b5 = -0.7616*b5-w*0.0168980
                b6=w*0.115926
                ch[i] = (b0+b1+b2+b3+b4+b5+b6)*0.11
            }
        case .campfire:
            // 2段積分で本物のブラウンノイズ（低域ごろごろ感）
            var acc1:Float=0, acc2:Float=0
            for i in 0..<N {
                acc1 = min(max(acc1 + Float.random(in: -1...1)*0.08, -1), 1)
                acc2 = min(max(acc2 + acc1*0.04, -1), 1)
                ch[i] = acc2 * 0.9
            }
        default: break
        }

        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            try engine.start()
            player.scheduleBuffer(buf, at: nil, options: .loops)
            player.play()
            noiseEngine = engine
            noisePlayer = player
        } catch { print("Noise error: \(error)") }
    }
}

// MARK: - Store
@Observable
class Store {
    var isPremium = false
    var isLoading = false
    var product: Product? = nil
    let productID = "com.kk.HAYASLEEP.premium"
    init() { Task { await loadProducts() } }
    func loadProducts() async {
        do { let p = try await Product.products(for: [productID]); product = p.first }
        catch { print("Product load error: \(error)") }
    }
    func purchase() async {
        guard let product else { return }
        isLoading = true; defer { isLoading = false }
        do {
            let result = try await product.purchase()
            if case .success(let v) = result, case .verified = v { isPremium = true }
        } catch { print("Purchase error: \(error)") }
    }
    func restore() async {
        isLoading = true; defer { isLoading = false }
        for await result in Transaction.currentEntitlements {
            if case .verified(let tx) = result, tx.productID == productID { isPremium = true }
        }
    }
}

// MARK: - AdMob Banner
struct BannerAdView: UIViewRepresentable {
    func makeUIView(context: Context) -> BannerView {
        let b = BannerView(adSize: AdSizeBanner)
        b.adUnitID = "ca-app-pub-3940256099942544/2934735716"
        b.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
        b.load(Request()); return b
    }
    func updateUIView(_ uiView: BannerView, context: Context) {}
}

// MARK: - Main View
struct ContentView: View {
    @State private var engine = SoundEngine.shared
    @State private var store = Store()
    @State private var showTimerSheet = false
    @State private var showPremiumSheet = false
    let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex:"0D1B2A"), Color(hex:"1B2838")],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("HAYASLEEP").font(.system(size: 24, weight: .bold)).foregroundColor(.white)
                        Text("睡眠サウンド").font(.system(size: 13)).foregroundColor(.white.opacity(0.5))
                    }
                    Spacer()
                    if !store.isPremium {
                        Button("Premium") { showPremiumSheet = true }
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14).padding(.vertical, 7)
                            .background(Color(hex:"4A90D9")).foregroundColor(.white)
                            .clipShape(Capsule()).buttonStyle(.plain).contentShape(Rectangle())
                    }
                }
                .padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 16)

                ScrollView {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(SoundEngine.SoundType.allCases, id: \.self) { type in
                            SoundCard(type: type, isSelected: engine.currentType == type) {
                                if engine.currentType == type { engine.stop() }
                                else { engine.play(type) }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                }

                Spacer()

                if engine.isPlaying {
                    VStack(spacing: 14) {
                        HStack(spacing: 12) {
                            Button {
                                if engine.volume > 0 {
                                    engine.setVolume(0)
                                } else {
                                    engine.setVolume(0.8)
                                }
                            } label: {
                                Image(systemName: engine.volume == 0 ? "speaker.slash.fill" : "speaker.fill")
                                    .foregroundColor(engine.volume == 0 ? .red.opacity(0.8) : .white.opacity(0.5))
                                    .font(.system(size: 18))
                            }
                            .buttonStyle(.plain).contentShape(Rectangle())
                            Slider(value: Binding(get: { Double(engine.volume) },
                                                  set: { engine.setVolume(Float($0)) }), in: 0...1)
                                .accentColor(Color(hex:"4A90D9"))
                            Image(systemName: "speaker.wave.3.fill").foregroundColor(.white.opacity(0.5))
                        }.padding(.horizontal, 24)

                        if engine.timerActive {
                            HStack(spacing: 8) {
                                Image(systemName: "timer")
                                Text(engine.timerLabel).font(.system(size: 16, weight: .semibold).monospacedDigit())
                                Button("キャンセル") { engine.cancelTimer() }
                                    .font(.system(size: 13)).foregroundColor(.red.opacity(0.8))
                            }.foregroundColor(.white)
                        } else {
                            Button { showTimerSheet = true } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "timer")
                                    Text("スリープタイマー")
                                }.font(.system(size: 14)).foregroundColor(.white.opacity(0.7))
                            }.buttonStyle(.plain).contentShape(Rectangle())
                        }
                    }.padding(.bottom, 12)
                }

                if !store.isPremium { BannerAdView().frame(height: 50) }
            }
        }
        .sheet(isPresented: $showTimerSheet) {
            TimerSheet(engine: engine, isPresented: $showTimerSheet, options: [15,30,60,90,120])
        }
        .sheet(isPresented: $showPremiumSheet) {
            PremiumSheet(store: store, isPresented: $showPremiumSheet)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                ATTrackingManager.requestTrackingAuthorization { _ in MobileAds.initialize() }
            }
        }
    }
}

// MARK: - Sound Card
struct SoundCard: View {
    let type: SoundEngine.SoundType
    let isSelected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack {
                    Circle().fill(isSelected ? Color(hex:"4A90D9") : Color.white.opacity(0.08))
                        .frame(width: 52, height: 52)
                    Image(systemName: type.icon).font(.system(size: 22))
                        .foregroundColor(isSelected ? .white : .white.opacity(0.6))
                }
                Text(type.rawValue).font(.system(size: 12, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .white.opacity(0.8)).multilineTextAlignment(.center)
                Text(type.description).font(.system(size: 10))
                    .foregroundColor(isSelected ? .white.opacity(0.8) : .white.opacity(0.4)).multilineTextAlignment(.center)
                if isSelected { SoundWaveView().frame(height: 18) }
            }
            .frame(maxWidth: .infinity).padding(.vertical, 18)
            .background(RoundedRectangle(cornerRadius: 16)
                .fill(isSelected ? Color(hex:"1A3A5C") : Color.white.opacity(0.05))
                .overlay(RoundedRectangle(cornerRadius: 16)
                    .stroke(isSelected ? Color(hex:"4A90D9") : Color.clear, lineWidth: 1.5)))
        }.buttonStyle(.plain).contentShape(Rectangle())
    }
}

struct SoundWaveView: View {
    @State private var phase = false
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<5, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2).fill(Color(hex:"4A90D9")).frame(width: 3)
                    .frame(height: phase ? CGFloat([12,18,8,16,10][i]) : CGFloat([6,10,14,8,12][i]))
                    .animation(.easeInOut(duration: 0.4).delay(Double(i)*0.08).repeatForever(autoreverses: true), value: phase)
            }
        }.onAppear { phase = true }
    }
}

struct TimerSheet: View {
    let engine: SoundEngine; @Binding var isPresented: Bool; let options: [Int]
    var body: some View {
        NavigationView {
            ZStack {
                Color(hex:"0D1B2A").ignoresSafeArea()
                VStack(spacing: 14) {
                    ForEach(options, id: \.self) { min in
                        Button { engine.setTimer(minutes: min); isPresented = false } label: {
                            Text("\(min)分後に停止").font(.system(size: 17)).foregroundColor(.white)
                                .frame(maxWidth: .infinity).padding(.vertical, 16)
                                .background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 12))
                        }.buttonStyle(.plain).contentShape(Rectangle())
                    }
                }.padding(24)
            }
            .navigationTitle("スリープタイマー").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button("キャンセル") { isPresented = false }.foregroundColor(Color(hex:"4A90D9"))
            }}
        }
    }
}

struct PremiumSheet: View {
    let store: Store; @Binding var isPresented: Bool
    var priceLabel: String { store.product?.displayPrice ?? "¥400" }
    var body: some View {
        NavigationView {
            ZStack {
                Color(hex:"0D1B2A").ignoresSafeArea()
                VStack(spacing: 28) {
                    Spacer()
                    Image(systemName: "moon.stars.fill").font(.system(size: 60)).foregroundColor(Color(hex:"4A90D9"))
                    VStack(spacing: 8) {
                        Text("HAYASLEEP Premium").font(.system(size: 22, weight: .bold)).foregroundColor(.white)
                        Text("広告なしで全サウンドをお楽しみいただけます")
                            .font(.system(size: 15)).foregroundColor(.white.opacity(0.6)).multilineTextAlignment(.center)
                    }
                    VStack(spacing: 12) {
                        FeatureRow(icon: "nosign", text: "広告を完全に非表示")
                        FeatureRow(icon: "moon.zzz.fill", text: "バックグラウンド再生")
                        FeatureRow(icon: "infinity", text: "買い切り・永久利用")
                    }.padding(.horizontal, 32)
                    Spacer()
                    VStack(spacing: 12) {
                        Button {
                            Task { await store.purchase(); if store.isPremium { isPresented = false } }
                        } label: {
                            Group {
                                if store.isLoading { ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)) }
                                else { Text("\(priceLabel) で購入（買い切り）").font(.system(size: 17, weight: .bold)).foregroundColor(.white) }
                            }
                            .frame(maxWidth: .infinity).padding(.vertical, 16)
                            .background(Color(hex:"4A90D9")).clipShape(RoundedRectangle(cornerRadius: 14))
                        }.buttonStyle(.plain).contentShape(Rectangle()).disabled(store.isLoading)
                        Button("購入を復元する") {
                            Task { await store.restore(); if store.isPremium { isPresented = false } }
                        }.font(.system(size: 14)).foregroundColor(.white.opacity(0.5)).buttonStyle(.plain)
                    }.padding(.horizontal, 24).padding(.bottom, 32)
                }
            }
            .navigationTitle("").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) {
                Button("閉じる") { isPresented = false }.foregroundColor(Color(hex:"4A90D9"))
            }}
        }
    }
}

struct FeatureRow: View {
    let icon: String; let text: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 16)).foregroundColor(Color(hex:"4A90D9")).frame(width: 24)
            Text(text).font(.system(size: 15)).foregroundColor(.white.opacity(0.85))
            Spacer()
        }
    }
}

extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var int: UInt64 = 0; Scanner(string: h).scanHexInt64(&int)
        self.init(red: Double((int>>16)&0xFF)/255, green: Double((int>>8)&0xFF)/255, blue: Double(int&0xFF)/255)
    }
}

#Preview { ContentView() }

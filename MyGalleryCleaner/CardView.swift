import SwiftUI
import Photos
import AVKit

struct CardView: View {
    let item: MediaItem
    let isSoundOn: Bool
    let isActive: Bool
    
    var onRemove: (_ direction: SwipeDirection) -> Void
    var onUndoKeep: () -> Void
    
    // Состояние перетаскивания
    @State private var offset: CGSize = .zero
    @State private var isVideoVisible: Bool = false
    
    // Состояние для вибрации
    @State private var hasVibrated: Bool = false
    
    enum SwipeDirection { case left, right, up }
    
    // Чувствительность свайпа
    private let threshold: CGFloat = 100
    
    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .center) {
                // 1. ФОН
                if let image = item.image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .blur(radius: 50)
                        .overlay(Color.black.opacity(0.3))
                        .clipped()
                } else {
                    Color.black
                }
                
                // 2. ОСНОВНОЙ КОНТЕНТ
                ZStack {
                    if item.isVideo {
                        VideoPlayerView(
                            asset: item.asset,
                            shouldPlay: isActive,
                            isSoundOn: isSoundOn
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .id("\(item.id)")
                    }
                    
                    if let image = item.image {
                        Image(uiImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(maxWidth: geometry.size.width, maxHeight: geometry.size.height)
                            .shadow(color: .black.opacity(0.4), radius: 15, x: 0, y: 5)
                            .opacity(isVideoVisible ? 0 : 1)
                            .animation(.easeInOut(duration: 0.2), value: isVideoVisible)
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .background(Color.black)
            .cornerRadius(0)
            .shadow(radius: 5)
            
            // --- ФИЗИКА И ЖЕСТЫ ---
            .offset(x: offset.width, y: offset.height)
            .rotationEffect(.degrees(Double(offset.width / 15)))
            .scaleEffect(abs(offset.height) > 100 ? 0.95 : 1)
            .gesture(
                DragGesture()
                    .onChanged { gesture in
                        self.offset = gesture.translation
                        
                        let isCrossingThreshold = abs(gesture.translation.height) > threshold || abs(gesture.translation.width) > threshold
                        
                        if isCrossingThreshold && !hasVibrated {
                            Haptics.selection()
                            hasVibrated = true
                        } else if !isCrossingThreshold {
                            hasVibrated = false
                        }
                    }
                    .onEnded { gesture in
                        hasVibrated = false
                        
                        let width = gesture.translation.width
                        let height = gesture.translation.height
                        
                        // --- ИСПРАВЛЕНИЕ: Передаем размер экрана (geometry.size) в функцию ---
                        if height < -threshold {
                            removeCard(direction: .up, screenSize: geometry.size)
                        }
                        else if width < -threshold {
                            removeCard(direction: .left, screenSize: geometry.size)
                        }
                        else if width > threshold {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                                self.offset = .zero
                            }
                            onUndoKeep()
                        }
                        else {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                                self.offset = .zero
                            }
                        }
                    }
            )
            .onAppear {
                if item.isVideo && isActive {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { isVideoVisible = true }
                }
            }
            .onChange(of: isActive) { oldValue, newValue in
                if !newValue {
                    isVideoVisible = false
                } else if item.isVideo {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { isVideoVisible = true }
                }
            }
        }
        .edgesIgnoringSafeArea(.all)
    }
    
    // --- ИСПРАВЛЕНИЕ: Принимаем screenSize как аргумент ---
    func removeCard(direction: SwipeDirection, screenSize: CGSize) {
        let duration = 0.3
        var endOffset: CGSize = .zero
        
        // Используем переданный размер экрана вместо глобального UIScreen
        switch direction {
        case .up:
            endOffset = CGSize(width: offset.width, height: -screenSize.height * 1.5)
        case .left:
            endOffset = CGSize(width: -screenSize.width * 1.5, height: offset.height + 100)
        case .right:
            endOffset = CGSize(width: screenSize.width * 1.5, height: offset.height)
        }
        
        withAnimation(.easeIn(duration: duration)) {
            self.offset = endOffset
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + duration * 0.4) {
            onRemove(direction)
        }
    }
}

struct VideoPlayerView: UIViewControllerRepresentable {
    let asset: PHAsset
    let shouldPlay: Bool
    let isSoundOn: Bool
    
    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.showsPlaybackControls = false
        controller.videoGravity = .resizeAspect
        controller.view.backgroundColor = .clear
        
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: .mixWithOthers)
        
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .highQualityFormat
        
        PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { item, _ in
            guard let item = item else { return }
            DispatchQueue.main.async {
                let player = AVPlayer(playerItem: item)
                player.isMuted = !self.isSoundOn
                controller.player = player
                
                if self.shouldPlay { player.play() }
                
                NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: player.currentItem, queue: .main) { _ in
                    player.seek(to: .zero)
                    player.play()
                }
                
                
            }
        }
        return controller
    }
    
    func updateUIViewController(_ uiViewController: AVPlayerViewController, context: Context) {
        guard let player = uiViewController.player else { return }
        
        player.isMuted = !isSoundOn
        
        if shouldPlay {
            if player.timeControlStatus != .playing { player.play() }
        } else {
            player.pause()
        }
    }
    
    static func dismantleUIViewController(_ uiViewController: AVPlayerViewController, coordinator: ()) {
        uiViewController.player?.pause()
        uiViewController.player?.replaceCurrentItem(with: nil)
        uiViewController.player = nil
    }
    
}




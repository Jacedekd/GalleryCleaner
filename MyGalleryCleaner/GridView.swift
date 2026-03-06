import SwiftUI
import Photos

struct GridView: View {
    @ObservedObject var viewModel: PhotoViewModel
    @Environment(\.dismiss) var dismiss
    
    let currentAssetId: String?
    let columns = [GridItem(.adaptive(minimum: 100), spacing: 2)]
    
    var body: some View {
        NavigationView {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 2) {
                        ForEach(viewModel.allAssets, id: \.localIdentifier) { asset in
                            Button(action: {
                                viewModel.jumpTo(asset: asset)
                                dismiss()
                            }) {
                                ThumbnailView(asset: asset)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 0)
                                            .stroke(Color.blue, lineWidth: asset.localIdentifier == currentAssetId ? 4 : 0)
                                    )
                            }
                            .id(asset.localIdentifier)
                        }
                    }
                }
                .navigationTitle("Все фото")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Закрыть") { dismiss() }
                    }
                }
                .onAppear {
                    if let targetId = currentAssetId {
                        // Убрали withAnimation - теперь прыжок мгновенный
                        DispatchQueue.main.async {
                            proxy.scrollTo(targetId, anchor: .center)
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct ThumbnailView: View {
    let asset: PHAsset
    @State private var image: UIImage?
    
    var body: some View {
        GeometryReader { proxy in
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: proxy.size.width, height: proxy.size.width)
                    .clipped()
            } else {
                Color.gray.opacity(0.2)
                    .onAppear { loadThumb() }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
    
    func loadThumb() {
        let manager = PHImageManager.default()
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.isNetworkAccessAllowed = true
        // Небольшой размер для скорости
        manager.requestImage(for: asset, targetSize: CGSize(width: 200, height: 200), contentMode: .aspectFill, options: options) { result, _ in
            self.image = result
        }
    }
}

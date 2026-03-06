import SwiftUI
import Photos
import Combine

struct MediaItem: Identifiable, Equatable {
    let id: String
    let asset: PHAsset
    let image: UIImage?
    let isVideo: Bool
    let creationDate: Date?
    let sizeString: String
}

class PhotoViewModel: ObservableObject {
    @Published var mediaStack: [MediaItem] = []
    @Published var trashItems: [PHAsset] = []
    @Published var allAssets: [PHAsset] = []
    @Published var trashBinIDs: [String] = []
    @Published var keptHistory: [MediaItem] = [] // История того, что оставили (свайп влево)
    
    @Published var totalAssetCount: Int = -1
    
    private var lastLoadedIndex: Int = 0
    private var isFetching: Bool = false
    private let trashKey = "virtualTrashBin_v2"
    
    // Размеры экрана (кешируем, чтобы не было ошибок Warning)
    private let screenWidth: CGFloat
    private let screenHeight: CGFloat
    private let screenScale: CGFloat
    
    init() {
        let screen = UIScreen.main
        self.screenWidth = screen.bounds.width
        self.screenHeight = screen.bounds.height
        self.screenScale = screen.scale
        
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [])
        try? AVAudioSession.sharedInstance().setActive(true)
        loadTrash()
        requestPermission()
    }
    
    func requestPermission() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            if status == .authorized || status == .limited {
                self.fetchAllAssets()
            }
        }
    }
    
    func fetchAllAssets(restoreToId: String? = nil) {
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        let assets = PHAsset.fetchAssets(with: fetchOptions)
        

        
        
        
        var all: [PHAsset] = []
        var trashAssets: [PHAsset] = []
        
        assets.enumerateObjects { asset, _, _ in
            if self.trashBinIDs.contains(asset.localIdentifier) {
                trashAssets.append(asset)
            } else {
                all.append(asset)
            }
        }
        
        DispatchQueue.main.async {
            self.allAssets = all
            self.trashItems = trashAssets
            self.totalAssetCount = all.count
            
            if let targetId = restoreToId, let index = all.firstIndex(where: { $0.localIdentifier == targetId }) {
                self.startSession(from: index)
            } else {
                self.startSession(from: 0)
            }
        }
    }
    
    func startSession(from index: Int) {
        self.lastLoadedIndex = index
        self.mediaStack.removeAll()
        loadNextBatch()
    }
    
    func jumpTo(asset: PHAsset) {
        guard let index = allAssets.firstIndex(of: asset) else { return }
        let singleItem = createItem(from: asset)
        self.mediaStack = [singleItem]
        self.lastLoadedIndex = index + 1
        loadNextBatch()
    }
    
    func loadNextBatch() {
        guard !isFetching else { return }
        if lastLoadedIndex >= allAssets.count { return }
        
        isFetching = true
        let batchSize = 15
        let endIndex = min(lastLoadedIndex + batchSize, allAssets.count)
        let assetsSlice = allAssets[lastLoadedIndex..<endIndex]
        lastLoadedIndex = endIndex
        
        DispatchQueue.global(qos: .userInteractive).async {
            var newItems: [MediaItem] = []
            for asset in assetsSlice {
                newItems.append(self.createItem(from: asset))
            }
            
            DispatchQueue.main.async {
                self.mediaStack.append(contentsOf: newItems)
                self.isFetching = false
            }
        }
    }
    
    private func createItem(from asset: PHAsset) -> MediaItem {
        let resource = PHAssetResource.assetResources(for: asset).first
        let size = resource?.value(forKey: "fileSize") as? Int ?? 0
        let sizeStr = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
        
        return MediaItem(
            id: asset.localIdentifier,
            asset: asset,
            image: self.getAssetThumbnail(asset: asset),
            isVideo: asset.mediaType == .video,
            creationDate: asset.creationDate,
            sizeString: sizeStr
        )
        
        
    }
    
    func checkLoadMore() {
        if mediaStack.count < 5 { loadNextBatch() }
    }
    
    func addToTrash(item: MediaItem) {
        trashBinIDs.append(item.id)
        trashItems.append(item.asset)
        totalAssetCount -= 1
        saveTrash()
        checkLoadMore()
    }
    
    // 1. ВЕРНУТЬ ИЗ КОРЗИНЫ (Для кнопки Undo)
    func undoTrash() {
        guard let lastAsset = trashItems.popLast() else { return }
        if let idIndex = trashBinIDs.firstIndex(of: lastAsset.localIdentifier) { trashBinIDs.remove(at: idIndex) }
        
        let item = createItem(from: lastAsset)
        // Возвращаем на самый верх стопки
        mediaStack.insert(item, at: 0)
        totalAssetCount += 1
        saveTrash()


    }
    
    // 2. ВЕРНУТЬ ПРОПУЩЕННОЕ (Для свайпа вправо)
    func undoKeep() {
        guard let lastKeptItem = keptHistory.popLast() else { return }
        
        // Возвращаем на самый верх стопки
        mediaStack.insert(lastKeptItem, at: 0)
    }
    
    func deleteEverythingInTrash(currentTopId: String?) {
        let assetsToDelete = trashItems
        let idsToDelete = trashBinIDs
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assetsToDelete as NSArray)
        } completionHandler: { success, error in
            if success {
                DispatchQueue.main.async {
                    self.trashItems.removeAll()
                    self.trashBinIDs.removeAll()
                    self.saveTrash()
                    self.allAssets.removeAll { idsToDelete.contains($0.localIdentifier) }
                    self.mediaStack.removeAll { idsToDelete.contains($0.id) }
                    if self.mediaStack.isEmpty { self.checkLoadMore() }
                    
                    
                }
            }
        }
    }
    
    func restoreFromTrash(asset: PHAsset) {
        if let index = trashBinIDs.firstIndex(of: asset.localIdentifier) { trashBinIDs.remove(at: index) }
        if let index = trashItems.firstIndex(of: asset) { trashItems.remove(at: index) }
        let item = createItem(from: asset)
        mediaStack.insert(item, at: 0)
        totalAssetCount += 1
        saveTrash()
    }
    
    private func getAssetThumbnail(asset: PHAsset) -> UIImage? {
        let manager = PHImageManager.default()
        let option = PHImageRequestOptions()
        option.isSynchronous = true
        option.deliveryMode = .highQualityFormat
        option.resizeMode = .exact
        
        let width = self.screenWidth * self.screenScale
        let height = self.screenHeight * self.screenScale
        
        var thumbnail: UIImage?
        
        manager.requestImage(for: asset, targetSize: CGSize(width: width, height: height), contentMode: .aspectFit, options: option) { result, _ in
            thumbnail = result
        }
        
        return thumbnail
        
    }
    
    private func saveTrash() { UserDefaults.standard.set(trashBinIDs, forKey: trashKey) }
    private func loadTrash() { if let saved = UserDefaults.standard.array(forKey: trashKey) as? [String] { trashBinIDs = saved } }
    
    
}

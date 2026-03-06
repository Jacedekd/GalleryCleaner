import SwiftUI

// --- ХЕЛПЕР ДЛЯ ВИБРАЦИИ ---
class Haptics {
    static func tap() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.prepare()
        generator.impactOccurred()
    }
    
    static func medium() {
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
    }
    
    static func success() {
        let generator = UINotificationFeedbackGenerator()
        generator.prepare()
        generator.notificationOccurred(.success)
    }
    
    static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.prepare()
        generator.selectionChanged()
    }
}

// --- СТИЛЬ ДЛЯ ПРУЖИНЯЩИХ КНОПОК ---
struct ScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct ContentView: View {
    @StateObject var viewModel = PhotoViewModel()
    @State private var showTrashView = false
    @State private var showGridView = false
    @State private var isSoundOn: Bool = false
    
    var body: some View {
        ZStack {
            Color.black.edgesIgnoringSafeArea(.all)
                .preferredColorScheme(.dark)
            
            VStack(spacing: 0) {
                // ВЕРХНЯЯ ПАНЕЛЬ
                HStack {
                    Button(action: {
                        Haptics.selection()
                        showGridView = true
                    }) {
                        HStack {
                            Text("Gallery")
                                .font(.headline)
                                .fontWeight(.bold)
                            Image(systemName: "chevron.down")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial)
                        .clipShape(Capsule())
                        .foregroundColor(.white)
                    }
                    .buttonStyle(ScaleButtonStyle())
                    
                    Spacer()
                    
                    if let topItem = viewModel.mediaStack.first {
                        VStack(alignment: .trailing) {
                            Text(topItem.creationDate?.formatted(date: .abbreviated, time: .omitted) ?? "")
                                .font(.caption).bold().foregroundColor(.white)
                            Text(topItem.sizeString)
                                .font(.caption2).foregroundColor(.gray)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.top, 50)
                .zIndex(2)
                
                Spacer()
                
                // СТЕК КАРТОЧЕК
                ZStack {
                    if !viewModel.mediaStack.isEmpty {
                        ForEach(viewModel.mediaStack.prefix(2).reversed()) { item in
                            let isTopCard = (item == viewModel.mediaStack.first)
                            
                            CardView(
                                item: item,
                                isSoundOn: isTopCard ? isSoundOn : false,
                                isActive: isTopCard,
                                onRemove: { direction in handleSwipe(item: item, direction: direction) },
                                // ТУТ ВАЖНО: Свайп вправо вызывает только возврат ПРОПУЩЕННОГО
                                onUndoKeep: { undoKeepOnly() }
                            )
                            .allowsHitTesting(isTopCard)
                            .scaleEffect(isTopCard ? 1 : 0.95)
                            .offset(y: isTopCard ? 0 : 10)
                            .opacity(isTopCard ? 1 : 0.6)
                            .animation(.spring(), value: isTopCard)
                        }
                    }
                    else if viewModel.totalAssetCount == 0 {
                        VStack(spacing: 20) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 80))
                                .foregroundColor(.green)
                            Text("Всё чисто!")
                                .font(.title3)
                                .foregroundColor(.white)
                            Button("Начать заново") { viewModel.fetchAllAssets() }
                                .buttonStyle(.borderedProminent)
                        }
                    }
                    else {
                        ProgressView()
                            .scaleEffect(1.5)
                            .tint(.white)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                Spacer()
                
                // НИЖНЯЯ ПАНЕЛЬ
                HStack(spacing: 40) {
                    // КНОПКА UNDO (НАЗАД)
                    // ТУТ ВАЖНО: Кнопка вызывает только возврат из КОРЗИНЫ
                    ControlButton(icon: "arrow.uturn.backward", color: .yellow) {
                        undoTrashOnly()
                    }
                    // Активна ТОЛЬКО если есть что-то в корзине
                    .disabled(viewModel.trashBinIDs.isEmpty)
                    .opacity(viewModel.trashBinIDs.isEmpty ? 0.4 : 1)
                    
                    // Кнопка звука
                    ControlButton(icon: isSoundOn ? "speaker.wave.2.fill" : "speaker.slash.fill", color: isSoundOn ? .white : .gray) {
                        Haptics.selection()
                        isSoundOn.toggle()
                    }
                    
                    // Кнопка корзины
                    ZStack(alignment: .topTrailing) {
                        ControlButton(icon: "trash.fill", color: .red) {
                            Haptics.tap()
                            showTrashView = true
                        }
                        if !viewModel.trashItems.isEmpty {
                            Text("\(viewModel.trashItems.count)")
                                .font(.caption2).bold()
                                .padding(6)
                                .background(Color.white)
                                .foregroundColor(.red)
                                .clipShape(Circle())
                                .offset(x: 10, y: -10)
                        }
                    }
                }
                .padding(.bottom, 40)
            }
        }
        .sheet(isPresented: $showTrashView) {
            TrashView(viewModel: viewModel, currentMainPhotoId: viewModel.mediaStack.first?.id)
        }
        .sheet(isPresented: $showGridView) {
            GridView(viewModel: viewModel, currentAssetId: viewModel.mediaStack.first?.id)
        }
        .onAppear {
            if viewModel.mediaStack.isEmpty { viewModel.checkLoadMore() }
        }
    }
    
    struct ControlButton: View {
        let icon: String
        let color: Color
        let action: () -> Void
        var body: some View {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(color)
                    .frame(width: 60, height: 60)
                    .background(Color.gray.opacity(0.3))
                    .clipShape(Circle())
            }
            .buttonStyle(ScaleButtonStyle())
        }
    }
    
    func handleSwipe(item: MediaItem, direction: CardView.SwipeDirection) {
        isSoundOn = false
        
        if let index = viewModel.mediaStack.firstIndex(of: item) {
            viewModel.mediaStack.remove(at: index)
        }
        
        switch direction {
        case .left:
            Haptics.selection()
            // Добавляем в историю "Оставленных"
            viewModel.keptHistory.append(item)
            
        case .up:
            Haptics.medium()
            viewModel.addToTrash(item: item)
            // При удалении в корзину историю "Оставленных" не трогаем
            
        case .right:
            break
        }
        
        viewModel.checkLoadMore()
    }
    
    // Функция для КНОПКИ (Корзина)
    func undoTrashOnly() {
        Haptics.tap()
        if !viewModel.trashBinIDs.isEmpty {
            isSoundOn = false
            withAnimation {
                viewModel.undoTrash()
            }
        }
    }
    
    // Функция для СВАЙПА ВПРАВО (История оставленных)
    func undoKeepOnly() {
        if !viewModel.keptHistory.isEmpty {
            Haptics.tap()
            isSoundOn = false
            withAnimation(.spring()) {
                viewModel.undoKeep()
            }
        } else {
            // Если истории нет, можно дать короткую вибрацию ошибки
            Haptics.selection()
        }
    }
}

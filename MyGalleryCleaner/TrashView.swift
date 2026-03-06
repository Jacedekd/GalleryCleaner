import SwiftUI
import Photos

struct TrashView: View {
    @ObservedObject var viewModel: PhotoViewModel
    @Environment(\.dismiss) var dismiss
    
    let currentMainPhotoId: String?
    let columns = [GridItem(.adaptive(minimum: 100), spacing: 2)]
    
    var body: some View {
        NavigationView {
            ZStack(alignment: .bottom) {
                Color.black.edgesIgnoringSafeArea(.all)
                
                ScrollView {
                    if viewModel.trashItems.isEmpty {
                        VStack(spacing: 20) {
                            Image(systemName: "trash.slash")
                                .font(.system(size: 60))
                                .foregroundColor(.gray)
                            Text("Корзина пуста, радной")
                                .foregroundColor(.gray)
                        }
                        .padding(.top, 100)
                    } else {
                        LazyVGrid(columns: columns, spacing: 2) {
                            // Теперь trashItems это массив PHAsset
                            ForEach(viewModel.trashItems, id: \.localIdentifier) { asset in
                                ZStack(alignment: .bottomTrailing) {
                                    // Используем ThumbnailView для умной загрузки/Users/azizkazakbaev/Desktop/MyGalleryCleaner/MyGalleryCleaner/TrashView.swift
                                    ThumbnailView(asset: asset)
                                    
                                    Button(action: { viewModel.restoreFromTrash(asset: asset) }) {
                                        Image(systemName: "arrow.uturn.backward.circle.fill")
                                            .font(.title2)
                                            .foregroundColor(.white)
                                            .background(Color.blue)
                                            .clipShape(Circle())
                                        
                                    }
                                    .padding(4)
                                }
                            }
                        }
                        .padding(.bottom, 100)
                        
                        
                    }
                }
                
                if !viewModel.trashItems.isEmpty {
                    VStack {
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                            .frame(height: 50)
                            .allowsHitTesting(false)
                        
                        Button(action: {
                            viewModel.deleteEverythingInTrash(currentTopId: currentMainPhotoId)
                            dismiss()
                        }) {
                            Text("Удалить всё к чертям собачьим(\(viewModel.trashItems.count))")
                                .font(.headline)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red)
                                .cornerRadius(16)
                                .padding(.horizontal)
                                .padding(.bottom)
                        }
                    }
                }
            }
            .navigationTitle("Мусарня")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Готово роднулька") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

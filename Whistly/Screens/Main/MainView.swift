import SwiftUI
import StoreKit

struct MainView: View {
    @Environment(\.openURL) var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(MainContainer.self) private var viewModel
    @AppStorage("shouldShowRateAlert") private var shouldShowRateAlert = true
    @AppStorage("shouldShowReviewAlert") private var shouldShowReviewAlert = true
    @State private var showAppStoreAlert = false
    @State private var shownAskReview = false
    @State private var triggerActionToReview = false
    @AppStorage("lastCloudSaveDate") private var lastSaveDateTimestamp: Double = 0
    @State private var lastSaveTime: Date?
    
    
    
    @State private var openSettings: Bool = false
    @State private var openTuneManager = false
    @State private var viewMode: ViewMode = .fingerChart
    @State private var showRenameDialog = false
    @State private var newTuneName = ""
    @State private var showKeyDialog = false
    @State private var newKeyName = ""
    
    var body: some View {
        VStack(spacing: 16, content: {
            HStack {
                Text(viewModel.storage.loadedTune?.title ?? "Import any ABC")
                    .font(.headline).bold()
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .onTapGesture {
                        if let tune = viewModel.storage.loadedTune {
                            newTuneName = tune.title
                            showRenameDialog = true
                        }
                    }
                    .disabled(viewModel.storage.loadedTune == nil)
                HStack(spacing: 8) {
                    Menu {
                        ForEach(TuneType.allCases, id: \.self) { type in
                            Button {
                                viewModel.storage.updateLoadedTune { tune in
                                    tune.tuneType = type
                                }
                            } label: {
                                Text(type.rawValue)
                            }
                        }
                    } label: {
                        Text(viewModel.storage.loadedTune?.tuneType.rawValue ?? "tune")
                            .font(.headline).bold()
                            .foregroundStyle(viewModel.storage.loadedTune?.tuneType == .unknown ? .textSecondary :  .white)
                    }
                    .disabled(viewModel.storage.loadedTune == nil)
                    
                    if let tune = viewModel.storage.loadedTune {
                        Text("in")
                            .font(.headline)
                            .foregroundStyle(.textSecondary)
                        
                        Button {
                            newKeyName = tune.originalKey ?? tune.detectedKey ?? ""
                            showKeyDialog = true
                        } label: {
                            Text(tune.originalKey ?? tune.detectedKey ?? "Key")
                                .font(.headline).bold()
                                .foregroundStyle(.white)
                        }
                        .disabled(viewModel.storage.loadedTune == nil)
                    }
                    
                    if let tune = viewModel.storage.loadedTune {
                        Menu {
                            ForEach(0...3, id: \.self) { rating in
                                Button {
                                    viewModel.storage.updateLoadedTune { tune in
                                        tune.rating = rating
                                    }
                                    viewModel.storage.updateTune(tune.id) { tune in
                                        tune.rating = rating
                                    }
                                } label: {
                                    HStack {
                                        Text(String(repeating: "★", count: rating) + String(repeating: "☆", count: 3 - rating))
                                        if tune.rating == rating {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 2) {
                                ForEach(0..<3) { index in
                                    Image(systemName: index < tune.rating ? "star.fill" : "star")
                                        .font(.system(size: 12))
                                        .foregroundColor(index < tune.rating ? .yellow : .gray.opacity(0.5))
                                }
                            }
                        }
                        .disabled(false)
                    }
                }
                Spacer()
                
                Menu {
//                    Button { //TODO in settings
//                        // TODO Auth
//                    } label: {
//                        Text("Sign/Log in")
//                        Image(systemName: "person.circle")
//                    }
                    Button {
                        openTuneManager.toggle()
                    } label: {
                        Text("Load")
                        Image(systemName: "square.and.arrow.up")
                    }
                    Button {
                        openSettings.toggle()
                    } label: {
                        Text("Settings")
                        Image(systemName: "gearshape.fill")
                    }
                } label: {
                    Image(systemName: "line.3.horizontal")
                        .font(.system(size: 20))
                        .padding(8)
                        .contentShape(.circle)
                }
            }
            .padding(.vertical, 16)
            
            if viewModel.storage.loadedTune != nil {
                TuneAndWhistleSectionView()
            NotesVizualizationView(viewMode: $viewMode)
            MeasureSelectorView()
            PositionInfoSectionView()
            TempoSectionView()
            Spacer()
            PlaybackControlsSectionView()
            } else {
                Spacer()
                VStack(spacing: 24) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 64))
                        .foregroundColor(.textTertiary)
                    
                    VStack(spacing: 8) {
                        Text("Нет загруженной мелодии")
                            .font(.title2)
                            .bold()
                            .foregroundColor(.textPrimary)
                        
                        Text("Загрузите ABC файл, чтобы начать")
                            .font(.body)
                            .foregroundColor(.textSecondary)
                    }
                    
                    Button {
                        openTuneManager.toggle()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.down")
                            Text("Загрузить мелодию")
                        }
                        .font(.headline)
                        .foregroundColor(.textPrimary)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(LinearGradient.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                Spacer()
                PlaybackControlsSectionView()
                    .disabled(true)
                    .opacity(0.5)
            }
        })
        .padding(.horizontal, 16)
        .background(BackgroundView())
        .onChange(of: triggerActionToReview, {
            if viewModel.premium.isSubscribed && shouldShowReviewAlert {
                shownAskReview.toggle()
            }
        })
        .alert("Do you like the app?", isPresented: $shownAskReview) {
            Button("No") {
                shouldShowReviewAlert = false
            }
            Button("Yes") {
                showAppStoreAlert = true
            }
            .keyboardShortcut(.defaultAction)
        } message: {
            Text("We Appreciate Your Feedback")
        }
        .alert("Please leave a review", isPresented: $showAppStoreAlert) {
            Button("Go to AppStore") {
                shouldShowReviewAlert = false
                openURL(URL(string: "https://apps.apple.com/app/id\(appID)?action=write-review")!)
            }
        } message: {
            Text("Positive reviews are a powerful motivation for us to excel")
        }
        .alert("Переименовать мелодию", isPresented: $showRenameDialog) {
            TextField("Название", text: $newTuneName)
            Button("Отмена", role: .cancel) {
                newTuneName = ""
            }
            Button("Сохранить") {
                if let tune = viewModel.storage.loadedTune,
                   !newTuneName.trimmingCharacters(in: .whitespaces).isEmpty {
                    viewModel.storage.updateTune(tune.id) { tune in
                        tune.title = newTuneName.trimmingCharacters(in: .whitespaces)
                    }
                    viewModel.storage.updateLoadedTune { tune in
                        tune.title = newTuneName.trimmingCharacters(in: .whitespaces)
                    }
                    newTuneName = ""
                }
            }
        } message: {
            if let tune = viewModel.storage.loadedTune {
                Text("Введите новое название для \"\(tune.title)\"")
            }
        }
        .alert("Изменить тональность", isPresented: $showKeyDialog) {
            TextField("Тональность", text: $newKeyName)
            Button("Отмена", role: .cancel) {
                newKeyName = ""
            }
            Button("Сохранить") {
                if let tune = viewModel.storage.loadedTune,
                   !newKeyName.trimmingCharacters(in: .whitespaces).isEmpty {
                    viewModel.storage.updateTune(tune.id) { tune in
                        tune.originalKey = newKeyName.trimmingCharacters(in: .whitespaces)
                    }
                    viewModel.storage.updateLoadedTune { tune in
                        tune.originalKey = newKeyName.trimmingCharacters(in: .whitespaces)
                    }
                    newKeyName = ""
                }
            }
        } message: {
            if let tune = viewModel.storage.loadedTune {
                Text("Введите тональность для \"\(tune.title)\"")
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $openTuneManager) {
            TuneManagerView()
        }
        .fullScreenCover(isPresented: $openSettings) {
            SettingsView()
                .environment(viewModel.authService)
        }
        #elseif os(macOS)
        .sheet(isPresented: $openTuneManager) {
            TuneManagerView()
        }
        .sheet(isPresented: $openSettings) {
            SettingsView()
                .environment(viewModel.authService)
        }
        #endif
        .onChange(of: scenePhase) { oldPhase, newPhase in
            if newPhase == .background || newPhase == .inactive {
                Task {
                    await autoSaveToCloud()
                }
            }
        }
        .onAppear {
            #if DEBUG
            DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: {
                viewModel.sequencer.startMeasure = 1
                viewModel.sequencer.endMeasure = 4
            })
            if let tune = viewModel.storage.tunesCache.first {
//            if let testTuneURL = Bundle.main.url(forResource: "testTune", withExtension: "abc"),
//               let tune = viewModel.storage.importFile(from: testTuneURL) {
                viewModel.storage.loadTune(tune, into: viewModel.sequencer)
            }
            #endif
        }
    }
    
    private func autoSaveToCloud() async {
        guard viewModel.authService.isAuthenticated else {
            return
        }
        
        let now = Date()
        if let lastSave = lastSaveTime, now.timeIntervalSince(lastSave) < 60 {
            return
        }
        
        print("☁️ Автосохранение при уходе в фон...")
        
        do {
            let tunes = viewModel.storage.fetchAllTunes()
            guard !tunes.isEmpty else {
                return
            }
            
            print("📦 Найдено мелодий для сохранения: \(tunes.count)")
            
            let tunesData: [String: [TuneModel]] = ["tunes": tunes]
            try await viewModel.authService.saveToCloud(data: tunesData, collection: "userData")
            
            print("✅ Автосохранение завершено успешно")
            await MainActor.run {
                lastSaveTime = now
                lastSaveDateTimestamp = now.timeIntervalSince1970
            }
        } catch {
            print("❌ Ошибка автосохранения: \(error.localizedDescription)")
        }
    }
}

#Preview {
    MainView()
        .environment(MainContainer())
}


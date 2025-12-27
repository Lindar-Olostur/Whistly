import SwiftUI

struct SettingsView: View {
    @Environment(AuthService.self) private var authService
    @Environment(MainContainer.self) private var viewModel
    @Environment(\.dismiss) var dismiss
    @AppStorage("lastCloudSaveDate") private var lastSaveDateTimestamp: Double = 0
    @State private var showingAuthSheet = false
    @State private var isLoading = false
    @State private var saveMessage: String?
    
    private var lastSaveDate: Date? {
        lastSaveDateTimestamp > 0 ? Date(timeIntervalSince1970: lastSaveDateTimestamp) : nil
    }
    
    private var lastSaveDateString: String {
        guard let date = lastSaveDate else {
            return "Никогда"
        }
        
        let formatter = DateFormatter()
        let calendar = Calendar.current
        
        if calendar.isDateInToday(date) {
            formatter.dateFormat = "HH:mm"
            return "Сегодня в \(formatter.string(from: date))"
        } else if calendar.isDateInYesterday(date) {
            formatter.dateFormat = "HH:mm"
            return "Вчера в \(formatter.string(from: date))"
        } else if calendar.dateInterval(of: .weekOfYear, for: date)?.contains(Date()) ?? false {
            formatter.dateFormat = "EEEE, HH:mm"
            formatter.locale = Locale(identifier: "ru_RU")
            return formatter.string(from: date).capitalized
        } else {
            formatter.dateStyle = .short
            formatter.timeStyle = .short
            formatter.locale = Locale(identifier: "ru_RU")
            return formatter.string(from: date)
        }
    }
    
    var body: some View {
        NavigationStack {
            List {
                Section("Облачное хранилище") {
                    if authService.isAuthenticated {
                        HStack {
                            Text("Вошел как")
                            Spacer()
                            Text(authService.currentUser?.email ?? "")
                                .foregroundStyle(.secondary)
                        }
                        
                        HStack {
                            Text("Последнее сохранение")
                            Spacer()
                            Text(lastSaveDateString)
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                        
                        Button {
                            Task {
                                await loadFromCloud()
                            }
                        } label: {
                            HStack {
                                if isLoading {
                                    ProgressView()
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "icloud.and.arrow.down")
                                }
                                Text("Загрузить из облака")
                            }
                        }
                        .disabled(isLoading)
                        
                        if let message = saveMessage {
                            Text(message)
                                .font(.caption)
                                .foregroundStyle(message.contains("успешно") || message.contains("загружено") ? .green : .red)
                        }
                        
                        Button("Выйти", role: .destructive) {
                            try? authService.signOut()
                        }
                    } else {
                        Button("Войти") {
                            showingAuthSheet = true
                        }
                    }
                }
            }
            #if os(iOS)
            .listStyle(.insetGrouped)
            #elseif os(macOS)
            .listStyle(.inset)
            #endif
            .navigationTitle("Настройки")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        #if os(iOS)
                        Image(systemName: "arrow.left")
                        #elseif os(macOS)
                        Text("Закрыть")
                        #endif
                    }
                    #if os(macOS)
                    .keyboardShortcut(.cancelAction)
                    #endif
                }
            }
            .sheet(isPresented: $showingAuthSheet) {
                AuthView()
                    .environment(authService)
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 380)
        #endif
    }
    
    
    private func loadFromCloud() async {
        print("☁️ Начало загрузки из облака...")
        isLoading = true
        saveMessage = nil
        
        do {
            print("📥 Загрузка данных из Firestore...")
            let tunesData: [String: [TuneModel]]? = try await authService.loadFromCloud(collection: "userData", type: [String: [TuneModel]].self)
            
            guard let data = tunesData, let tunes = data["tunes"] else {
                print("⚠️ Данные не найдены в облаке")
                await MainActor.run {
                    saveMessage = "Данные не найдены в облаке"
                    isLoading = false
                }
                return
            }
            
            print("📦 Загружено мелодий: \(tunes.count)")
            for (index, tune) in tunes.enumerated() {
                print("  \(index + 1). \(tune.title) (ID: \(tune.id))")
            }
            
            await MainActor.run {
                for tune in tunes {
                    viewModel.storage.saveTune(tune)
                }
                
                saveMessage = "Загружено \(tunes.count) мелодий из облака"
                isLoading = false
            }
            
            print("✅ Мелодии успешно загружены из облака")
        } catch {
            print("❌ Ошибка загрузки из облака: \(error)")
            print("   Детали: \(error.localizedDescription)")
            await MainActor.run {
                saveMessage = "Ошибка загрузки: \(error.localizedDescription)"
                isLoading = false
            }
        }
    }
}

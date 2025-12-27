import SwiftUI
import UniformTypeIdentifiers

enum SortOption: String, CaseIterable {
    case byName = "По названию"
    case byDate = "По дате"
    case byRating = "По оценке"
    
    var icon: String {
        switch self {
        case .byName: return "textformat.abc"
        case .byDate: return "calendar"
        case .byRating: return "star.fill"
        }
    }
}

struct TuneManagerView: View {
    @Environment(MainContainer.self) private var viewModel
    @Environment(\.dismiss) var dismiss
    @State private var showPicker = false
    @State private var importError: String?
    @State private var showError = false
    @State private var isLoading = false
    @State private var tuneToDelete: TuneModel?
    @State private var showDeleteConfirmation = false
    @State private var tuneToRename: TuneModel?
    @State private var showRenameDialog = false
    @State private var newTuneName = ""
    @State private var searchQuery = ""
    @State private var sortOption: SortOption = .byDate
    @State private var selectedTuneType: TuneType? = nil
    @State private var loadingTuneId: UUID?
    var onTuneImported: ((TuneModel) -> Void)?
    
    private var filteredTunes: [TuneModel] {
        var tunes: [TuneModel]
        if searchQuery.isEmpty {
            tunes = viewModel.storage.fetchAllTunes()
        } else {
            tunes = viewModel.storage.searchTunes(query: searchQuery)
        }
        
        if let selectedType = selectedTuneType {
            tunes = tunes.filter { $0.tuneType == selectedType }
        }
        
        switch sortOption {
        case .byName:
            return tunes.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .byDate:
            return tunes.sorted { $0.effectiveDateModified > $1.effectiveDateModified }
        case .byRating:
            return tunes.sorted { $0.rating > $1.rating }
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 0) {
                Button {
                    dismiss()
                } label: {
                    #if os(iOS)
                    Image(systemName: "arrow.left")
                        .font(.system(size: 20))
                    #elseif os(macOS)
                    Text("Закрыть")
                    #endif
                }
                #if os(macOS)
                .keyboardShortcut(.cancelAction)
                #endif
                Spacer()
                Button {
                    showPicker.toggle()
                } label: {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 20))
                }
            }
            
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.textSecondary)
                TextField("Поиск", text: $searchQuery)
                    .textFieldStyle(.plain)
                
                Menu {
                    Button {
                        selectedTuneType = nil
                    } label: {
                        HStack {
                            Text("Все типы")
                            if selectedTuneType == nil {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                    
                    Divider()
                    
                    ForEach(TuneType.allCases, id: \.self) { type in
                        Button {
                            selectedTuneType = type
                        } label: {
                            HStack {
                                Text(type.rawValue)
                                if selectedTuneType == type {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: selectedTuneType == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                        if selectedTuneType != nil {
                            Text(selectedTuneType!.rawValue)
                                .lineLimit(1)
                                .font(.system(size: 12))
                        }
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10))
                    }
                    .font(.system(size: 14))
                }
                
                Menu {
                    ForEach(SortOption.allCases, id: \.self) { option in
                        Button {
                            sortOption = option
                        } label: {
                            HStack {
                                Text(option.rawValue)
                                if sortOption == option {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: sortOption.icon)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10))
                    }
                    .font(.system(size: 14))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.fillSecondary)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            
            if filteredTunes.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 48))
                        .foregroundColor(.textTertiary)
                    Text(searchQuery.isEmpty ? "Нет мелодий" : "Ничего не найдено")
                        .foregroundColor(.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 60)
            } else {
                List {
                    ForEach(filteredTunes, id: \.id) { tune in
                        Button {
                            Task {
                                await loadTune(tune)
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Text(tune.title)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                Text(tune.tuneType == .unknown ? "" : tune.tuneType.rawValue)
                                Spacer()
                                HStack(spacing: 2) {
                                    ForEach(0..<3) { index in
                                        Image(systemName: index < tune.rating ? "star.fill" : "star")
                                            .font(.system(size: 10))
                                            .foregroundColor(index < tune.rating ? .yellow : .gray.opacity(0.5))
                                    }
                                }
                            }
                            .roundCard()
                        }
                        #if os(iOS)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                tuneToDelete = tune
                                showDeleteConfirmation = true
                            } label: {
                                Label("Удалить", systemImage: "trash")
                            }
                        }
                        #elseif os(macOS)
                        .contextMenu {
                            Button("Удалить", role: .destructive) {
                                tuneToDelete = tune
                                showDeleteConfirmation = true
                            }
                        }
                        #endif
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                #if os(iOS)
                .scrollContentBackground(.hidden)
                #endif
                .listRowSeparator(.hidden)
            }
        }
        .padding(.horizontal, 16)
        .background {
            BackgroundView()
        }
        .overlay {
            if loadingTuneId != nil {
                ZStack {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                    
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.5)
                            .tint(.white)
                        Text("Загрузка мелодии...")
                            .foregroundColor(.white)
                            .font(.headline)
                    }
                    .padding(24)
                    .background(Color.fillSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        .alert("Удалить мелодию?", isPresented: $showDeleteConfirmation) {
            Button("Отмена", role: .cancel) {
                tuneToDelete = nil
            }
            Button("Удалить", role: .destructive) {
                if let tune = tuneToDelete {
                    if viewModel.storage.loadedTune?.id == tune.id {
                        viewModel.storage.loadedTune = nil
                    }
                    viewModel.storage.deleteTune(tune.id)
                    tuneToDelete = nil
                }
            }
        } message: {
            if let tune = tuneToDelete {
                Text("Вы уверены, что хотите удалить \"\(tune.title)\"?")
            }
        }
        .alert("Переименовать мелодию", isPresented: $showRenameDialog) {
            TextField("Название", text: $newTuneName)
            Button("Отмена", role: .cancel) {
                tuneToRename = nil
                newTuneName = ""
            }
            Button("Сохранить") {
                if let tune = tuneToRename, !newTuneName.trimmingCharacters(in: .whitespaces).isEmpty {
                    viewModel.storage.updateTune(tune.id) { tune in
                        tune.title = newTuneName.trimmingCharacters(in: .whitespaces)
                    }
                    if viewModel.storage.loadedTune?.id == tune.id {
                        viewModel.storage.updateLoadedTune { tune in
                            tune.title = newTuneName.trimmingCharacters(in: .whitespaces)
                        }
                    }
                    tuneToRename = nil
                    newTuneName = ""
                }
            }
        } message: {
            if let tune = tuneToRename {
                Text("Введите новое название для \"\(tune.title)\"")
            }
        }
#if os(iOS)
        .sheet(isPresented: $showPicker) {
            DocumentPicker(
                allowedContentTypes: [
                    UTType(filenameExtension: "abc") ?? .data
                ],
                onDocumentPicked: { url in
                    isLoading = true
                    DispatchQueue.global(qos: .userInitiated).async {
                        let tune = viewModel.storage.importFile(from: url)
                        DispatchQueue.main.async {
                            isLoading = false
                            if let tune = tune {
                                viewModel.storage.loadTune(tune, into: viewModel.sequencer)
                                onTuneImported?(tune)
                                dismiss()
                            } else {
                                importError = "Can't load file"
                                showError = true
                            }
                        }
                    }
                }
            )
        }
#elseif os(macOS)
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: [
                UTType(filenameExtension: "abc") ?? .data
            ],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                isLoading = true
                DispatchQueue.global(qos: .userInitiated).async {
                    let tune = viewModel.storage.importFile(from: url)
                    DispatchQueue.main.async {
                        isLoading = false
                        if let tune = tune {
                            viewModel.storage.loadTune(tune, into: viewModel.sequencer)
                            onTuneImported?(tune)
                            dismiss()
                        } else {
                            importError = "Can't load file"
                            showError = true
                        }
                    }
                }
            case .failure:
                importError = "Can't open file"
                showError = true
            }
            }
        #endif
        #if os(macOS)
        .frame(minWidth: 480, minHeight: 400)
        #endif
    }
    
    private func loadTune(_ tune: TuneModel) async {
        await MainActor.run {
            loadingTuneId = UUID(uuidString: tune.id)
        }
        
        await withCheckedContinuation { continuation in
            viewModel.storage.loadTune(tune, into: viewModel.sequencer)
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                continuation.resume()
            }
        }
        
        await MainActor.run {
            loadingTuneId = nil
            dismiss()
        }
    }
}

#Preview {
    TuneManagerView()
        .environment(MainContainer())
}

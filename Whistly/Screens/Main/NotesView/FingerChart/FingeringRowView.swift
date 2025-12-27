
import SwiftUI

struct FingeringRowView: View {
    @Environment(MainContainer.self) private var viewModel
    
    let notes: [MIDINote]
    let currentBeat: Double
    let startBeatOffset: Double
    let baselineBeatWidth: CGFloat
    let rowHeight: CGFloat
    let totalWidth: CGFloat
    let offset: CGFloat
    let isPlaying: Bool
    let whistleKey: WhistleKey
    let viewWidth: CGFloat
    let beatsPerMeasure: Int
    
    private let symbolRowHeight: CGFloat = 10
    private let minNoteWidth: CGFloat = 20 // Увеличим минимум
    private let targetNoteWidth: CGFloat = 40 // Целевая ширина для комфортного чтения
    
    init(
        notes: [MIDINote],
        currentBeat: Double,
        startBeatOffset: Double,
        beatWidth: CGFloat,
        rowHeight: CGFloat,
        totalWidth: CGFloat,
        offset: CGFloat,
        isPlaying: Bool,
        whistleKey: WhistleKey,
        viewWidth: CGFloat,
        beatsPerMeasure: Int
    ) {
        self.notes = notes
        self.currentBeat = currentBeat
        self.startBeatOffset = startBeatOffset
        self.baselineBeatWidth = beatWidth
        self.rowHeight = rowHeight
        self.totalWidth = totalWidth
        self.offset = offset
        self.isPlaying = isPlaying
        self.whistleKey = whistleKey
        self.viewWidth = viewWidth
        self.beatsPerMeasure = beatsPerMeasure
    }
    
    private var actualStartBeat: Double {
            let firstNoteBeat = notes.first?.startBeat ?? startBeatOffset
            return min(firstNoteBeat, startBeatOffset)
        }
    
    // Подсчитываем реальное количество слотов в диапазоне
    private func countActualSlotsInRange(startBeat: Double, endBeat: Double) -> Int {
        let notesInRange = notes.filter { note in
            note.startBeat >= startBeat && note.startBeat < endBeat
        }
        
        guard !notesInRange.isEmpty else {
            return 1
        }
        
        var slotCount = 0
        var currentBeat = startBeat
        
        // Начальная пауза
        if let firstNote = notesInRange.first {
            if firstNote.startBeat > startBeat {
                slotCount += 1
                currentBeat = firstNote.startBeat
            }
        }
        
        for (index, note) in notesInRange.enumerated() {
            // Пауза перед нотой
            if note.startBeat > currentBeat {
                slotCount += 1
            }
            
            // Нота
            slotCount += 1
            currentBeat = min(note.endBeat, endBeat)
        }
        
        // Пауза в конце
        if currentBeat < endBeat {
            slotCount += 1
        }
        
        return slotCount
    }
    
    private var optimalPageSizeInBeats: Double {
        // Варианты зависят от размера такта
        let pageSizeInMeasures: [Double]
        
        if beatsPerMeasure >= 8 {
            // Для больших тактов (9/8, 12/8) не берем половинки
            pageSizeInMeasures = [4, 2, 1]
        } else {
            // Для обычных тактов можно половинки
            pageSizeInMeasures = [8, 4, 2, 1, 0.5]
        }
        
        let lastNoteBeat = notes.last?.endBeat ?? startBeatOffset
        let totalBeatsWithNotes = lastNoteBeat - actualStartBeat
        
        for measuresCount in pageSizeInMeasures {
            let pageSizeInBeats = measuresCount * Double(beatsPerMeasure)
            
            if pageSizeInBeats > totalBeatsWithNotes * 0.6 {
                continue
            }
            
            var maxSlots = 0
            let maxPagesToCheck = min(5, Int(ceil(totalBeatsWithNotes / pageSizeInBeats)))
            
            for pageIndex in 0..<maxPagesToCheck {
                let pageStart = actualStartBeat + Double(pageIndex) * pageSizeInBeats
                let pageEnd = pageStart + pageSizeInBeats
                let slotsOnPage = countActualSlotsInRange(startBeat: pageStart, endBeat: pageEnd)
                maxSlots = max(maxSlots, slotsOnPage)
            }
            
            if maxSlots == 0 { continue }
            
            let widthPerSlot = viewWidth / CGFloat(maxSlots)
            
            if widthPerSlot >= minNoteWidth {
                return pageSizeInBeats
            }
        }
        
        // Fallback - целый такт
        let fallback = Double(beatsPerMeasure)
        return fallback
    }
    
    // Разбиваем ноты на страницы
    private var notePages: [[MIDINote]] {
        var pages: [[MIDINote]] = []
        let pageSize = optimalPageSizeInBeats
        
        var currentPageStartBeat = startBeatOffset
        var currentPage: [MIDINote] = []
        
        for note in notes {
            let pageEnd = currentPageStartBeat + pageSize
            
            if note.startBeat >= currentPageStartBeat && note.startBeat < pageEnd {
                currentPage.append(note)
            } else if note.startBeat >= pageEnd {
                if !currentPage.isEmpty {
                    pages.append(currentPage)
                }
                
                let pagesFromStart = floor((note.startBeat - startBeatOffset) / pageSize)
                currentPageStartBeat = startBeatOffset + pagesFromStart * pageSize
                currentPage = [note]
            }
        }
        
        if !currentPage.isEmpty {
            pages.append(currentPage)
        }
        
        return pages
    }
    
    private var pages: [(pageIndex: Int, slots: [(note: MIDINote?, width: CGFloat, slotId: String)])] {
        var result: [(Int, [(MIDINote?, CGFloat, String)])] = []
        let pageSize = optimalPageSizeInBeats
        let beatWidth = baselineBeatWidth
        
        for (pageIndex, pageNotes) in notePages.enumerated() {
            var slots: [(note: MIDINote?, duration: Double, id: String)] = []
            
            let pageStartBeat = actualStartBeat + Double(pageIndex) * pageSize
            let pageEndBeat = pageStartBeat + pageSize
            var currentBeat = pageStartBeat
            
            // Начальная пауза
            if let firstNote = pageNotes.first, firstNote.startBeat > pageStartBeat {
                let gapDuration = firstNote.startBeat - pageStartBeat
                slots.append((nil, gapDuration, "page\(pageIndex)_gap_start"))
                currentBeat = firstNote.startBeat
            }
            
            for note in pageNotes {
                // Пауза между нотами
                if note.startBeat > currentBeat {
                    let gapDuration = note.startBeat - currentBeat
                    slots.append((nil, gapDuration, "page\(pageIndex)_gap\(slots.count)"))
                    currentBeat = note.startBeat
                }
                
                let noteEndOnPage = min(note.endBeat, pageEndBeat)
                if noteEndOnPage > currentBeat {
                    let noteDuration = noteEndOnPage - currentBeat
                    slots.append((note, noteDuration, "page\(pageIndex)_note\(note.id)"))
                    currentBeat = noteEndOnPage
                }
                
                if currentBeat >= pageEndBeat {
                    break
                }
            }
            
            // Пауза в конце - НО не больше 2 бит (половина такта максимум)
            if currentBeat < pageEndBeat {
                let gapDuration = min(pageEndBeat - currentBeat, 2.0)
                if gapDuration > 0.1 {
                    slots.append((nil, gapDuration, "page\(pageIndex)_gap_end"))
                }
            }
            
            guard !slots.isEmpty else { continue }
            
            let totalDuration = slots.reduce(0.0) { $0 + $1.duration }
            guard totalDuration > 0 else { continue }
            
            // Пропорциональное масштабирование
            var finalSlots: [(MIDINote?, CGFloat, String)] = []
            
            for slot in slots {
                let proportion = slot.duration / totalDuration
                var slotWidth = CGFloat(proportion) * viewWidth
                
                if slot.note != nil {
                    slotWidth = max(slotWidth, minNoteWidth)
                }
                
                finalSlots.append((slot.note, slotWidth, slot.id))
            }
            
            let totalWidth = finalSlots.reduce(0) { $0 + $1.1 }
            
            // Нормализуем если превышает
            if totalWidth > viewWidth {
                let scale = viewWidth / totalWidth
                finalSlots = finalSlots.map { slot in
                    let scaledWidth = slot.1 * scale
                    let finalWidth = slot.0 != nil ? max(scaledWidth, minNoteWidth * 0.7) : scaledWidth
                    return (slot.0, finalWidth, slot.2)
                }
            }
            
            result.append((pageIndex, finalSlots))
        }
        
        return result
    }
    
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(pages, id: \.pageIndex) { page in
                        HStack(spacing: 0) {
                            ForEach(Array(page.slots.enumerated()), id: \.offset) { index, slot in
                                if let note = slot.note {
                                    FingeringImageView(
                                        note: note,
                                        width: slot.width,
                                        whistleKey: whistleKey,
                                        currentBeat: currentBeat
                                    )
                                    .frame(width: slot.width, height: rowHeight - symbolRowHeight - 2)
                                    .padding(.vertical, 8)
                                    .id(slot.slotId)
                                } else {
                                    Color.clear
                                        .frame(width: slot.width, height: rowHeight)
                                        .id(slot.slotId)
                                }
                            }
                        }
                        .frame(width: viewWidth)
                        .id("page_\(page.pageIndex)")
                    }
                }
            }
            .onChange(of: currentBeat) { oldValue, newValue in
                let pageSize = optimalPageSizeInBeats
                
                if viewModel.scrollManager.handleBeatJump(
                    oldBeat: oldValue,
                    newBeat: newValue,
                    startBeatOffset: startBeatOffset,
                    pageSize: pageSize
                ) {
                    viewModel.scrollManager.scrollToStart(instant: true)
                }
                
                if isPlaying {
                    scrollToCurrentPosition(proxy: proxy, beat: newValue)
                }
            }
            .onChange(of: viewModel.scrollManager.scrollToStartTrigger) { _, _ in
                proxy.scrollTo("page_0", anchor: .leading)
            }
            .onAppear {
            }
        }
    }
    
    private func scrollToCurrentPosition(proxy: ScrollViewProxy, beat: Double) {
        guard !notes.isEmpty else { return }
        
        let currentNoteIndex: Int
        let currentNote: MIDINote
        
        if let foundIndex = notes.firstIndex(where: { note in
            note.startBeat <= beat && note.endBeat > beat
        }) {
            currentNoteIndex = foundIndex
            currentNote = notes[currentNoteIndex]
        } else {
            if beat >= notes.last?.endBeat ?? 0 {
                currentNoteIndex = notes.count - 1
                currentNote = notes[currentNoteIndex]
            } else {
                return
            }
        }
        
        let pageSize = optimalPageSizeInBeats
        let currentPage = Int((currentNote.startBeat - startBeatOffset) / pageSize)
        let remainingNotes = notes.count - currentNoteIndex - 1
        
        if viewModel.scrollManager.shouldScrollToStart(
            currentPage: currentPage,
            remainingItems: remainingNotes
        ) {
            // Добавляем задержку перед возвратом, чтобы последняя нота была видна
            // Конвертируем длительность ноты из битов в секунды
            let tempo = viewModel.sequencer.tempo
            let beatsPerSecond = tempo / 60.0
            let lastNoteDurationInSeconds = currentNote.duration / beatsPerSecond
            // Задержка = длительность ноты + небольшая пауза (0.2 сек), минимум 0.5 секунды
            let delay = max(lastNoteDurationInSeconds + 0.2, 0.5)
            viewModel.scrollManager.scrollToStartWithDelay(delay: delay, instant: true)
            return
        }
        
        if !viewModel.scrollManager.shouldScrollToPage(
            currentPage: currentPage,
            remainingItems: remainingNotes
        ) {
            return
        }
        
        guard currentPage < pages.count else { return }
        
        if let lastScrolledId = viewModel.scrollManager.lastScrolledNoteId,
           let lastScrolledNote = notes.first(where: { $0.id == lastScrolledId }) {
            let lastScrolledPage = Int((lastScrolledNote.startBeat - startBeatOffset) / pageSize)
            viewModel.scrollManager.setLastScrolledPage(lastScrolledPage)
        }
        
        viewModel.scrollManager.setLastScrolledNoteId(currentNote.id)
        viewModel.scrollManager.setLastScrolledPage(currentPage)
        
        proxy.scrollTo("page_\(currentPage)", anchor: .leading)
    }
}

#Preview {
    let testNotes: [MIDINote] = [
        MIDINote(pitch: 69, velocity: 80, startBeat: 0, duration: 1, channel: 0),
        MIDINote(pitch: 71, velocity: 80, startBeat: 1, duration: 1, channel: 0),
        MIDINote(pitch: 73, velocity: 80, startBeat: 2, duration: 1, channel: 0),
        MIDINote(pitch: 74, velocity: 80, startBeat: 3, duration: 1, channel: 0),
        MIDINote(pitch: 76, velocity: 80, startBeat: 4, duration: 1, channel: 0),
        MIDINote(pitch: 78, velocity: 80, startBeat: 5, duration: 1, channel: 0),
        MIDINote(pitch: 80, velocity: 80, startBeat: 6, duration: 1, channel: 0),
        MIDINote(pitch: 81, velocity: 80, startBeat: 7, duration: 1, channel: 0),
        MIDINote(pitch: 83, velocity: 80, startBeat: 8, duration: 1, channel: 0),
        MIDINote(pitch: 85, velocity: 80, startBeat: 9, duration: 1, channel: 0),
        MIDINote(pitch: 86, velocity: 80, startBeat: 10, duration: 1, channel: 0),
        MIDINote(pitch: 88, velocity: 80, startBeat: 11, duration: 1, channel: 0),
        MIDINote(pitch: 69, velocity: 80, startBeat: 12, duration: 1, channel: 0),
        MIDINote(pitch: 71, velocity: 80, startBeat: 13, duration: 1, channel: 0),
        MIDINote(pitch: 73, velocity: 80, startBeat: 14, duration: 1, channel: 0),
        MIDINote(pitch: 74, velocity: 80, startBeat: 15, duration: 1, channel: 0)
    ]
    
    FingeringRowView(
        notes: testNotes,
        currentBeat: 2.5,
        startBeatOffset: 0,
        beatWidth: 40,
        rowHeight: 135,
        totalWidth: 640,
        offset: 0,
        isPlaying: false,
        whistleKey: .D,
        viewWidth: 320,
        beatsPerMeasure: 4
    )
    .frame(width: 320, height: 135)
    .padding()
    .background(Color.bgPrimary)
    .environment(MainContainer())
}

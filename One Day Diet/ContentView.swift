//
//  ContentView.swift
//  One Day Diet
//
//  Created by Michael Collins on 1/6/24.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = ViewModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var showFaqSheet = false
    @State private var showStatsSheet = false
    @State private var showDatePickerSheet = false
    @State private var calendarHeight: CGFloat = 0
    @State private var calendarDoneHeight: CGFloat = 0
    @AppStorage(UserDefaultsKeys.showMacros) private var showMacros = false
    @AppStorage(UserDefaultsKeys.colorSchemePreference) private var colorSchemeRawValue: String = AppColorScheme.system.rawValue
    @State private var showVersionAlert = false
    @State private var showResetAlert = false
    @State private var undoFeedbackTrigger = false
    @State private var swipeInsertEdge: Edge = .trailing
    @State private var isAnimating = false
    private var whatsNewAlert = WhatsNewAlert()

    private func changeDate(by days: Int) {
        guard !isAnimating else { return }
        guard let newDate = Calendar.current.date(byAdding: .day, value: days, to: viewModel.currentDate) else { return }
        swipeInsertEdge = days > 0 ? .trailing : .leading
        isAnimating = true
        withAnimation(.easeInOut(duration: 0.2)) {
            viewModel.currentDate = newDate
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            isAnimating = false
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 20)
            .onEnded { value in
                // Clearly sideways, so a slightly diagonal scroll doesn't change the day
                guard abs(value.translation.width) > 50,
                      abs(value.translation.width) > abs(value.translation.height) * 2 else { return }
                if value.translation.width < 0 {
                    guard !Calendar.current.isDateInToday(viewModel.currentDate) else { return }
                    changeDate(by: 1)
                } else {
                    changeDate(by: -1)
                }
            }
    }

    private var menuButton: some View {
        Menu {
            Button("📊 Stats") { showStatsSheet = true }
            Button("🙋 FAQ / About") { showFaqSheet = true }
            Button("😎 What's New?") { showVersionAlert = true }
            Divider()
            Button(showMacros ? "🧪 Hide Macro Tracking " : "🧪 Show Macro Tracking") {
                showMacros.toggle()
            }
            Menu("🌙 Appearance") {
                ForEach(AppColorScheme.allCases, id: \.rawValue) { scheme in
                    Button {
                        colorSchemeRawValue = scheme.rawValue
                    } label: {
                        if colorSchemeRawValue == scheme.rawValue {
                            Label(scheme.rawValue, systemImage: "checkmark")
                        } else {
                            Text(scheme.rawValue)
                        }
                    }
                }
            }
            Divider()
            Button("🧼 Clear Visible Data", action: { viewModel.resetServings(for: viewModel.currentDate) })
            Button("💣 Clear All Data") { showResetAlert = true }
        } label: {
            Label("More", systemImage: "ellipsis")
        }
    }

    @ViewBuilder private var dayControls: some View {
        let isToday = Calendar.current.isDateInToday(viewModel.currentDate)
        Button("Previous Day", systemImage: "chevron.left") { changeDate(by: -1) }
        Button { showDatePickerSheet = true } label: {
            DayLabel(date: viewModel.currentDate)
        }
        .accessibilityLabel(viewModel.currentDate.displayLabel)
        .accessibilityIdentifier("currentDate")
        Button("Next Day", systemImage: "chevron.right") { changeDate(by: 1) }
            .disabled(isToday)
    }

    var body: some View {
        NavigationStack {
            content
                #if !targetEnvironment(macCatalyst)
                .navigationTitle("One Day Diet")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    // Large titles are always leading-aligned; keep the app's big centered title in the bar instead
                    ToolbarItem(placement: .principal) {
                        Text("One Day Diet")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                    }
                }
                #endif
                .systemBars(menu: { menuButton }, dayControls: { dayControls })
        }
        // Presented over the whole navigation stack, so centered cards cover the title and vertical bars too
        .adaptiveSheet(isPresented: $showDatePickerSheet, fitsContent: true) {
            // Fit the sheet or card to the calendar. Done stays put and the calendar scrolls when it doesn't
            // fit, such as on a landscape iPhone at the largest text sizes.
            VStack(spacing: 0) {
                ScrollView {
                    DatePicker("Select Date", selection: $viewModel.currentDate, in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .padding([.horizontal, .top])
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { calendarHeight = $0 }
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxHeight: calendarHeight > 0 ? calendarHeight : nil)
                Button("Done") { showDatePickerSheet = false }
                    .padding(.top, 20)
                    .padding(.bottom, 32)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { calendarDoneHeight = $0 }
            }
            .presentationDetents(calendarHeight > 0 ? [.height(calendarHeight + calendarDoneHeight)] : [.medium])
        }
        .adaptiveSheet(isPresented: $showVersionAlert, fitsContent: true) {
            WhatsNewView(title: whatsNewAlert.versionTitle) {
                showVersionAlert = false
            }
        }
        .adaptiveSheet(isPresented: $showFaqSheet) {
            FaqView() {
                showFaqSheet = false
            }
        }
        .adaptiveSheet(isPresented: $showStatsSheet) {
            StatsView(viewModel: viewModel) {
                showStatsSheet = false
            }
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            // The label stays put; only the number rolls to the new value, on a day change or a serving change
            let score = viewModel.calculateTotalScore()
            HStack(spacing: 0) {
                Text("Total Score: ")
                Text("\(score)")
                    .contentTransition(.numericText(value: Double(score)))
                    .animation(.snappy, value: score)
            }
            .font(.title)
            .padding(.top, 8)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("totalScore")

            // Only the table slides in and out when the date changes
            VStack(spacing: 0) {
                List {
                    ForEach(0..<foodGroupsData.count, id: \.self) { index in
                        FoodGroupStepperView(foodGroup: foodGroupsData[index], serving: $viewModel.selectedServings[index])
                            .onReceive(viewModel.$selectedServings) { _ in
                                viewModel.servingControlValueChanged(on: viewModel.currentDate)
                            }
                    }

                    if showMacros {
                        Text("MACROS (NOT SCORED)")
                            .foregroundStyle(Color.gray)

                        ForEach(0..<trackablesData.count, id: \.self) { index in
                            TrackableStepperView(trackable: trackablesData[index], servings: $viewModel.selectedTrackableServings[index])
                                .onReceive(viewModel.$selectedTrackableServings) { _ in
                                    viewModel.servingControlValueChanged(on: viewModel.currentDate)
                                }
                        }
                    }
                }
                // Same gap below the score as above it, instead of the list's default top margin
                .contentMargins(.top, 16, for: .scrollContent)
                .accessibilityIdentifier("servingsList")
            }
            // Use wide windows (iPhone Duo inner display, landscape) but keep rows readable on iPad
            .frame(maxWidth: 1000)
            .frame(maxWidth: .infinity)
            .id(viewModel.currentDate)
            .transition(.asymmetric(
                insertion: .move(edge: swipeInsertEdge),
                removal: .move(edge: swipeInsertEdge == .trailing ? .leading : .trailing)
            ))
        }
        // Swipe anywhere on the page to change days; the gesture only acts on mostly horizontal drags,
        // so the list still scrolls and the steppers still tap
        .contentShape(Rectangle())
        .simultaneousGesture(swipeGesture)
        // One background for header and list, so the score doesn't sit in a band of its own
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .onAppear {
            if whatsNewAlert.shouldShowAlert() {
                showVersionAlert = true
            }
            #if targetEnvironment(macCatalyst)
            if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene {
                windowScene.sizeRestrictions?.minimumSize = CGSize(width: 390, height: 600)
                windowScene.sizeRestrictions?.maximumSize = CGSize(width: 500, height: 950)
            }
            #endif
        }
        .alert("Warning", isPresented: $showResetAlert) {
            Button("Reset", role: .destructive) {
                viewModel.clearAllData()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will reset all application data. Are you sure?")
        }
        .onShake {
            viewModel.undoLastChange(for: viewModel.currentDate)
            undoFeedbackTrigger.toggle()
        }
        .sensoryFeedback(.impact(flexibility: .soft), trigger: viewModel.currentDate)
        .sensoryFeedback(.warning, trigger: undoFeedbackTrigger)
        .onDisappear {
            viewModel.saveData(for: viewModel.currentDate)
        }
        // Updates to today if you last launched the app yesterday
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                viewModel.checkAndUpdateDate()
            }
        }
        .preferredColorScheme(AppColorScheme(rawValue: colorSchemeRawValue)?.colorScheme)
    }
}

/// The date button's label: the full label ("Today", "Wed, Dec 9") in horizontal bars, and a compact
/// stacked weekday and day in the narrow vertical bar (iOS 27.1+, e.g. the iPhone Duo).
private struct DayLabel: View {
    let date: Date

    var body: some View {
        if #available(iOS 27.1, *) {
            VerticalBarAwareDayLabel(date: date)
        } else {
            Text(date.displayLabel)
        }
    }
}

@available(iOS 27.1, *)
private struct VerticalBarAwareDayLabel: View {
    @Environment(\.toolbarVerticalEdge) private var verticalEdge
    let date: Date

    var body: some View {
        if verticalEdge != nil {
            VStack(spacing: 0) {
                Text(date, format: .dateTime.weekday(.abbreviated))
                    .font(.caption2.weight(.semibold))
                    .textCase(.uppercase)
                Text(date, format: .dateTime.day())
                    .font(.headline)
            }
        } else {
            Text(date.displayLabel)
        }
    }
}

/// Puts the menu in the navigation bar and the day controls in the bottom toolbar. Where the system
/// shows a vertical bar (iOS 27.1+, e.g. the iPhone Duo's status column) both move into it.
/// On iPad the day controls sit at the leading end of the navigation bar instead, like Calendar's;
/// SwiftUI's bottom bar on iPad also logs a runtime warning about the view hierarchy.
private struct SystemBars<Menu: View, DayControls: View>: ViewModifier {
    @ViewBuilder var menu: () -> Menu
    @ViewBuilder var dayControls: () -> DayControls

    private var dayControlsPlacement: ToolbarItemPlacement {
        #if targetEnvironment(macCatalyst)
        // The Mac app runs as a scaled iPad app, but its window is phone-narrow; keep the bottom bar there
        return .bottomBar
        #else
        return UIDevice.current.userInterfaceIdiom == .pad ? .topBarLeading : .bottomBar
        #endif
    }

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing, content: menu)
                        .axisBehavior(.verticalPreferred)
                    ToolbarItemGroup(placement: dayControlsPlacement, content: dayControls)
                        .axisBehavior(.verticalPreferred)
                }
        } else {
            content
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing, content: menu)
                    ToolbarItemGroup(placement: dayControlsPlacement, content: dayControls)
                }
        }
    }
}

/// On iPhone windows wider than they are tall (iPhone Duo inner display, landscape) iOS pins sheets
/// to the leading edge. There we show a centered card instead; everywhere else it's a normal sheet.
private struct AdaptiveSheet<SheetContent: View>: ViewModifier {
    @Binding var isPresented: Bool
    var fitsContent: Bool
    @ViewBuilder var sheetContent: () -> SheetContent
    @State private var windowSize: CGSize = .zero

    private var useCard: Bool {
        UIDevice.current.userInterfaceIdiom == .phone && windowSize.width > windowSize.height
    }

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGSize.self) { $0.size } action: { windowSize = $0 }
            // Wait for the window size before presenting, and ignore the sheet's own dismissal when it is closing
            // only to hand over to the card (at launch, or on rotating to landscape) so the card still shows
            .sheet(isPresented: Binding(
                get: { isPresented && windowSize != .zero && !useCard },
                set: { if $0 || !useCard { isPresented = $0 } }
            ), content: sheetContent)
            .overlay {
                if isPresented && useCard {
                    ZStack {
                        Color.black.opacity(0.5)
                            .ignoresSafeArea()
                            .onTapGesture { isPresented = false }
                            .accessibilityHidden(true)
                        sheetContent()
                            .frame(maxWidth: 560, maxHeight: fitsContent ? nil : .infinity)
                            .background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 28, style: .continuous)
                                    .strokeBorder(Color(.separator), lineWidth: 0.5)
                            )
                            .shadow(radius: 20)
                            // Behave like a sheet for VoiceOver: keep focus in the card, and let escape close it
                            .accessibilityAddTraits(.isModal)
                            .accessibilityAction(.escape) { isPresented = false }
                            .padding(.vertical, 16)
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }
                }
            }
            .animation(.easeOut(duration: 0.2), value: isPresented && useCard)
    }
}

extension View {
    func systemBars<Menu: View, DayControls: View>(
        @ViewBuilder menu: @escaping () -> Menu,
        @ViewBuilder dayControls: @escaping () -> DayControls
    ) -> some View {
        modifier(SystemBars(menu: menu, dayControls: dayControls))
    }

    func adaptiveSheet<Content: View>(isPresented: Binding<Bool>, fitsContent: Bool = false, @ViewBuilder content: @escaping () -> Content) -> some View {
        modifier(AdaptiveSheet(isPresented: isPresented, fitsContent: fitsContent, sheetContent: content))
    }
}

@main
struct OneDayDiet: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

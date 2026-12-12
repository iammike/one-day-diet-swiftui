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
    @State private var datePickerSheetHeight: CGFloat = 0
    /// True when the system shows a vertical bar (the iPhone Duo's status column); the menu moves into it.
    @State private var hasVerticalBar = false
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
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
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
            Image(systemName: "ellipsis.circle")
                .font(.title2)
                .opacity(0.9)
        }
    }

    var body: some View {
        NavigationStack {
            content
                .verticalBarMenu(hasVerticalBar: $hasVerticalBar) { menuButton }
        }
    }

    private var content: some View {
        VStack {
            // With a vertical bar, the title and menu live in the system bars instead (see VerticalBarMenu)
            if !hasVerticalBar {
                ZStack {
                    HStack {
                    #if !targetEnvironment(macCatalyst)
                        Text("One Day Diet")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .frame(maxWidth: .infinity, alignment: .center)
                    #endif
                    }

                    HStack {
                        Spacer()
                        menuButton
                    }
                    #if !targetEnvironment(macCatalyst)
                    .padding(.trailing, 36)
                    #endif
                }
                #if targetEnvironment(macCatalyst)
                .padding()
                #endif
                .animation(nil, value: viewModel.currentDate)
            }

            // Animated container: slides in/out when date changes
            VStack {
                // Header: swipe gesture lives here only
                VStack {
                    HStack {
                        Button(action: { changeDate(by: -1) }) {
                            Image(systemName: "arrow.left")
                                .opacity(0.9)
                        }.padding()

                        Button(action: { showDatePickerSheet = true }) {
                            Text(viewModel.currentDate.displayLabel)
                                .font(.body)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color(.secondarySystemFill))
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .foregroundStyle(.primary)

                        Button(action: { changeDate(by: 1) }) {
                            Image(systemName: "arrow.right")
                                .opacity(Calendar.current.isDateInToday(viewModel.currentDate) ? 0 : 0.9)
                        }
                        .disabled(Calendar.current.isDateInToday(viewModel.currentDate))
                        .padding()
                    }
                    .padding(.bottom, 10)

                    Text("Total Score: \(viewModel.calculateTotalScore())")
                        .font(.title)
                }
                .contentShape(Rectangle())
                .simultaneousGesture(swipeGesture)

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
            }
            // Keep rows readable on wide windows (iPhone Duo inner display, iPad, landscape)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
            .id(viewModel.currentDate)
            .transition(.asymmetric(
                insertion: .move(edge: swipeInsertEdge),
                removal: .move(edge: swipeInsertEdge == .trailing ? .leading : .trailing)
            ))
        }
        .adaptiveSheet(isPresented: $showDatePickerSheet, fitsContent: true) {
            VStack(spacing: 20) {
                DatePicker("Select Date", selection: $viewModel.currentDate, in: ...Date(), displayedComponents: .date)
                    .datePickerStyle(.graphical)
                Button("Done") { showDatePickerSheet = false }
                    .padding(.bottom)
            }
            .padding()
            // Fit the sheet to the calendar so it isn't clipped on short windows (e.g. iPhone Duo inner display in landscape)
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { datePickerSheetHeight = $0 }
            .presentationDetents(datePickerSheetHeight > 0 ? [.height(datePickerSheetHeight)] : [.medium])
        }
        .onChange(of: viewModel.currentDate) { _, newValue in
            viewModel.updateData(for: newValue)
        }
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
        .adaptiveSheet(isPresented: $showVersionAlert) {
            WhatsNewView(title: whatsNewAlert.versionTitle) {
                showVersionAlert = false
            }
        }
        .alert("Warning", isPresented: $showResetAlert) {
            Button("Reset", role: .destructive) {
                viewModel.clearAllData()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This will reset all application data. Are you sure?")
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

/// Puts the menu in the system's vertical bar (iOS 27.1+, e.g. the iPhone Duo's status column) when there
/// is one, with the app title in the navigation bar. Elsewhere the navigation bar stays hidden and the
/// title and menu stay in the app's own header.
private struct VerticalBarMenu<Menu: View>: ViewModifier {
    @Binding var hasVerticalBar: Bool
    @ViewBuilder var menu: () -> Menu

    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content
                .background(VerticalBarEdgeReader(hasVerticalBar: $hasVerticalBar))
                .navigationTitle(hasVerticalBar ? "One Day Diet" : "")
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    if hasVerticalBar {
                        ToolbarItem(placement: .topBarTrailing, content: menu)
                            .axisBehavior(.verticalPreferred)
                    }
                }
                // The vertical bar hosts navigation bar items, so the bar must stay visible when it's present
                .toolbar(hasVerticalBar ? .automatic : .hidden, for: .navigationBar)
        } else {
            content
                .toolbar(.hidden, for: .navigationBar)
        }
    }
}

@available(iOS 27.1, *)
private struct VerticalBarEdgeReader: View {
    @Environment(\.toolbarVerticalEdge) private var verticalEdge
    @Binding var hasVerticalBar: Bool

    var body: some View {
        Color.clear
            .onChange(of: verticalEdge != nil, initial: true) { _, present in hasVerticalBar = present }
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
            .sheet(isPresented: Binding(
                get: { isPresented && !useCard },
                set: { isPresented = $0 }
            ), content: sheetContent)
            .overlay {
                if isPresented && useCard {
                    ZStack {
                        Color.black.opacity(0.5)
                            .ignoresSafeArea()
                            .onTapGesture { isPresented = false }
                        sheetContent()
                            .frame(maxWidth: 560, maxHeight: fitsContent ? nil : .infinity)
                            .background(.regularMaterial)
                            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 28, style: .continuous)
                                    .strokeBorder(Color(.separator), lineWidth: 0.5)
                            )
                            .shadow(radius: 20)
                            .padding(.vertical, 16)
                            .transition(.scale(scale: 0.95).combined(with: .opacity))
                    }
                }
            }
            .animation(.easeOut(duration: 0.2), value: isPresented && useCard)
    }
}

extension View {
    func verticalBarMenu<Menu: View>(hasVerticalBar: Binding<Bool>, @ViewBuilder menu: @escaping () -> Menu) -> some View {
        modifier(VerticalBarMenu(hasVerticalBar: hasVerticalBar, menu: menu))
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

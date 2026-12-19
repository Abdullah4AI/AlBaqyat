import SwiftUI
import UIKit

struct TasbihView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showingResetConfirmation = false

    private var language: AppLanguage { store.language }
    private var unlimitedTitle: String { language.text("لا محدود", "Unlimited", "Sans limite") }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                TasbihProgressDisplay(
                    count: store.state.tasbihCount,
                    progress: store.tasbihCycleProgress,
                    reduceMotion: reduceMotion,
                    language: language
                )
                .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? 460 : 280)
                .padding(.top, 12)

                VStack(spacing: 12) {
                    if store.tasbihGoal == UserState.unlimitedTasbihGoal {
                        Label(unlimitedTitle, systemImage: "infinity")
                            .foregroundStyle(BaqyatTheme.accent)
                            .font(.headline)
                            .accessibilityIdentifier("tasbihUnlimited")
                    } else if store.tasbihCycleIsComplete {
                        Label(language.text("اكتملت الدورة", "Cycle complete", "Cycle terminé"), systemImage: "checkmark.circle.fill")
                            .foregroundStyle(BaqyatTheme.accent)
                            .font(.headline)
                            .accessibilityIdentifier("tasbihMilestone")
                    }
                    goalControls
                }
                .frame(maxWidth: 460)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        // Keep the counting target in thumb reach even when large text or a
        // short landscape window makes the settings above it scrollable.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            countAction
                .frame(maxWidth: 560)
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity)
                .background(BaqyatTheme.background)
        }
        .background(BaqyatTheme.background)
        .navigationTitle(language.text("السبحة", "Tasbih", "Chapelet"))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(language.text("بدء عدّ جديد", "Start a new count", "Recommencer le comptage"),
                       systemImage: "arrow.counterclockwise", action: requestReset)
                    .labelStyle(.iconOnly)
                    .disabled(store.state.tasbihCount == 0)
                    .accessibilityIdentifier("tasbihReset")
            }
        }
        .confirmationDialog(language.text("بدء عدّ جديد؟", "Start a new count?", "Recommencer le comptage ?"), isPresented: $showingResetConfirmation, titleVisibility: .visible) {
            Button(language.text("تصفير العداد", "Reset counter", "Remettre le compteur à zéro"), role: .destructive, action: reset)
            Button(language.text("إلغاء", "Cancel", "Annuler"), role: .cancel) {}
        } message: {
            Text(language.text("سيعود هذا العداد إلى الصفر.", "This counter will return to zero.", "Ce compteur reviendra à zéro."))
        }
    }

    private var goalControls: some View {
        @Bindable var store = store
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout())
        return layout {
            Label(language.text("طول الدورة", "Cycle length", "Longueur du cycle"), systemImage: "repeat")
                .fixedSize(horizontal: false, vertical: true)
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 12)
            }
            Menu {
                Picker(language.text("طول الدورة", "Cycle length", "Longueur du cycle"), selection: $store.tasbihGoal) {
                    ForEach(UserState.tasbihGoalOptions, id: \.self) { goal in
                        Text(goal == UserState.unlimitedTasbihGoal
                             ? unlimitedTitle : goal.formatted(.number.locale(language.locale)))
                            .tag(goal)
                            .accessibilityIdentifier(goal == UserState.unlimitedTasbihGoal
                                                     ? "tasbihGoalUnlimited" : "tasbihGoal_\(goal)")
                    }
                }
                .pickerStyle(.inline)
            } label: {
                HStack(spacing: 8) {
                    Text(selectedGoalTitle)
                        .fixedSize(horizontal: false, vertical: true)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
            }
            .frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil, alignment: .leading)
            .accessibilityLabel(language.text("طول الدورة", "Cycle length", "Longueur du cycle"))
            .accessibilityValue(selectedGoalTitle)
            .accessibilityIdentifier("tasbihGoal")
        }
        .fixedSize(horizontal: false, vertical: dynamicTypeSize.isAccessibilitySize)
        .padding(18)
        .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 20))
    }

    private var countAction: some View {
        Button(action: increment) {
            Label(language.text("إضافة تسبيحة", "Add one", "Ajouter une unité"), systemImage: "plus.circle.fill")
                .font(.title2.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 24)
                .padding(.vertical, 22)
                .foregroundStyle(.white)
                .background(BaqyatTheme.teal, in: RoundedRectangle(cornerRadius: 24))
                .contentShape(RoundedRectangle(cornerRadius: 24))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(language.text("زيادة عداد السبحة", "Increase tasbih counter", "Augmenter le compteur du chapelet"))
        .accessibilityValue(store.state.tasbihCount.formatted(.number.locale(language.locale)))
        .accessibilityHint(language.text("يضيف تسبيحة واحدة ويحفظ التقدم", "Adds one and saves your progress", "Ajoute une unité et enregistre votre progression"))
        .accessibilityIdentifier("tasbihIncrement")
    }

    private func increment() {
        let feedback = store.incrementTasbih()
        CountingHaptics.system.play(feedback, enabled: store.hapticsEnabled)
        if feedback == .completion {
            UIAccessibility.post(notification: .announcement, argument: language.text("اكتملت الدورة", "Cycle complete", "Cycle terminé"))
        }
    }

    private var selectedGoalTitle: String {
        store.tasbihGoal == UserState.unlimitedTasbihGoal
            ? unlimitedTitle : store.tasbihGoal.formatted(.number.locale(language.locale))
    }

    private func requestReset() { showingResetConfirmation = true }
    private func reset() { store.resetTasbih() }
}

private struct TasbihProgressDisplay: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let count: Int
    let progress: Double?
    let reduceMotion: Bool
    let language: AppLanguage

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 16) {
                    countLabel
                        .font(.largeTitle.weight(.semibold))
                    Text(language.text("تسبيحة", "Count", "Compteur"))
                        .font(.headline)
                    if let progress {
                        ProgressView(value: progress)
                            .tint(BaqyatTheme.accent)
                            .accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(24)
                .foregroundStyle(BaqyatTheme.accent)
                .background(BaqyatTheme.card, in: RoundedRectangle(cornerRadius: 24))
            } else {
                circularProgress
            }
        }
    }

    private var countLabel: some View {
        Text(count, format: .number.locale(language.locale))
            .monospacedDigit()
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .accessibilityIdentifier("tasbihCount")
    }

    private var circularProgress: some View {
        ZStack {
            Circle()
                .fill(BaqyatTheme.card)
                .accessibilityHidden(true)
            Circle()
                .stroke(BaqyatTheme.teal.opacity(0.1), lineWidth: 10)
                .padding(9)
                .accessibilityHidden(true)
            if let progress {
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(BaqyatTheme.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(9)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: progress)
                    .accessibilityHidden(true)
            }
            VStack(spacing: 10) {
                countLabel
                    .font(.system(size: 64, weight: .medium, design: .rounded))
                Text(language.text("تسبيحة", "Count", "Compteur"))
                    .font(.title3)
            }
            .foregroundStyle(BaqyatTheme.accent)
            .padding(40)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

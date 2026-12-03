import AppIntents
import SwiftUI
import WidgetKit

@main
struct HealthWidgets: WidgetBundle {
    // In Gruppen geteilt: der Builder kennt nur eine begrenzte Zahl Einträge je Block.
    var body: some Widget {
        CoreWidgets()
        HomeVariantWidgets()
        LockVariantWidgets()
        ControlWidgets()
    }
}

struct CoreWidgets: WidgetBundle {
    var body: some Widget {
        TodayHealthWidget()
        WeekWidget()
        HealthAgeWidget()
        SleepWidget()
        StepsWidget()
        EnergyWidget()
        SignalsWidget()
        WaterWidget()
        FastingWidget()
        TrainingLiveWidget()
        FastingLiveWidget()
    }
}

struct HomeVariantWidgets: WidgetBundle {
    var body: some Widget {
        VariantWidget(variant: .smallRing)
        VariantWidget(variant: .smallTriple)
        VariantWidget(variant: .smallBed)
        VariantWidget(variant: .mediumStatus)
        VariantWidget(variant: .mediumFood)
        VariantWidget(variant: .mediumMood)
        VariantWidget(variant: .largeOverview)
        VariantWidget(variant: .largeMuscles)
        VariantWidget(variant: .largeFlow)
    }
}

struct LockVariantWidgets: WidgetBundle {
    var body: some Widget {
        VariantWidget(variant: .lockRing)
        VariantWidget(variant: .lockTriple)
        VariantWidget(variant: .lockFood)
        VariantWidget(variant: .lockBars)
        VariantWidget(variant: .lockCoach)
        VariantWidget(variant: .lockEvening)
    }
}

struct ControlWidgets: WidgetBundle {
    var body: some Widget {
        StartTrainingControl()
        AddWaterControl()
        FastingControl()
    }
}

struct StartTrainingControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.ma29xii.forma.start-training") {
            ControlWidgetButton(action: StartTrainingIntent()) {
                Label("Training starten", systemImage: "dumbbell.fill")
            }
        }
        .displayName("Training starten")
        .description("Starte direkt ein Training in Health.")
    }
}

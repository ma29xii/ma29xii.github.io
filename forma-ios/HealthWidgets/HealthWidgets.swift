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
        VariantWidget<V_smallRing>()
        VariantWidget<V_smallTriple>()
        VariantWidget<V_smallBed>()
        VariantWidget<V_mediumStatus>()
        VariantWidget<V_mediumFood>()
        VariantWidget<V_mediumMood>()
        VariantWidget<V_largeOverview>()
        VariantWidget<V_largeMuscles>()
        VariantWidget<V_largeFlow>()
    }
}

struct LockVariantWidgets: WidgetBundle {
    var body: some Widget {
        VariantWidget<V_lockRing>()
        VariantWidget<V_lockTriple>()
        VariantWidget<V_lockFood>()
        VariantWidget<V_lockBars>()
        VariantWidget<V_lockCoach>()
        VariantWidget<V_lockEvening>()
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

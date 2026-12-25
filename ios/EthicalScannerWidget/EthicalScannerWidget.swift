import WidgetKit
import SwiftUI

enum Season {
    case winter, spring, summer, autumn

    static func current(for date: Date = Date()) -> Season {
        let month = Calendar.current.component(.month, from: date)
        switch month {
        case 12, 1, 2:
            return .winter
        case 3, 4, 5:
            return .spring
        case 6, 7, 8:
            return .summer
        case 9, 10, 11:
            return .autumn
        default:
            return .autumn
        }
    }

    var emoji: String {
        switch self {
        case .winter: return "❄️"
        case .spring: return "🌸"
        case .summer: return "🦋"
        case .autumn: return "🍁"
        }
    }
}

extension String {
    func localized(for languageCode: String) -> String {
        guard let path = Bundle.main.path(forResource: languageCode, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return NSLocalizedString(self, comment: "")
        }
        return NSLocalizedString(self, bundle: bundle, comment: "")
    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
    let season: Season
    let languageCode: String
}

struct Provider: TimelineProvider {
    private var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: "group.com.turskyi.ethicalScanner")
    }

    private var currentLanguageCode: String {
        if let savedLanguage = sharedDefaults?.string(forKey: "selected_language"), !savedLanguage.isEmpty {
            return savedLanguage
        }
        if #available(iOS 16.0, macOS 13.0, *) {
            let systemLang = Locale.current.language.languageCode?.identifier ?? "en"
            return systemLang.hasPrefix("uk") ? "uk" : "en"
        } else {
            let systemLang = Locale.current.languageCode ?? "en"
            return systemLang.hasPrefix("uk") ? "uk" : "en"
        }
    }

    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), season: Season.current(), languageCode: currentLanguageCode)
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> Void) {
        let entry = SimpleEntry(date: Date(), season: Season.current(), languageCode: currentLanguageCode)
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> Void) {
        let currentDate = Date()
        let currentSeason = Season.current(for: currentDate)
        let lang = currentLanguageCode
        let entry = SimpleEntry(date: currentDate, season: currentSeason, languageCode: lang)

        let calendar = Calendar.current
        var entries: [SimpleEntry] = [entry]

        for dayOffset in 1...30 {
            if let futureDate = calendar.date(byAdding: .day, value: dayOffset, to: currentDate) {
                let futureSeason = Season.current(for: futureDate)
                if futureSeason != currentSeason {
                    let transitionEntry = SimpleEntry(date: calendar.startOfDay(for: futureDate), season: futureSeason, languageCode: lang)
                    entries.append(transitionEntry)
                    break
                }
            }
        }

        let nextUpdate = calendar.date(byAdding: .hour, value: 12, to: currentDate) ?? currentDate.addingTimeInterval(43200)
        let timeline = Timeline(entries: entries, policy: .after(nextUpdate))
        completion(timeline)
    }
}

struct EthicalScannerWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family

    private var sunriseGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(colors: [
                Color(red: 1.0, green: 0.8, blue: 0.502),
                Color(red: 0.957, green: 0.561, blue: 0.694)
            ]),
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var cetaceanBlue: Color {
        Color(red: 0.0, green: 0.047, blue: 0.251)
    }

    var body: some View {
        ZStack {
            seasonalDecoration

            if family == .systemMedium {
                mediumLayout
            } else {
                smallLayout
            }
        }
        .widgetContainerBackground(sunriseGradient)
        .accessibilityLabel(Text("Scan a product".localized(for: entry.languageCode)))
    }

    private var seasonalDecoration: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height

            if family == .systemMedium {
                Group {
                    Text(entry.season.emoji)
                        .font(.system(size: h * 0.28))
                        .opacity(0.85)
                        .position(x: w * 0.91, y: h * 0.16)
                        .rotationEffect(.degrees(16))

                    Text(entry.season.emoji)
                        .font(.system(size: h * 0.32))
                        .opacity(0.6)
                        .position(x: w * 0.28, y: h * 0.90)
                        .rotationEffect(.degrees(-18))
                }
            } else {
                Group {
                    Text(entry.season.emoji)
                        .font(.system(size: w * 0.18))
                        .opacity(0.8)
                        .position(x: w * 0.82, y: h * 0.2)
                        .rotationEffect(.degrees(12))

                    Text(entry.season.emoji)
                        .font(.system(size: w * 0.14))
                        .opacity(0.6)
                        .position(x: w * 0.18, y: h * 0.8)
                        .rotationEffect(.degrees(-18))
                }
            }
        }
    }

    private var smallLayout: some View {
        VStack(spacing: 8) {
            Spacer()

            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 42, weight: .bold))
                .foregroundColor(cetaceanBlue)

            Text("Scan".localized(for: entry.languageCode))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundColor(cetaceanBlue)

            Spacer()
        }
        .padding()
    }

    private var mediumLayout: some View {
        HStack(spacing: 20) {
            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 52, weight: .bold))
                .foregroundColor(cetaceanBlue)

            VStack(alignment: .leading, spacing: 4) {
                Text("Ethical Scanner".localized(for: entry.languageCode))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(cetaceanBlue)

                Text("Know what you support".localized(for: entry.languageCode))
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(cetaceanBlue.opacity(0.85))
            }
        }
        .padding()
    }
}

extension View {
    @ViewBuilder
    func widgetContainerBackground<Background: View>(_ backgroundView: Background) -> some View {
        if #available(iOS 17.0, macOS 14.0, *) {
            self.containerBackground(for: .widget) {
                backgroundView
            }
        } else {
            self.background(backgroundView)
        }
    }
}

extension WidgetConfiguration {
    func disableContentMarginsIfNeeded() -> some WidgetConfiguration {
        if #available(iOS 17.0, macOS 14.0, *) {
            return self.contentMarginsDisabled()
        } else {
            return self
        }
    }
}

struct EthicalScannerWidget: Widget {
    let kind: String = "EthicalScannerWidget"

    private var currentLanguageCode: String {
        let sharedDefaults = UserDefaults(suiteName: "group.com.turskyi.ethicalScanner")
        if let savedLanguage = sharedDefaults?.string(forKey: "selected_language"), !savedLanguage.isEmpty {
            return savedLanguage
        }
        if #available(iOS 16.0, macOS 13.0, *) {
            let systemLang = Locale.current.language.languageCode?.identifier ?? "en"
            return systemLang.hasPrefix("uk") ? "uk" : "en"
        } else {
            let systemLang = Locale.current.languageCode ?? "en"
            return systemLang.hasPrefix("uk") ? "uk" : "en"
        }
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            EthicalScannerWidgetEntryView(entry: entry)
                .widgetURL(URL(string: "ethicalscanner://scan?homeWidget=true"))
        }
        .configurationDisplayName(LocalizedStringKey("Ethical Scanner".localized(for: currentLanguageCode)))
        .description(LocalizedStringKey("Tap to scan a product.".localized(for: currentLanguageCode)))
        .supportedFamilies([.systemSmall, .systemMedium])
        .disableContentMarginsIfNeeded()
    }
}

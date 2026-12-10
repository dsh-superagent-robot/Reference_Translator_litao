import Foundation
import SwiftUI

// MARK: - 新闻频道与文章

struct NewsChannel: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    var isGoogleNews: Bool = false
}

struct NewsArticle: Identifiable, Codable, Hashable {
    let id: String
    let title: String
    let summary: String
    let body: String
    let source: String
    let channelID: String
    let publishedAt: Date
    let languageCode: String
    let imageSymbol: String
    let gradientHexes: [String]
    let url: String

    var translatedTitle: String?
    var translatedBody: String?

    enum CodingKeys: String, CodingKey {
        case id, title, summary, body, source, channelID, publishedAt, languageCode, imageSymbol, gradientHexes, url
        case translatedTitle, translatedBody
    }

    var gradient: LinearGradient {
        let colors = gradientHexes.map { Color(hex: $0) }
        return LinearGradient(colors: colors.isEmpty ? [Color.blue, Color.cyan] : colors,
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var displayTitle: String { translatedTitle ?? title }
    var displayBody: String { translatedBody ?? body }
}

// MARK: - 新闻仓库

@MainActor
final class NewsStore: ObservableObject {
    static let sourcesKey = "AirNewsSourcesKey#"

    @Published private(set) var channels: [NewsChannel] = NewsCatalog.channels
    @Published private(set) var articles: [NewsArticle] = []
    @Published private(set) var selectedSourceIDs: Set<String> = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var hasLoadedOnce = false

    private let defaults = UserDefaults.standard

    init() {
        let saved = defaults.array(forKey: Self.sourcesKey) as? [String] ?? []
        selectedSourceIDs = Set(saved)
        articles = NewsCatalog.articles
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uiTestResetNews") {
            selectedSourceIDs = []
            defaults.removeObject(forKey: Self.sourcesKey)
        }
        if let index = args.firstIndex(of: "-uiTestNewsSources"), index + 1 < args.count {
            let ids = args[index + 1].split(separator: ",").map(String.init)
            selectedSourceIDs = Set(ids)
        }
        #endif
    }

    var selectedChannels: [NewsChannel] {
        channels.filter { selectedSourceIDs.contains($0.id) }
    }

    var selectedSourceIDsSorted: [String] { selectedSourceIDs.sorted() }

    func persistSelection() {
        defaults.set(Array(selectedSourceIDs), forKey: Self.sourcesKey)
    }

    func toggleSource(_ id: String) {
        if selectedSourceIDs.contains(id) {
            selectedSourceIDs.remove(id)
        } else {
            selectedSourceIDs.insert(id)
        }
        persistSelection()
        errorMessage = nil
    }

    func setSources(_ ids: Set<String>) {
        selectedSourceIDs = ids
        persistSelection()
    }

    /// 首次进入无频道选择时返回空态；加载出错时由视图展示错误态。
    func loadFeed(forceError: Bool = false) async {
        isLoading = true
        errorMessage = nil
        defer {
            isLoading = false
            hasLoadedOnce = true
        }
        try? await Task.sleep(nanoseconds: 320_000_000)
        if forceError {
            errorMessage = "加载失败，请稍后重试。"
            return
        }
        guard !selectedSourceIDs.isEmpty else { return }
        articles = NewsCatalog.articles
    }

    func feed(query: String = "") -> [NewsArticle] {
        guard !selectedSourceIDs.isEmpty else { return [] }
        var result = articles.filter { selectedSourceIDs.contains($0.channelID) }
        let trimmed = query.trimmed
        if !trimmed.isEmpty {
            result = result.filter {
                $0.title.localizedCaseInsensitiveContains(trimmed) ||
                $0.summary.localizedCaseInsensitiveContains(trimmed) ||
                $0.source.localizedCaseInsensitiveContains(trimmed) ||
                $0.displayTitle.localizedCaseInsensitiveContains(trimmed)
            }
        }
        return result.sorted { $0.publishedAt > $1.publishedAt }
    }

    func article(id: String) -> NewsArticle? {
        articles.first { $0.id == id }
    }

    func channelName(for id: String) -> String {
        channels.first { $0.id == id }?.name ?? id
    }

    func updateArticle(id: String, title: String?, body: String?) {
        guard let index = articles.firstIndex(where: { $0.id == id }) else { return }
        if let title { articles[index].translatedTitle = title }
        if let body { articles[index].translatedBody = body }
    }
}

// MARK: - 内置内容

enum NewsCatalog {
    static let channels: [NewsChannel] = {
        var result: [NewsChannel] = [
            NewsChannel(id: "al-jazeera-english", name: "半岛电视台英语频道"),
            NewsChannel(id: "associated-press", name: "美联社"),
            NewsChannel(id: "australian-financial-review", name: "澳大利亚金融评论"),
            NewsChannel(id: "blasting-news-br", name: "Blasting News（巴西）"),
            NewsChannel(id: "business-insider", name: "商业内幕"),
            NewsChannel(id: "business-insider-uk", name: "商业内幕（英国）"),
            NewsChannel(id: "crypto-coins-news", name: "加密货币新闻"),
            NewsChannel(id: "der-tagesspiegel", name: "每日镜报"),
            NewsChannel(id: "entertainment-weekly", name: "娱乐周刊"),
            NewsChannel(id: "goteborgs-posten", name: "哥德堡邮报"),
            NewsChannel(id: "medical-news-today", name: "今日医学新闻"),
            NewsChannel(id: "national-geographic", name: "国家地理"),
            NewsChannel(id: "new-york-magazine", name: "纽约杂志"),
            NewsChannel(id: "svenska-dagbladet", name: "瑞典日报"),
            NewsChannel(id: "the-american-conservative", name: "美国保守派"),
            NewsChannel(id: "the-globe-and-mail", name: "环球邮报"),
            NewsChannel(id: "the-huffington-post", name: "赫芬顿邮报"),
            NewsChannel(id: "the-jerusalem-post", name: "耶路撒冷邮报"),
            NewsChannel(id: "the-times-of-india", name: "印度时报"),
            NewsChannel(id: "the-wall-street-journal", name: "华尔街日报"),
            NewsChannel(id: "the-washington-post", name: "华盛顿邮报"),
            NewsChannel(id: "the-washington-times", name: "华盛顿时报"),
            NewsChannel(id: "wirtschafts-woche", name: "经济周刊")
        ]
        let googleCountries = ["阿根廷", "澳大利亚", "巴西", "加拿大", "法国", "印度", "以色列", "意大利", "俄罗斯", "沙特阿拉伯", "英国"]
        for country in googleCountries {
            result.append(NewsChannel(id: "google-news-\(country)", name: "谷歌新闻（\(country)）", isGoogleNews: true))
        }
        return result
    }()

    static let articles: [NewsArticle] = {
        func date(_ day: Int, _ hour: Int) -> Date {
            Calendar.current.date(byAdding: .hour, value: -(day * 24 + hour), to: Date()) ?? Date()
        }
        return [
            NewsArticle(id: "news-01",
                        title: "全球翻译行业迎来 AI 时代的新拐点",
                        summary: "多模态翻译正在从「文本转换」走向「语境理解」，实时语音与图像翻译成为增长最快的场景。",
                        body: "过去十年，机器翻译的进步主要来自数据规模与模型结构的提升。进入多模态阶段后，翻译不再只是把一种文字替换成另一种文字，而是需要理解画面、语气与对话背景。\n\n行业报告显示，旅行、跨境电商与国际会议是实时翻译需求最集中的三个场景。用户希望在不打断交流的情况下获得准确译文，这对延迟、离线能力与隐私保护提出了更高要求。\n\n专家认为，端上模型与云端模型的混合架构将成为主流：常用语言对在设备本地完成，复杂语境再交给云端处理。",
                        source: "翻译行业观察", channelID: "the-huffington-post", publishedAt: date(0, 2),
                        languageCode: "zh-Hans", imageSymbol: "character.bubble.fill",
                        gradientHexes: ["007AFF", "5AC8FA"], url: "https://example.com/translation-ai"),
            NewsArticle(id: "news-02",
                        title: "Apple unveils new on-device translation capabilities",
                        summary: "The new system framework brings private, offline translation to more languages and apps.",
                        body: "Apple introduced expanded on-device translation features at its latest developer event, allowing apps to translate text without sending data to a remote server.\n\nThe framework supports language detection, downloadable language packs, and a simple API for SwiftUI and UIKit apps. Developers can now offer private translation experiences even when a device is offline.\n\nPrivacy advocates welcomed the move, noting that sensitive documents can remain on the device while still benefiting from modern language models.",
                        source: "Associated Press", channelID: "associated-press", publishedAt: date(0, 5),
                        languageCode: "en", imageSymbol: "apple.logo",
                        gradientHexes: ["1C1C1E", "636366"], url: "https://example.com/apple-translation"),
            NewsArticle(id: "news-03",
                        title: "跨境旅行回暖，离线翻译工具成为必备应用",
                        summary: "航班与酒店预订量持续上升，用户更看重无网络环境下的可用性与隐私。",
                        body: "随着跨境旅行需求回升，离线翻译工具的下载量出现明显增长。与在线服务相比，离线翻译在飞机上、地铁里或网络不稳定的地区仍然可用。\n\n多家应用商店的数据显示，支持相机取词、语音对话与离线语言包的应用更受欢迎。用户愿意为无广告、无限翻译与更自然的语音付费。\n\n业内人士提醒，离线模型需要占用一定存储空间，应用应提供清晰的下载管理与删除入口。",
                        source: "环球旅行", channelID: "the-globe-and-mail", publishedAt: date(1, 1),
                        languageCode: "zh-Hans", imageSymbol: "airplane",
                        gradientHexes: ["34C759", "30D158"], url: "https://example.com/travel-offline"),
            NewsArticle(id: "news-04",
                        title: "Las nuevas funciones de traducción llegan a los auriculares",
                        summary: "Los auriculares inteligentes incorporan traducción simultánea para conversaciones cara a cara.",
                        body: "Los fabricantes de auriculares están integrando traducción simultánea en sus dispositivos. La promesa es sencilla: dos personas que hablan idiomas distintos pueden mantener una conversación sin mirar el teléfono.\n\nLa tecnología combina reconocimiento de voz, traducción automática y síntesis de voz. Los primeros modelos funcionan mejor en entornos silenciosos y con frases cortas.\n\nLos expertos señalan que la latencia y la privacidad serán los principales desafíos para su adopción masiva.",
                        source: "El País", channelID: "google-news-阿根廷", publishedAt: date(1, 4),
                        languageCode: "es", imageSymbol: "headphones",
                        gradientHexes: ["FF8D28", "FFCC00"], url: "https://example.com/earbuds"),
            NewsArticle(id: "news-05",
                        title: "研究发现：语境信息能显著提升译文可读性",
                        summary: "在译文旁提供释义、同义词与例句，用户对翻译结果的信任度明显提升。",
                        body: "一项针对语言学习者的研究显示，当翻译结果附带词义、同义词和例句时，用户更容易判断译文是否准确。\n\n研究者让参与者阅读同一批外文材料，一组只看到译文，另一组同时看到语境信息。后者的理解正确率提高了约三成，并且更愿意继续使用翻译工具。\n\n研究团队建议，翻译应用应根据场景控制信息密度，避免在快速浏览时造成干扰。",
                        source: "今日医学新闻", channelID: "medical-news-today", publishedAt: date(2, 2),
                        languageCode: "zh-Hans", imageSymbol: "brain.head.profile",
                        gradientHexes: ["AF52DE", "FF2D55"], url: "https://example.com/context-study"),
            NewsArticle(id: "news-06",
                        title: "智能眼镜让实时字幕走进日常生活",
                        summary: "轻量级 AR 眼镜可以在视野中显示对话字幕，为听障用户与旅行者提供帮助。",
                        body: "新一代智能眼镜正在把实时字幕带到日常场景。佩戴者在与人交谈时，可以在视野中看到对方语音的转写与翻译。\n\n早期产品受限于重量与续航，字幕刷新速度也不够稳定。随着端上识别模型与低功耗芯片的进步，延迟已经明显降低。\n\n开发者需要关注隐私边界：持续录音与摄像需要明确的提示与用户控制。",
                        source: "国家地理", channelID: "national-geographic", publishedAt: date(2, 6),
                        languageCode: "zh-Hans", imageSymbol: "eyeglasses",
                        gradientHexes: ["5856D6", "32ADE6"], url: "https://example.com/ar-glasses"),
            NewsArticle(id: "news-07",
                        title: "Le traducteur vocal devient plus naturel grâce à l'IA",
                        summary: "Les nouvelles voix de synthèse reproduisent mieux l'intonation et les pauses.",
                        body: "Les services de traduction vocale progressent rapidement sur le terrain de la naturalité. Les nouvelles voix de synthèse savent désormais marquer les pauses et adapter l'intonation au contexte.\n\nPour les conversations longues, la qualité de la voix compte autant que la fidélité du texte. Les utilisateurs préfèrent une voix fluide, même légèrement moins précise, à une lecture robotique.\n\nLes développeurs doivent toutefois proposer un mode hors ligne et un contrôle clair de la confidentialité.",
                        source: "Le Monde", channelID: "google-news-法国", publishedAt: date(3, 1),
                        languageCode: "fr", imageSymbol: "waveform",
                        gradientHexes: ["007AFF", "AF52DE"], url: "https://example.com/voice-ai"),
            NewsArticle(id: "news-08",
                        title: "跨境电商卖家如何用翻译提升转化率",
                        summary: "本地化不只是翻译商品标题，还包括尺码、支付方式与文化习惯。",
                        body: "跨境卖家常把翻译理解为把商品标题换成目标语言，但真正影响转化率的是完整本地化。\n\n专家建议至少覆盖商品标题、卖点、尺码说明与售后政策。价格单位、支付方式与节日营销也需要符合当地习惯。\n\n使用机器翻译后，应安排人工复核关键信息，避免因为歧义造成退货与差评。",
                        source: "商业内幕", channelID: "business-insider", publishedAt: date(3, 3),
                        languageCode: "zh-Hans", imageSymbol: "cart.fill",
                        gradientHexes: ["FF9500", "FF3B30"], url: "https://example.com/ecommerce"),
            NewsArticle(id: "news-09",
                        title: "日本語の翻訳アプリ、敬語の扱いが課題に",
                        summary: "ビジネス場面では、正しさだけでなく相手との関係に合った表現が求められる。",
                        body: "日本語の翻訳では、敬語と丁寧さの調整が大きな課題になる。同じ内容でも、取引先へのメールと友人へのメッセージでは表現が大きく異なる。\n\n最近の翻訳モデルは文脈から敬語レベルを推定できるようになってきたが、完璧ではない。重要な文書では人間による確認が推奨される。\n\n企業は翻訳ツールの導入と同時に、社内の用語集や文体ガイドを整備する必要がある。",
                        source: "日本経済新聞", channelID: "google-news-印度", publishedAt: date(4, 2),
                        languageCode: "ja", imageSymbol: "text.bubble",
                        gradientHexes: ["FF3B30", "FF9500"], url: "https://example.com/japanese-keigo"),
            NewsArticle(id: "news-10",
                        title: "AI 对话助手正在改变语言学习方式",
                        summary: "即时纠错、角色扮演与追问功能，让练习口语变得更容易坚持。",
                        body: "越来越多语言学习者把 AI 对话助手当作口语练习伙伴。用户可以设定场景，让助手扮演咖啡店店员、面试官或旅行向导。\n\n与传统课程相比，AI 对话可以随时开始、不担心犯错，并且能即时给出改写建议。教育研究者提醒，学习者仍需要系统性的语法与词汇训练。\n\n隐私与内容安全也是家长关注的重点，产品应提供清晰的年龄分级与使用说明。",
                        source: "纽约杂志", channelID: "new-york-magazine", publishedAt: date(4, 5),
                        languageCode: "zh-Hans", imageSymbol: "bubble.left.and.bubble.right.fill",
                        gradientHexes: ["5AC8FA", "007AFF"], url: "https://example.com/ai-language"),
            NewsArticle(id: "news-11",
                        title: "Wall Street sees opportunity in language technology",
                        summary: "Investors are betting on translation infrastructure as global commerce grows.",
                        body: "Language technology is attracting renewed interest from investors as companies expand into new markets. Startups focused on real-time translation, subtitle generation, and multilingual customer support have raised new funding rounds.\n\nThe challenge is differentiation: large platforms already offer basic translation for free. Smaller companies are focusing on specialized vocabularies, privacy, and offline reliability.\n\nAnalysts expect consolidation as the cost of running language models falls and customer expectations rise.",
                        source: "The Wall Street Journal", channelID: "the-wall-street-journal", publishedAt: date(5, 1),
                        languageCode: "en", imageSymbol: "chart.line.uptrend.xyaxis",
                        gradientHexes: ["1C1C1E", "34C759"], url: "https://example.com/wallstreet"),
            NewsArticle(id: "news-12",
                        title: "博物馆用多语言导览让文物「开口说话」",
                        summary: "扫描展品即可查看母语介绍，语音导览也能自动切换语言。",
                        body: "多家博物馆上线了多语言数字导览。观众用手机扫描展品旁的标识，就能看到母语介绍、发音与相关故事。\n\n与传统的语音租赁设备相比，手机导览更新更快、成本更低，也更容易加入无障碍功能。部分场馆还提供手语视频与简化文本。\n\n策展人强调，翻译需要尊重文化语境，专有名词与历史背景应由研究人员审核。",
                        source: "半岛电视台英语频道", channelID: "al-jazeera-english", publishedAt: date(5, 4),
                        languageCode: "zh-Hans", imageSymbol: "building.columns.fill",
                        gradientHexes: ["AF52DE", "FF9500"], url: "https://example.com/museum"),
            NewsArticle(id: "news-13",
                        title: "Wie KI-Übersetzer den Kundenservice verändern",
                        summary: "Mehrsprachiger Support wird schneller, aber die Qualität muss messbar bleiben.",
                        body: "KI-Übersetzer verändern den mehrsprachigen Kundenservice. Anfragen können in Echtzeit übersetzt und an die passenden Teams weitergeleitet werden.\n\nUnternehmen berichten von kürzeren Wartezeiten, betonen aber die Notwendigkeit klarer Qualitätskennzahlen. Missverständnisse sind teuer, besonders bei Verträgen und Rücksendungen.\n\nDie beste Lösung kombiniert automatische Übersetzung mit menschlicher Kontrolle für sensible Fälle.",
                        source: "Der Tagesspiegel", channelID: "der-tagesspiegel", publishedAt: date(6, 2),
                        languageCode: "de", imageSymbol: "person.2.wave.2.fill",
                        gradientHexes: ["FFCC00", "FF9500"], url: "https://example.com/support"),
            NewsArticle(id: "news-14",
                        title: "从「能翻」到「好用」：翻译应用的下一个战场",
                        summary: "交互细节、离线能力与订阅体验，正在成为用户留存的关键。",
                        body: "当基础翻译质量逐渐接近，翻译应用的竞争开始转向体验。谁能更快地完成一次翻译、谁能在地铁里保持可用、谁能提供清晰的订阅说明，都会影响留存。\n\n产品团队需要关注细节：粘贴即翻译、长按复制、历史搜索、结果朗读与相机取词。无障碍与隐私说明同样重要。\n\n分析人士认为，订阅模式仍会存在，但必须让用户在付费前清楚知道免费额度与恢复购买方式。",
                        source: "翻译行业观察", channelID: "the-huffington-post", publishedAt: date(6, 6),
                        languageCode: "zh-Hans", imageSymbol: "sparkles",
                        gradientHexes: ["007AFF", "AF52DE"], url: "https://example.com/next-battle")
        ]
    }()
}

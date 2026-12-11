// Port of src/data/tracksData.ts, src/views/ListeningView.tsx (EXTRA_LISTENING_TRACKS), src/context/AppContext.tsx
// Evidence: apps/Cat-learn/src/data/tracksData.ts, apps/Cat-learn/src/views/ListeningView.tsx

import Foundation

public enum TracksData {
    // Evidence: src/data/tracksData.ts L14-18
    public static let heroNewsImageURL = URL(
        string: "https://lh3.googleusercontent.com/aida/ALJJyrCrUawlNXigzYP6yZA9R6aMrNTRmUXrXVJK6Mj56dfs0RPBz0V20Tq69F4gETCowVjA4LrE_sLMT4owjeBYhn_KkHPCU-Ilnu7xjG4ZafZH4JseK6dp8_NNQNVzN9IdOsXPdlG8HUUx9Cb1zaAMhD1dsD_F6DjWM8rSZzQE3f4uLECsA_vnvEo4O-8ocZaoKHMuY-CLrQJSEgpnrpvb3i6NhFO3MOGQNVwnvDtE78A77uxBCxhX_RzKFKhlAQ"
    )!

    public static let kenjiAvatarImageURL = URL(
        string: "https://lh3.googleusercontent.com/aida/ALJJyrBwkPi2F05k84IOXOeGZdHRfLDULlfC0lgBF221Tgb2v8I9fAfnQHj-HE9-brOQrz2psexAyrR2cy5cdbNmNdhIRF17KoOfZ_VdBoyLyNAqJc1gfxw1dcc-rmsLhDbqHHXrgnSLE5Jli_eZsDvm35AkROGMF7Ncpdp7HLDDg7TQQteTO0SZIVD0gWeosiXgqKJgPtcx16exz0NElCBqDvCV81NbzOuMX4Ui3UA5gpx2bJ7uaKrLTA"
    )!

    // Evidence: src/data/tracksData.ts TRACK_META (L56-213)
    public static let trackMeta: [TrackKey: TrackMeta] = [
        .jlpt: TrackMeta(
            key: .jlpt,
            shortName: "JLPT",
            nativeLabel: "JLPT · 日本語",
            levelBadge: "JLPT N3",
            themeName: "Sakura Rose",
            swatchHex: "#D70070",
            langCode: "ja-JP",
            reviewSubtitle: "Kenji · JLPT N3 Level (日本語)",
            pendingHeading: "Pending JLPT N3 Reviews",
            pendingCount: 0,
            masteredCount: 0,
            deckTitle: "JLPT N3 Deck",
            deckLearnedSummary: "",
            deckPct: "0.0%",
            newsCardSub: "N3 graded reading",
            kvTitle: "Kanji & Vocab",
            kvSub: "Stroke pad & N3 words",
            kvBadge: "N3",
            kvTabLabel: "Kanji Writing",
            listenCardSub: "Choukai & shadowing",
            statsPathLabel: "N3 Path",
            statsPathTitle: "JLPT N3 Mastery",
            statsLearned: "",
            statsPassed: "0",
            statsPending: "0",
            dailyTestTitle: "JLPT N3 Daily Test",
            dailyTestDesc: "Mixed grammar, particles, and nuance · 5 min",
            srsSessionTitle: "JLPT N3 Session",
            srsInputLabel: "Your Answer (Hiragana or Kana)",
            aiTrackName: "Japanese (JLPT)",
            aiLevels: ["JLPT N5", "JLPT N4", "JLPT N3", "JLPT N2", "JLPT N1"],
            aiDefaultLevel: "JLPT N3",
            aiPromptChips: [
                "Explain ～わけにはいかない",
                "Compare おかげで vs せいで",
                "Give 3 N3 examples",
            ]
        ),
        .toeic: TrackMeta(
            key: .toeic,
            shortName: "TOEIC",
            nativeLabel: "TOEIC · English",
            levelBadge: "TOEIC 750",
            themeName: "Warm Amber",
            swatchHex: "#B84A00",
            langCode: "en-US",
            reviewSubtitle: "Kenji · TOEIC 750 Target (English)",
            pendingHeading: "Pending TOEIC Reviews",
            pendingCount: 0,
            masteredCount: 0,
            deckTitle: "TOEIC 750 Deck",
            deckLearnedSummary: "",
            deckPct: "0.0%",
            newsCardSub: "Business & tech news",
            kvTitle: "Roots & Vocab",
            kvSub: "Business collocations",
            kvBadge: "750",
            kvTabLabel: "Word Sketch",
            listenCardSub: "Part 1–4 & shadowing",
            statsPathLabel: "750 Target",
            statsPathTitle: "TOEIC 750 Mastery",
            statsLearned: "",
            statsPassed: "0",
            statsPending: "0",
            dailyTestTitle: "TOEIC 750 Daily Test",
            dailyTestDesc: "Part 5 grammar, business vocab & reading · 5 min",
            srsSessionTitle: "TOEIC 750 Session",
            srsInputLabel: "Type the missing English phrase",
            aiTrackName: "English (TOEIC)",
            aiLevels: ["TOEIC 450", "TOEIC 600", "TOEIC 750", "TOEIC 900"],
            aiDefaultLevel: "TOEIC 750",
            aiPromptChips: [
                "In spite of vs Although",
                "Explain Be supposed to",
                "Give 3 Part 5 traps",
            ]
        ),
        .hsk: TrackMeta(
            key: .hsk,
            shortName: "HSK",
            nativeLabel: "HSK · 中文",
            levelBadge: "HSK 4",
            themeName: "Vermilion Coral",
            swatchHex: "#C8281E",
            langCode: "zh-CN",
            reviewSubtitle: "Kenji · HSK 4 Level (中文)",
            pendingHeading: "Pending HSK 4 Reviews",
            pendingCount: 0,
            masteredCount: 0,
            deckTitle: "HSK 4 Deck",
            deckLearnedSummary: "",
            deckPct: "0.0%",
            newsCardSub: "HSK 4 graded reading",
            kvTitle: "Hanzi & Vocab",
            kvSub: "Stroke pad & HSK 4",
            kvBadge: "HSK 4",
            kvTabLabel: "Hanzi Writing",
            listenCardSub: "HSK 4 & shadowing",
            statsPathLabel: "HSK 4 Path",
            statsPathTitle: "HSK 4 Mastery",
            statsLearned: "",
            statsPassed: "0",
            statsPending: "0",
            dailyTestTitle: "HSK 4 Daily Test",
            dailyTestDesc: "Conjunctions, 把-sentences & vocabulary · 5 min",
            srsSessionTitle: "HSK 4 Session",
            srsInputLabel: "Type the missing Chinese word",
            aiTrackName: "Chinese (HSK)",
            aiLevels: ["HSK 1", "HSK 2", "HSK 3", "HSK 4", "HSK 5", "HSK 6"],
            aiDefaultLevel: "HSK 4",
            aiPromptChips: [
                "Explain 不但……而且……",
                "How to use 把 sentences",
                "Give 3 HSK 4 examples",
            ]
        ),
        .topik: TrackMeta(
            key: .topik,
            shortName: "TOPIK",
            nativeLabel: "TOPIK · 한국어",
            levelBadge: "TOPIK II",
            themeName: "Sunset Plum",
            swatchHex: "#9D286B",
            langCode: "ko-KR",
            reviewSubtitle: "Kenji · TOPIK II Level (한국어)",
            pendingHeading: "Pending TOPIK II Reviews",
            pendingCount: 0,
            masteredCount: 0,
            deckTitle: "TOPIK II Deck",
            deckLearnedSummary: "",
            deckPct: "0.0%",
            newsCardSub: "TOPIK II reading",
            kvTitle: "Hangul & Vocab",
            kvSub: "Stroke pad & TOPIK II",
            kvBadge: "TOPIK II",
            kvTabLabel: "Hangul Writing",
            listenCardSub: "TOPIK & shadowing",
            statsPathLabel: "TOPIK II Path",
            statsPathTitle: "TOPIK II Mastery",
            statsLearned: "",
            statsPassed: "0",
            statsPending: "0",
            dailyTestTitle: "TOPIK II Daily Test",
            dailyTestDesc: "Connectors, cause/effect & formal writing · 5 min",
            srsSessionTitle: "TOPIK II Session",
            srsInputLabel: "Type the missing Korean expression",
            aiTrackName: "Korean (TOPIK)",
            aiLevels: ["TOPIK I (1-2)", "TOPIK II (3-4)", "TOPIK II (5-6)"],
            aiDefaultLevel: "TOPIK II (3-4)",
            aiPromptChips: [
                "Explain -(으)ㄹ 뿐만 아니라",
                "Compare -는 바람에 vs -기 때문에",
                "Give 3 TOPIK II examples",
            ]
        ),
    ]

    // Evidence: src/data/tracksData.ts GRAMMAR_POINTS (L215-591)
    public static let grammarPoints: [GrammarPointItem] = [
        // JLPT
        GrammarPointItem(
            id: "jlpt-wake",
            track: .jlpt,
            title: "～わけにはいかない",
            badge: "JLPT N3 · Bunpro",
            level: "JLPT N3",
            pos: "Verb + わけにはいかない",
            srsStage: "Master",
            srsStageNum: 6,
            score: 100,
            status: .mastered,
            nuance: "Moral obligation / Cannot afford to",
            formality: "Standard",
            usage: "This grammar point is used to express that the speaker cannot do something because of social pressure, common sense, or moral duty, even if they might personally want to.",
            construction: "Attach this pattern directly to the dictionary form of a verb. For negative verbs, use the nai-form plus わけにはいかない.",
            examples: [
                "明日テストがあるので、今夜は寝るわけにはいかない。",
                "上司の頼みだから、断るわけにはいかない。",
            ],
            meaningShort: "Must not / Cannot afford to · Verb · Master",
            reviewsCount: 142,
            retention: "84.5%"
        ),
        GrammarPointItem(
            id: "jlpt-zaru",
            track: .jlpt,
            title: "～ざるを得ない",
            badge: "JLPT N3 · Bunpro",
            level: "JLPT N3",
            pos: "Verb (ない-stem) + ざるを得ない",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 75,
            status: .pending,
            nuance: "Have no choice but to",
            formality: "Formal / Written",
            usage: "Expresses that external circumstances force the speaker or subject to take a particular action, often reluctantly.",
            construction: "Attach ざるを得ない to the ない-stem of a verb. Note: する becomes せざるを得ない.",
            examples: [
                "雨がひどいので、試合は中止せざるを得ない。",
                "予算が足りないため、計画を変更せざるを得なかった。",
            ],
            meaningShort: "Expressing that one has no choice but to do something · JLPT N3 · Verb Conjugation",
            reviewsCount: 98,
            retention: "75.0%"
        ),
        GrammarPointItem(
            id: "jlpt-kakatte",
            track: .jlpt,
            title: "にかかっている",
            badge: "JLPT N3 · Bunpro",
            level: "JLPT N3",
            pos: "Noun + にかかっている",
            srsStage: "SRS Stage 3",
            srsStageNum: 3,
            score: 50,
            status: .pending,
            nuance: "Depending on / To hinge upon",
            formality: "Standard",
            usage: "Indicates that an outcome, success, or failure depends critically on a specific factor or person.",
            construction: "Noun + にかかっている (often used with どうか or question words).",
            examples: [
                "チームの勝利は、次の試合にかかっている。",
                "合格できるかどうかは、君の努力にかかっている。",
            ],
            meaningShort: "Depending on, to hinge upon · JLPT N3 · Noun Grammar",
            reviewsCount: 64,
            retention: "72.0%"
        ),
        GrammarPointItem(
            id: "jlpt-kkonai",
            track: .jlpt,
            title: "～っこない",
            badge: "JLPT N3 · Bunpro",
            level: "JLPT N3",
            pos: "Verb (ます-stem) + っこない",
            srsStage: "SRS Stage 5",
            srsStageNum: 5,
            score: 90,
            status: .pending,
            nuance: "No chance of / Definitely not",
            formality: "Casual / Spoken",
            usage: "Strongly denies the possibility of something happening based on the speaker’s subjective judgment.",
            construction: "Verb ます-stem + っこない.",
            examples: [
                "こんな難しい漢字、一日で覚えられっこない。",
                "あの人は時間通りに起きられっこないよ。",
            ],
            meaningShort: "No chance of, definitely not · JLPT N3 · Verb Ending",
            reviewsCount: 112,
            retention: "90.0%"
        ),
        GrammarPointItem(
            id: "jlpt-okagede",
            track: .jlpt,
            title: "～おかげで",
            badge: "JLPT N3 · Bunpro",
            level: "JLPT N3",
            pos: "Noun の / Verb + おかげで",
            srsStage: "SRS Stage 8",
            srsStageNum: 8,
            score: 100,
            status: .mastered,
            nuance: "Thanks to / Because of (positive outcome)",
            formality: "Standard",
            usage: "Attributes a positive or desirable outcome to a person, event, or circumstance, expressing gratitude.",
            construction: "Verb / い-Adj (plain) + おかげで; な-Adj + な + おかげで; Noun + の + おかげで.",
            examples: [
                "先生のおかげで、JLPT N3に合格できました。",
                "毎日練習したおかげで、日本語が上手になった。",
            ],
            meaningShort: "Thanks to, because of (positive outcome) · JLPT N3 · Conjunction",
            reviewsCount: 184,
            retention: "96.2%"
        ),
        GrammarPointItem(
            id: "jlpt-kawakarana",
            track: .jlpt,
            title: "～かわからない",
            badge: "JLPT N3 · Bunpro",
            level: "JLPT N3",
            pos: "Plain form + かどうかわからない",
            srsStage: "SRS Stage 7",
            srsStageNum: 7,
            score: 100,
            status: .mastered,
            nuance: "Not knowing whether or not",
            formality: "Standard",
            usage: "Embeds an uncertain question or condition inside a statement of not knowing.",
            construction: "Question word + plain form + かわからない / Plain form + かどうかわからない.",
            examples: [
                "明日雨が降るかどうかわからない。",
                "彼がいつ来るかまだわからない。",
            ],
            meaningShort: "Not knowing whether or not · JLPT N3 · Embedded Question",
            reviewsCount: 136,
            retention: "93.5%"
        ),
        GrammarPointItem(
            id: "jlpt-kuseni",
            track: .jlpt,
            title: "～くせに",
            badge: "JLPT N3 · Bunpro",
            level: "JLPT N3",
            pos: "Plain form / Noun の + くせに",
            srsStage: "SRS Stage 7",
            srsStageNum: 7,
            score: 100,
            status: .mastered,
            nuance: "Although, despite the fact that (criticism)",
            formality: "Casual / Critical",
            usage: "Expresses frustration, blame, or disapproval when someone acts inconsistently with their status or words.",
            construction: "Verb / い-Adj + くせに; な-Adj + な + くせに; Noun + の + くせに.",
            examples: [
                "自分は何も知らないくせに、文句ばかり言う。",
                "約束したくせに、来なかった。",
            ],
            meaningShort: "Although, despite the fact that (criticism) · JLPT N3 · Particle",
            reviewsCount: 129,
            retention: "91.0%"
        ),
        GrammarPointItem(
            id: "jlpt-bakari",
            track: .jlpt,
            title: "～ばかりに",
            badge: "JLPT N3 · Bunpro",
            level: "JLPT N3",
            pos: "Plain form / Noun である + ばかりに",
            srsStage: "SRS Stage 3",
            srsStageNum: 3,
            score: 65,
            status: .pending,
            nuance: "Simply because (regrettable result)",
            formality: "Standard / Written",
            usage: "Emphasizes a single unfortunate cause that led to an undesirable or regrettable outcome.",
            construction: "Verb / い-Adj (plain) + ばかりに; な-Adj + な/である + ばかりに; Noun + である + ばかりに.",
            examples: [
                "一言余計なことを言ったばかりに、誤解されてしまった。",
                "傘を持たなかったばかりに、雨に濡れてしまった。",
            ],
            meaningShort: "Simply because (regrettable outcome) · JLPT N3 · Conjunction",
            reviewsCount: 58,
            retention: "76.0%"
        ),
        // TOEIC
        GrammarPointItem(
            id: "toeic-inspite",
            track: .toeic,
            title: "In spite of + Noun",
            badge: "TOEIC 750 · Business",
            level: "TOEIC 750",
            pos: "In spite of + Noun / Gerund",
            srsStage: "SRS Stage 5",
            srsStageNum: 5,
            score: 80,
            status: .pending,
            nuance: "Contrast connector (Part 5 & 6)",
            formality: "Business / Formal",
            usage: "Shows contrast before a noun phrase or gerund, unlike \"although\" or \"even though\" which take a full clause.",
            construction: "In spite of + Noun / V-ing, + Main Clause.",
            examples: [
                "In spite of the heavy rain, the outdoor event started on time.",
                "In spite of rising costs, profits remained steady.",
            ],
            meaningShort: "Contrast connector (Part 5 & 6) · TOEIC Business · Preposition",
            reviewsCount: 94,
            retention: "86.0%"
        ),
        GrammarPointItem(
            id: "toeic-supposed",
            track: .toeic,
            title: "Be supposed to",
            badge: "TOEIC 750 · Business",
            level: "TOEIC 750",
            pos: "Subject + be supposed to + V-base",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 65,
            status: .pending,
            nuance: "Expected obligation or schedule",
            formality: "Standard Business",
            usage: "Common in TOEIC Part 5 & 7 office schedules to express rules, arrangements, or expectations.",
            construction: "am / is / are / was / were + supposed to + Base Verb.",
            examples: [
                "All staff are supposed to submit the report by Friday.",
                "The courier is supposed to arrive before noon.",
            ],
            meaningShort: "Expected obligation or schedule · TOEIC · Modal Phrase",
            reviewsCount: 78,
            retention: "81.5%"
        ),
        GrammarPointItem(
            id: "toeic-hadbetter",
            track: .toeic,
            title: "Had better + V-inf",
            badge: "TOEIC 750 · Business",
            level: "TOEIC 750",
            pos: "Subject + had better + V-base",
            srsStage: "Master",
            srsStageNum: 7,
            score: 92,
            status: .mastered,
            nuance: "Strong recommendation or warning",
            formality: "Spoken / Advisory",
            usage: "Conveys urgent advice where failing to act could lead to an undesirable result.",
            construction: "Subject + had better (not) + Base Verb.",
            examples: [
                "We had better double-check the quarterly figures before the board meeting.",
                "You had better not miss the morning shuttle.",
            ],
            meaningShort: "Strong recommendation or warning · TOEIC · Grammar",
            reviewsCount: 110,
            retention: "92.0%"
        ),
        GrammarPointItem(
            id: "toeic-provided",
            track: .toeic,
            title: "Provided that + Clause",
            badge: "TOEIC 750 · Business",
            level: "TOEIC 750",
            pos: "Provided (that) + Subject + Verb",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 74,
            status: .pending,
            nuance: "On the condition that / Only if",
            formality: "Formal / Contracts",
            usage: "Frequently tested in TOEIC Part 5 & 6 to introduce a strict condition in agreements, warranties, and policies.",
            construction: "Main Clause + provided (that) + Conditional Clause.",
            examples: [
                "Employees may work remotely provided that they attend the Monday briefing.",
                "A full refund is available provided that the receipt is presented.",
            ],
            meaningShort: "On the condition that · TOEIC · Conjunction",
            reviewsCount: 66,
            retention: "78.8%"
        ),
        GrammarPointItem(
            id: "toeic-prior",
            track: .toeic,
            title: "Prior to + Noun",
            badge: "TOEIC 750 · Business",
            level: "TOEIC 750",
            pos: "Prior to + Noun / Gerund",
            srsStage: "SRS Stage 5",
            srsStageNum: 5,
            score: 82,
            status: .pending,
            nuance: "Before (formal business sequence)",
            formality: "Business / Formal",
            usage: "Replaces 'before' before a noun phrase or gerund in memos, travel notices, and compliance guidelines.",
            construction: "Prior to + Noun / V-ing, + Main Clause.",
            examples: [
                "Please back up all project files prior to the server upgrade.",
                "Applicants must complete safety training prior to entering the plant.",
            ],
            meaningShort: "Formal 'before' + Noun/Gerund · TOEIC · Preposition",
            reviewsCount: 84,
            retention: "84.5%"
        ),
        GrammarPointItem(
            id: "toeic-so-that",
            track: .toeic,
            title: "So that + Clause",
            badge: "TOEIC 750 · Business",
            level: "TOEIC 750",
            pos: "Clause + so that + Subject + Modal",
            srsStage: "SRS Stage 3",
            srsStageNum: 3,
            score: 68,
            status: .pending,
            nuance: "In order that (purpose clause)",
            formality: "Standard Business",
            usage: "Introduces the intended purpose of an action, typically paired with can, could, may, or will.",
            construction: "Action Clause + so that + Subject + can / will / may + V-base.",
            examples: [
                "We sent the agenda early so that everyone could prepare questions.",
                "Label every crate clearly so that customs clearance goes smoothly.",
            ],
            meaningShort: "Expressing purpose with a clause · TOEIC · Conjunction",
            reviewsCount: 59,
            retention: "74.6%"
        ),
        GrammarPointItem(
            id: "toeic-whether",
            track: .toeic,
            title: "Whether ... or not",
            badge: "TOEIC 750 · Business",
            level: "TOEIC 750",
            pos: "Whether + Clause + (or not)",
            srsStage: "Master",
            srsStageNum: 6,
            score: 90,
            status: .mastered,
            nuance: "Alternative conditions or indirect questions",
            formality: "Standard Business",
            usage: "Used after verbs like decide, confirm, or ask, or as an adverbial clause meaning regardless of which outcome occurs.",
            construction: "Verb + whether + Subject + Verb + (or not).",
            examples: [
                "Please confirm whether the supplier can ship the parts by Thursday.",
                "Whether the merger proceeds or not, our division will expand.",
            ],
            meaningShort: "Indirect yes/no & alternatives · TOEIC · Conjunction",
            reviewsCount: 92,
            retention: "89.1%"
        ),
        GrammarPointItem(
            id: "toeic-regarding",
            track: .toeic,
            title: "Regarding + Noun",
            badge: "TOEIC 750 · Business",
            level: "TOEIC 750",
            pos: "Regarding + Noun Phrase",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 76,
            status: .pending,
            nuance: "About / Concerning (correspondence)",
            formality: "Business / Email",
            usage: "Introduces the topic of an email, inquiry, or policy update in TOEIC Part 6 & 7 business letters.",
            construction: "Regarding + Noun Phrase, + Main Clause.",
            examples: [
                "Regarding your recent invoice, our accounting team has issued payment.",
                "If you have questions regarding the itinerary, contact HR.",
            ],
            meaningShort: "Concerning / About + Noun · TOEIC · Preposition",
            reviewsCount: 72,
            retention: "80.6%"
        ),
        // HSK
        GrammarPointItem(
            id: "hsk-budan",
            track: .hsk,
            title: "不但……而且……",
            badge: "HSK 4 · Grammar",
            level: "HSK 4",
            pos: "不但 + Clause 1，而且 + Clause 2",
            srsStage: "SRS Stage 5",
            srsStageNum: 5,
            score: 88,
            status: .pending,
            nuance: "Not only... but also...",
            formality: "Standard",
            usage: "Connects two progressive clauses where the second clause adds stronger emphasis or additional information.",
            construction: "Subject + 不但 + A，而且 + B (if subjects differ, place 不但 before the first subject).",
            examples: [
                "她不但会说中文，而且写得很好。",
                "这家店不但便宜，而且服务很好。",
            ],
            meaningShort: "Not only... but also... · HSK 4 · Conjunction",
            reviewsCount: 88,
            retention: "88.0%"
        ),
        GrammarPointItem(
            id: "hsk-ba",
            track: .hsk,
            title: "把 + Obj + Verb",
            badge: "HSK 4 · Grammar",
            level: "HSK 4",
            pos: "Subject + 把 + Object + Verb + Complement",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 64,
            status: .pending,
            nuance: "Disposal construction",
            formality: "Standard",
            usage: "Highlights how an action changes, moves, or handles a specific definite object.",
            construction: "Subject + 把 + Definite Object + Verb + Result/Direction.",
            examples: [
                "请把门关上，外面风很大。",
                "我把作业做完了。",
            ],
            meaningShort: "Disposal construction · HSK 4 · Sentence Structure",
            reviewsCount: 74,
            retention: "77.0%"
        ),
        GrammarPointItem(
            id: "hsk-yuelaiyue",
            track: .hsk,
            title: "越来越……",
            badge: "HSK 4 · Grammar",
            level: "HSK 4",
            pos: "Subject + 越来越 + Adj / Mental Verb",
            srsStage: "Master",
            srsStageNum: 7,
            score: 90,
            status: .mastered,
            nuance: "More and more...",
            formality: "Standard",
            usage: "Expresses a gradual increase in degree over time.",
            construction: "越来越 + Adjective (never add 很 before the adjective).",
            examples: [
                "天气越来越冷了，多穿点衣服。",
                "现在城市里的公园越来越多了。",
            ],
            meaningShort: "More and more · HSK 4 · Adverbial",
            reviewsCount: 105,
            retention: "91.4%"
        ),
        GrammarPointItem(
            id: "hsk-suiran",
            track: .hsk,
            title: "虽然……但是……",
            badge: "HSK 4 · Grammar",
            level: "HSK 4",
            pos: "虽然 + Clause 1，但是 + Clause 2",
            srsStage: "Master",
            srsStageNum: 6,
            score: 92,
            status: .mastered,
            nuance: "Although..., (yet)...",
            formality: "Standard",
            usage: "Pairs a concessive clause with a contrasting result. Unlike English, Chinese uses both 虽然 and 但是 together.",
            construction: "虽然 + Clause A，但是 + Clause B (subject may precede or follow 虽然).",
            examples: [
                "虽然外面下雨了，但是他还是去跑步了。",
                "这道菜虽然有点辣，但是非常好吃。",
            ],
            meaningShort: "Although... but... · HSK 4 · Conjunction",
            reviewsCount: 96,
            retention: "90.6%"
        ),
        GrammarPointItem(
            id: "hsk-yinwei",
            track: .hsk,
            title: "因为……所以……",
            badge: "HSK 4 · Grammar",
            level: "HSK 4",
            pos: "因为 + Reason，所以 + Result",
            srsStage: "SRS Stage 5",
            srsStageNum: 5,
            score: 85,
            status: .pending,
            nuance: "Because..., therefore...",
            formality: "Standard",
            usage: "Explicitly links cause and effect across two clauses in spoken and written Chinese.",
            construction: "因为 + Cause，所以 + Result.",
            examples: [
                "因为坐地铁很快，所以我们每天都坐地铁上班。",
                "因为工作太忙，所以他忘了吃午饭。",
            ],
            meaningShort: "Because... so... · HSK 4 · Cause & Effect",
            reviewsCount: 82,
            retention: "85.4%"
        ),
        GrammarPointItem(
            id: "hsk-zhiyao",
            track: .hsk,
            title: "只要……就……",
            badge: "HSK 4 · Grammar",
            level: "HSK 4",
            pos: "只要 + Condition，就 + Result",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 72,
            status: .pending,
            nuance: "As long as..., then...",
            formality: "Standard",
            usage: "Introduces a sufficient condition that guarantees the outcome introduced by 就.",
            construction: "只要 + Condition，Subject + 就 + Result.",
            examples: [
                "只要每天练习，你的中文就会越来越好。",
                "只要天气好，我们就去爬山。",
            ],
            meaningShort: "As long as... then... · HSK 4 · Conditional",
            reviewsCount: 64,
            retention: "79.7%"
        ),
        GrammarPointItem(
            id: "hsk-jishi",
            track: .hsk,
            title: "即使……也……",
            badge: "HSK 4 · Grammar",
            level: "HSK 4",
            pos: "即使 + Hypothetical，也 + Result",
            srsStage: "SRS Stage 3",
            srsStageNum: 3,
            score: 62,
            status: .pending,
            nuance: "Even if..., still...",
            formality: "Standard / Written",
            usage: "Expresses a hypothetical concession where the result remains unchanged even under extreme conditions.",
            construction: "即使 + Hypothetical Clause，Subject + 也 + Result.",
            examples: [
                "即使明天有风，我们也会按计划出发。",
                "即使遇到困难，他也从来不放弃。",
            ],
            meaningShort: "Even if... still... · HSK 4 · Concession",
            reviewsCount: 51,
            retention: "72.5%"
        ),
        GrammarPointItem(
            id: "hsk-chufa",
            track: .hsk,
            title: "除了……以外",
            badge: "HSK 4 · Grammar",
            level: "HSK 4",
            pos: "除了 + X + 以外，都 / 还……",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 76,
            status: .pending,
            nuance: "Besides / Except for...",
            formality: "Standard",
            usage: "With 还/也 it means 'in addition to'; with 都 it means 'except for'.",
            construction: "除了 + Noun/Verb + (以外)，Subject + 还/也/都 + Predicate.",
            examples: [
                "除了汉语以外，她还会说英语和日语。",
                "除了小王以外，大家都到了。",
            ],
            meaningShort: "Besides / Except for · HSK 4 · Preposition",
            reviewsCount: 69,
            retention: "81.2%"
        ),
        // TOPIK
        GrammarPointItem(
            id: "topik-ppunman",
            track: .topik,
            title: "-(으)ㄹ 뿐만 아니라",
            badge: "TOPIK II · Connector",
            level: "TOPIK II",
            pos: "Verb/Adj + -(으)ㄹ 뿐만 아니라",
            srsStage: "SRS Stage 5",
            srsStageNum: 5,
            score: 80,
            status: .pending,
            nuance: "Not only... but also...",
            formality: "Formal / Everyday",
            usage: "Formal and everyday connector expressing addition in TOPIK II reading and writing.",
            construction: "Stem ending in vowel + -ㄹ 뿐만 아니라; consonant + -을 뿐만 아니라.",
            examples: [
                "이 식당은 음식이 맛있을 뿐만 아니라 가격도 싸요.",
                "그는 한국어뿐만 아니라 영어도 잘해요.",
            ],
            meaningShort: "Not only... but also... · TOPIK II · Connector",
            reviewsCount: 68,
            retention: "82.0%"
        ),
        GrammarPointItem(
            id: "topik-barame",
            track: .topik,
            title: "-는 바람에",
            badge: "TOPIK II · Cause",
            level: "TOPIK II",
            pos: "Verb + -는 바람에",
            srsStage: "SRS Stage 3",
            srsStageNum: 3,
            score: 60,
            status: .pending,
            nuance: "Because of (unexpected outcome)",
            formality: "Standard",
            usage: "Explains a sudden or unintended cause that led to a negative result.",
            construction: "Action Verb stem + -는 바람에 + Past/Negative clause.",
            examples: [
                "비가 오는 바람에 소풍을 못 갔어요.",
                "늦잠을 자는 바람에 버스를 놓쳤어요.",
            ],
            meaningShort: "Because of (unintended result) · TOPIK II · Cause",
            reviewsCount: 54,
            retention: "74.5%"
        ),
        GrammarPointItem(
            id: "topik-myeondoeda",
            track: .topik,
            title: "-(으)면 되다",
            badge: "TOPIK II · Expression",
            level: "TOPIK II",
            pos: "Verb + -(으)면 되다",
            srsStage: "Master",
            srsStageNum: 7,
            score: 92,
            status: .mastered,
            nuance: "All you need to do is...",
            formality: "Standard",
            usage: "Explains a sufficient condition to accomplish a task.",
            construction: "Vowel stem + -면 되다; Consonant stem + -으면 되다.",
            examples: [
                "여기에 이름만 쓰면 됩니다.",
                "궁금한 점이 있으면 언제든지 물어보면 돼요.",
            ],
            meaningShort: "All you need to do is... · TOPIK II · Expression",
            reviewsCount: 91,
            retention: "92.3%"
        ),
        GrammarPointItem(
            id: "topik-giwihae",
            track: .topik,
            title: "-기 위해서",
            badge: "TOPIK II · Purpose",
            level: "TOPIK II",
            pos: "Verb + -기 위해서 / Noun + 을/를 위해",
            srsStage: "SRS Stage 5",
            srsStageNum: 5,
            score: 84,
            status: .pending,
            nuance: "In order to / For the sake of",
            formality: "Standard / Formal",
            usage: "Expresses clear intention or purpose in essays, news, and polite speech.",
            construction: "Verb stem + -기 위해서(는); Noun + 을/를 위해서.",
            examples: [
                "건강을 지키기 위해서 매일 아침 운동해요.",
                "시험에 합격하기 위해서 열심히 공부했습니다.",
            ],
            meaningShort: "In order to / For the sake of · TOPIK II · Purpose",
            reviewsCount: 74,
            retention: "83.8%"
        ),
        GrammarPointItem(
            id: "topik-geodeunyo",
            track: .topik,
            title: "-거든요",
            badge: "TOPIK II · Reason",
            level: "TOPIK II",
            pos: "Verb/Adj + -거든요",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 73,
            status: .pending,
            nuance: "Because / You see (listener doesn't know)",
            formality: "Polite Spoken",
            usage: "Provides a background reason or explanation that the listener was not previously aware of.",
            construction: "Stem + -거든요 (past: -았/었거든요).",
            examples: [
                "오늘 일찍 가야 해요. 중요한 약속이 있거든요.",
                "이 집 빵이 정말 맛있어요. 매일 아침 직접 굽거든요.",
            ],
            meaningShort: "Because / You see (new info) · TOPIK II · Ending",
            reviewsCount: 62,
            retention: "77.4%"
        ),
        GrammarPointItem(
            id: "topik-deokbune",
            track: .topik,
            title: "덕분에",
            badge: "TOPIK II · Cause",
            level: "TOPIK II",
            pos: "Noun + 덕분에 / Verb-(으)ㄴ 덕분에",
            srsStage: "Master",
            srsStageNum: 6,
            score: 91,
            status: .mastered,
            nuance: "Thanks to (positive cause)",
            formality: "Standard / Polite",
            usage: "Attributes a positive result to someone’s help or a favorable circumstance.",
            construction: "Noun + 덕분에; Verb stem + -(으)ㄴ 덕분에.",
            examples: [
                "친구의 도움 덕분에 시험을 잘 볼 수 있었어요.",
                "열심히 연습한 덕분에 발표를 성공적으로 마쳤습니다.",
            ],
            meaningShort: "Thanks to (positive outcome) · TOPIK II · Cause",
            reviewsCount: 83,
            retention: "90.4%"
        ),
        GrammarPointItem(
            id: "topik-janha",
            track: .topik,
            title: "-잖아요",
            badge: "TOPIK II · Shared Info",
            level: "TOPIK II",
            pos: "Verb/Adj + -잖아요",
            srsStage: "SRS Stage 3",
            srsStageNum: 3,
            score: 69,
            status: .pending,
            nuance: "You know / As we both know",
            formality: "Polite Spoken",
            usage: "Reminds the listener of a fact both speaker and listener already know to support a point.",
            construction: "Stem + -잖아요; Noun + (이)잖아요.",
            examples: [
                "내일이 시험이잖아요. 오늘 밤에는 일찍 자세요.",
                "요즘 날씨가 많이 춥잖아요. 따뜻하게 입으세요.",
            ],
            meaningShort: "As you know (shared context) · TOPIK II · Ending",
            reviewsCount: 49,
            retention: "75.5%"
        ),
        GrammarPointItem(
            id: "topik-eurago",
            track: .topik,
            title: "-느라고",
            badge: "TOPIK II · Cause",
            level: "TOPIK II",
            pos: "Action Verb + -느라고",
            srsStage: "SRS Stage 4",
            srsStageNum: 4,
            score: 75,
            status: .pending,
            nuance: "Because of doing (unable to do something else)",
            formality: "Standard",
            usage: "Explains that being occupied with one action prevented another action or caused a negative result. Same subject required.",
            construction: "Action Verb stem + -느라고 + Negative/Result clause.",
            examples: [
                "숙제를 하느라고 전화를 못 받았어요.",
                "시험 준비를 하느라고 요즘 잠을 잘 못 자요.",
            ],
            meaningShort: "Occupied with doing... · TOPIK II · Cause",
            reviewsCount: 57,
            retention: "78.9%"
        ),
    ]

    // Evidence: src/data/tracksData.ts DEFAULT_SAVED_IDS (L593-598)
    public static let defaultSavedIds: [String] = [
        "jlpt-wake",
        "jlpt-zaru",
        "jlpt-okagede",
        "jlpt-kuseni",
    ]

    // Evidence: src/data/tracksData.ts FLASHCARDS_BY_TRACK (L600-623)
    public static let flashcardsByTrack: [TrackKey: [FlashcardItem]] = [
        .jlpt: [
            FlashcardItem(id: "fc-j1", track: .jlpt, lang: "ja-JP", stage: "JLPT N3 · SRS Stage 6", pattern: "～わけにはいかない", pos: "Verb + わけにはいかない", meaning: "Must not / Cannot afford to", nuance: "Moral obligation or social pressure prevents the action.", jp: "明日テストがあるので、今夜は寝るわけにはいかない。", en: "I have a test tomorrow, so I cannot afford to sleep tonight."),
            FlashcardItem(id: "fc-j2", track: .jlpt, lang: "ja-JP", stage: "JLPT N3 · SRS Stage 4", pattern: "～ざるを得ない", pos: "Verb (ない-stem) + ざるを得ない", meaning: "Have no choice but to", nuance: "Forced by circumstances to do something reluctantly.", jp: "雨がひどいので、試合は中止せざるを得ない。", en: "Because the rain is heavy, we have no choice but to cancel the match."),
            FlashcardItem(id: "fc-j3", track: .jlpt, lang: "ja-JP", stage: "JLPT N3 · SRS Stage 3", pattern: "にかかっている", pos: "Noun + にかかっている", meaning: "Depending on / To hinge upon", nuance: "Outcome relies completely on a decisive factor.", jp: "チームの勝利は、次の試合にかかっている。", en: "The team’s victory hinges on the next game."),
            FlashcardItem(id: "fc-j4", track: .jlpt, lang: "ja-JP", stage: "JLPT N3 · SRS Stage 5", pattern: "～っこない", pos: "Verb (ます-stem) + っこない", meaning: "No chance of / Definitely not", nuance: "Casual expression of strong impossibility.", jp: "こんな難しい漢字、一日で覚えられっこない。", en: "There is no way I can memorize such difficult kanji in one day."),
            FlashcardItem(id: "fc-j5", track: .jlpt, lang: "ja-JP", stage: "JLPT N3 · SRS Stage 8", pattern: "～おかげで", pos: "Noun / Verb + おかげで", meaning: "Thanks to / Because of", nuance: "Used when attributing a positive outcome.", jp: "先生のおかげで、JLPT N3に合格できました。", en: "Thanks to my teacher, I was able to pass JLPT N3."),
            FlashcardItem(id: "fc-j6", track: .jlpt, lang: "ja-JP", stage: "JLPT N3 · SRS Stage 7", pattern: "～かわからない", pos: "Plain form + かわからない", meaning: "Not knowing whether / when", nuance: "Embeds an uncertain question into a sentence.", jp: "彼がいつ来るかまだわからない。", en: "I still do not know when he will arrive."),
            FlashcardItem(id: "fc-j7", track: .jlpt, lang: "ja-JP", stage: "JLPT N3 · SRS Stage 7", pattern: "～くせに", pos: "Plain form / Noun の + くせに", meaning: "Even though (criticism)", nuance: "Expresses disapproval when actions contradict words.", jp: "約束したくせに、来なかった。", en: "Even though they promised, they did not come."),
            FlashcardItem(id: "fc-j8", track: .jlpt, lang: "ja-JP", stage: "JLPT N3 · SRS Stage 3", pattern: "～ばかりに", pos: "Plain form + ばかりに", meaning: "Simply because (regrettable result)", nuance: "Points to a single mistake that caused a bad outcome.", jp: "傘を持たなかったばかりに、雨に濡れてしまった。", en: "Simply because I didn't bring an umbrella, I got soaked in the rain."),
        ],
        .toeic: [
            FlashcardItem(id: "fc-t1", track: .toeic, lang: "en-US", stage: "TOEIC 750 · Business", pattern: "In spite of + Noun", pos: "Prepositional Phrase", meaning: "Regardless of / Despite", nuance: "Followed by a noun or gerund, never a full clause.", jp: "In spite of the delay, the conference started smoothly.", en: "Despite the delay, the conference started smoothly."),
            FlashcardItem(id: "fc-t2", track: .toeic, lang: "en-US", stage: "TOEIC 750 · Grammar", pattern: "Be supposed to", pos: "Modal Expression", meaning: "Expected or required to", nuance: "Common in TOEIC Part 5 & 7 office schedules.", jp: "All staff are supposed to submit the report by Friday.", en: "All staff are expected to submit the report by Friday."),
            FlashcardItem(id: "fc-t3", track: .toeic, lang: "en-US", stage: "TOEIC 750 · Vocab", pattern: "Tentative", pos: "Adjective", meaning: "Not certain or fixed; provisional", nuance: "Frequently paired with schedule, date, or agreement.", jp: "We have a tentative meeting scheduled for next Tuesday.", en: "We have a provisional meeting scheduled for next Tuesday."),
            FlashcardItem(id: "fc-t4", track: .toeic, lang: "en-US", stage: "TOEIC 750 · Advisory", pattern: "Had better + V-inf", pos: "Modal Phrase", meaning: "Strong advice or warning", nuance: "Followed by a bare infinitive without 'to'.", jp: "We had better double-check the quarterly figures.", en: "We really should double-check the quarterly figures."),
            FlashcardItem(id: "fc-t5", track: .toeic, lang: "en-US", stage: "TOEIC 750 · Contracts", pattern: "Provided that", pos: "Conjunction", meaning: "On the condition that", nuance: "Common in warranty, travel, and HR policy clauses.", jp: "A full refund is available provided that the receipt is shown.", en: "You can get a full refund only if you show the receipt."),
            FlashcardItem(id: "fc-t6", track: .toeic, lang: "en-US", stage: "TOEIC 750 · Sequence", pattern: "Prior to + Noun", pos: "Prepositional Phrase", meaning: "Before / preceding", nuance: "Formal equivalent of 'before' used with nouns or V-ing.", jp: "Please back up all files prior to the server upgrade.", en: "Please back up all files before upgrading the server."),
            FlashcardItem(id: "fc-t7", track: .toeic, lang: "en-US", stage: "TOEIC 750 · Purpose", pattern: "So that + Clause", pos: "Purpose Conjunction", meaning: "In order that", nuance: "Often paired with modal verbs like can, could, or may.", jp: "We sent the agenda early so that everyone could prepare.", en: "We sent the agenda early in order for everyone to prepare."),
            FlashcardItem(id: "fc-t8", track: .toeic, lang: "en-US", stage: "TOEIC 750 · Email", pattern: "Regarding + Noun", pos: "Preposition", meaning: "Concerning / about", nuance: "Standard opening preposition in business emails.", jp: "Regarding your recent invoice, payment has been issued.", en: "Concerning your recent invoice, payment has been sent."),
        ],
        .hsk: [
            FlashcardItem(id: "fc-h1", track: .hsk, lang: "zh-CN", stage: "HSK 4 · Grammar", pattern: "不但……而且……", pos: "Conjunction Pair", meaning: "Not only... but also...", nuance: "Connects two progressive clauses with increasing emphasis.", jp: "她不但会说中文，而且写得很好。", en: "She not only speaks Chinese, but also writes very well."),
            FlashcardItem(id: "fc-h2", track: .hsk, lang: "zh-CN", stage: "HSK 4 · Structure", pattern: "把 + Object + Verb", pos: "Disposal Sentence", meaning: "Indicates handling or changing an object", nuance: "Object must be definite and placed before the verb.", jp: "请把门关上，外面风很大。", en: "Please close the door; it is very windy outside."),
            FlashcardItem(id: "fc-h3", track: .hsk, lang: "zh-CN", stage: "HSK 4 · Adverb", pattern: "越来越……", pos: "Adverbial Phrase", meaning: "More and more...", nuance: "Expresses gradual change over time.", jp: "天气越来越冷了，多穿点衣服。", en: "The weather is getting colder and colder; wear more clothes."),
            FlashcardItem(id: "fc-h4", track: .hsk, lang: "zh-CN", stage: "HSK 4 · Concession", pattern: "虽然……但是……", pos: "Conjunction Pair", meaning: "Although..., (yet)...", nuance: "Both 虽然 and 但是 appear together in standard Mandarin.", jp: "虽然外面下雨了，但是他还是去跑步了。", en: "Although it rained outside, he still went for a run."),
            FlashcardItem(id: "fc-h5", track: .hsk, lang: "zh-CN", stage: "HSK 4 · Cause", pattern: "因为……所以……", pos: "Conjunction Pair", meaning: "Because..., therefore...", nuance: "Pairs cause and result explicitly across clauses.", jp: "因为坐地铁很快，所以我们每天坐地铁上班。", en: "Because the subway is fast, we take it to work every day."),
            FlashcardItem(id: "fc-h6", track: .hsk, lang: "zh-CN", stage: "HSK 4 · Conditional", pattern: "只要……就……", pos: "Conjunction Pair", meaning: "As long as..., then...", nuance: "Sufficient condition guaranteeing the result.", jp: "只要每天练习，你的中文就会越来越好。", en: "As long as you practice daily, your Chinese will keep improving."),
            FlashcardItem(id: "fc-h7", track: .hsk, lang: "zh-CN", stage: "HSK 4 · Hypothetical", pattern: "即使……也……", pos: "Conjunction Pair", meaning: "Even if..., still...", nuance: "Concession under a hypothetical extreme condition.", jp: "即使遇到困难，他也从来不放弃。", en: "Even if he encounters difficulties, he never gives up."),
            FlashcardItem(id: "fc-h8", track: .hsk, lang: "zh-CN", stage: "HSK 4 · Preposition", pattern: "除了……以外", pos: "Prepositional Frame", meaning: "Besides / except for", nuance: "Pair with 还/也 for 'besides', or 都 for 'except'.", jp: "除了汉语以外，她还会说英语和日语。", en: "Besides Chinese, she can also speak English and Japanese."),
        ],
        .topik: [
            FlashcardItem(id: "fc-k1", track: .topik, lang: "ko-KR", stage: "TOPIK II · Connector", pattern: "-(으)ㄹ 뿐만 아니라", pos: "Verb/Adj + -(으)ㄹ 뿐만 아니라", meaning: "Not only... but also...", nuance: "Used in formal writing and TOPIK II reading.", jp: "이 식당은 음식이 맛있을 뿐만 아니라 가격도 싸요.", en: "This restaurant is not only delicious but also affordable."),
            FlashcardItem(id: "fc-k2", track: .topik, lang: "ko-KR", stage: "TOPIK II · Cause", pattern: "-는 바람에", pos: "Verb + -는 바람에", meaning: "Because of (unexpected outcome)", nuance: "Usually followed by a negative or unintended result.", jp: "비가 오는 바람에 소풍을 못 갔어요.", en: "Because it rained, we could not go on the picnic."),
            FlashcardItem(id: "fc-k3", track: .topik, lang: "ko-KR", stage: "TOPIK II · Expression", pattern: "-(으)면 되다", pos: "Verb + -(으)면 되다", meaning: "All you need to do is...", nuance: "Explains a sufficient condition.", jp: "여기에 이름만 쓰면 됩니다.", en: "All you need to do is write your name here."),
            FlashcardItem(id: "fc-k4", track: .topik, lang: "ko-KR", stage: "TOPIK II · Purpose", pattern: "-기 위해서", pos: "Verb + -기 위해서", meaning: "In order to / for the sake of", nuance: "Expresses clear purpose in essays and formal speech.", jp: "건강을 지키기 위해서 매일 아침 운동해요.", en: "I exercise every morning in order to stay healthy."),
            FlashcardItem(id: "fc-k5", track: .topik, lang: "ko-KR", stage: "TOPIK II · Reason", pattern: "-거든요", pos: "Verb/Adj + -거든요", meaning: "Because / you see", nuance: "Supplies background info the listener didn't know.", jp: "오늘 일찍 가야 해요. 중요한 약속이 있거든요.", en: "I have to leave early today. You see, I have an important appointment."),
            FlashcardItem(id: "fc-k6", track: .topik, lang: "ko-KR", stage: "TOPIK II · Cause", pattern: "덕분에", pos: "Noun + 덕분에", meaning: "Thanks to (positive outcome)", nuance: "Expresses gratitude for a favorable cause.", jp: "친구의 도움 덕분에 시험을 잘 볼 수 있었어요.", en: "Thanks to my friend's help, I was able to do well on the exam."),
            FlashcardItem(id: "fc-k7", track: .topik, lang: "ko-KR", stage: "TOPIK II · Shared Info", pattern: "-잖아요", pos: "Verb/Adj + -잖아요", meaning: "You know / as we know", nuance: "Reminds the listener of shared context.", jp: "내일이 시험이잖아요. 오늘 밤에는 일찍 자세요.", en: "Tomorrow is the exam, you know. Go to bed early tonight."),
            FlashcardItem(id: "fc-k8", track: .topik, lang: "ko-KR", stage: "TOPIK II · Cause", pattern: "-느라고", pos: "Action Verb + -느라고", meaning: "Because of doing (busy/negative)", nuance: "Same subject required; explains why another action failed.", jp: "숙제를 하느라고 전화를 못 받았어요.", en: "I couldn't answer the phone because I was doing homework."),
        ],
    ]

    // Evidence: src/data/tracksData.ts SRS_ITEMS_BY_TRACK (L632-650) + full 16-grammar-point coverage
    public static let srsItemsByTrack: [TrackKey: [SRSPromptItem]] = [
        .jlpt: [
            SRSPromptItem(id: "srs-j1", grammarId: "jlpt-wake", stage: "SRS Stage 4 · Verb", before: "明日テストがあるので、今夜は寝る", blank: "わけにはいかない", after: "。", en: "I have a test tomorrow, so I cannot afford to sleep tonight.", hint: "Moral obligation or social pressure prevents the action.", speech: "明日テストがあるので、今夜は寝るわけにはいかない。"),
            SRSPromptItem(id: "srs-j2", grammarId: "jlpt-zaru", stage: "SRS Stage 5 · Verb", before: "雨がひどいので、試合は中止せ", blank: "ざるを得ない", after: "。", en: "Because the rain is heavy, we have no choice but to cancel.", hint: "Forced by circumstances.", speech: "雨がひどいので、試合は中止せざるを得ない。"),
            SRSPromptItem(id: "srs-j3", grammarId: "jlpt-kakatte", stage: "SRS Stage 3 · Noun", before: "チームの勝利は、次の試合", blank: "にかかっている", after: "。", en: "The team’s victory hinges on the next game.", hint: "Outcome depends critically on a specific factor.", speech: "チームの勝利は、次の試合にかかっている。"),
            SRSPromptItem(id: "srs-j4", grammarId: "jlpt-kkonai", stage: "SRS Stage 5 · Verb", before: "こんな難しい漢字、一日で覚えられ", blank: "っこない", after: "。", en: "There is no chance I can memorize such difficult kanji in one day.", hint: "Strong casual denial of possibility (ます-stem + っこない).", speech: "こんな難しい漢字、一日で覚えられっこない。"),
            SRSPromptItem(id: "srs-j5", grammarId: "jlpt-okagede", stage: "SRS Stage 6 · Conjunction", before: "先生の", blank: "おかげで", after: "、JLPT N3に合格できました。", en: "Thanks to my teacher, I was able to pass JLPT N3.", hint: "Attribute a positive result with gratitude.", speech: "先生のおかげで、JLPT N3に合格できました。"),
            SRSPromptItem(id: "srs-j6", grammarId: "jlpt-kawakarana", stage: "SRS Stage 7 · Embedded", before: "彼がいつ来る", blank: "かわからない", after: "。", en: "I do not know when he will arrive.", hint: "Embed an uncertain question (plain form + かわからない).", speech: "彼がいつ来るかわからない。"),
            SRSPromptItem(id: "srs-j7", grammarId: "jlpt-kuseni", stage: "SRS Stage 7 · Particle", before: "約束した", blank: "くせに", after: "、来なかった。", en: "Even though they promised, they did not come.", hint: "Expresses disapproval or criticism ('even though').", speech: "約束したくせに、来なかった。"),
            SRSPromptItem(id: "srs-j8", grammarId: "jlpt-bakari", stage: "SRS Stage 3 · Conjunction", before: "傘を持たなかった", blank: "ばかりに", after: "、雨に濡れてしまった。", en: "Simply because I did not bring an umbrella, I got soaked in the rain.", hint: "Emphasizes a single unfortunate cause ('simply because').", speech: "傘を持たなかったばかりに、雨に濡れてしまった。"),
        ],
        .toeic: [
            SRSPromptItem(id: "srs-t1", grammarId: "toeic-inspite", stage: "SRS Stage 4 · Connector", before: "", blank: "In spite of", after: " the delay, the meeting started on time.", en: "Despite the delay, the meeting started on time.", hint: "Followed by a noun phrase.", speech: "In spite of the delay, the meeting started on time."),
            SRSPromptItem(id: "srs-t2", grammarId: "toeic-supposed", stage: "SRS Stage 5 · Modal", before: "All staff are ", blank: "supposed to", after: " submit reports by Friday.", en: "All staff are expected to submit reports by Friday.", hint: "Expected schedule or duty.", speech: "All staff are supposed to submit reports by Friday."),
            SRSPromptItem(id: "srs-t3", grammarId: "toeic-hadbetter", stage: "SRS Stage 7 · Advisory", before: "We ", blank: "had better", after: " double-check the quarterly figures before the board meeting.", en: "We should strongly double-check the quarterly figures before the board meeting.", hint: "Strong recommendation or warning (+ base verb).", speech: "We had better double-check the quarterly figures before the board meeting."),
            SRSPromptItem(id: "srs-t4", grammarId: "toeic-provided", stage: "SRS Stage 4 · Conditional", before: "A full refund is available ", blank: "provided that", after: " the receipt is presented.", en: "A full refund is available on the condition that the receipt is presented.", hint: "Formal conditional conjunction ('on the condition that').", speech: "A full refund is available provided that the receipt is presented."),
            SRSPromptItem(id: "srs-t5", grammarId: "toeic-prior", stage: "SRS Stage 5 · Preposition", before: "Please back up all project files ", blank: "prior to", after: " the server upgrade.", en: "Please back up all project files before the server upgrade.", hint: "Formal 'before' followed by a noun phrase.", speech: "Please back up all project files prior to the server upgrade."),
            SRSPromptItem(id: "srs-t6", grammarId: "toeic-so-that", stage: "SRS Stage 3 · Purpose", before: "We sent the agenda early ", blank: "so that", after: " everyone could prepare questions.", en: "We sent the agenda early in order that everyone could prepare questions.", hint: "Introduces a purpose clause paired with a modal verb.", speech: "We sent the agenda early so that everyone could prepare questions."),
            SRSPromptItem(id: "srs-t7", grammarId: "toeic-whether", stage: "SRS Stage 6 · Conjunction", before: "Please confirm ", blank: "whether", after: " the supplier can ship the parts by Thursday.", en: "Please confirm if the supplier can ship the parts by Thursday.", hint: "Indirect yes/no question or alternative condition.", speech: "Please confirm whether the supplier can ship the parts by Thursday."),
            SRSPromptItem(id: "srs-t8", grammarId: "toeic-regarding", stage: "SRS Stage 4 · Correspondence", before: "", blank: "Regarding", after: " your recent invoice, our accounting team has issued payment.", en: "Concerning your recent invoice, our accounting team has issued payment.", hint: "Formal email preposition meaning 'concerning'.", speech: "Regarding your recent invoice, our accounting team has issued payment."),
        ],
        .hsk: [
            SRSPromptItem(id: "srs-h1", grammarId: "hsk-budan", stage: "SRS Stage 4 · Conjunction", before: "她", blank: "不但", after: "会说中文，而且写得很好。", en: "She not only speaks Chinese, but also writes very well.", hint: "Paired with 而且 (not only... but also...).", speech: "她不但会说中文，而且写得很好。"),
            SRSPromptItem(id: "srs-h2", grammarId: "hsk-ba", stage: "SRS Stage 4 · Structure", before: "请", blank: "把", after: "门关上，外面风很大。", en: "Please close the door; it is very windy outside.", hint: "Disposal construction placing the definite object before the verb.", speech: "请把门关上，外面风很大。"),
            SRSPromptItem(id: "srs-h3", grammarId: "hsk-yuelaiyue", stage: "SRS Stage 5 · Adverb", before: "天气", blank: "越来越", after: "冷了，多穿点衣服。", en: "The weather is getting colder and colder.", hint: "Gradual change over time.", speech: "天气越来越冷了，多穿点衣服。"),
            SRSPromptItem(id: "srs-h4", grammarId: "hsk-suiran", stage: "SRS Stage 6 · Concession", before: "", blank: "虽然", after: "外面下雨了，但是他还是去跑步了。", en: "Although it rained outside, he still went jogging.", hint: "Concessive pair with 但是 ('although').", speech: "虽然外面下雨了，但是他还是去跑步了。"),
            SRSPromptItem(id: "srs-h5", grammarId: "hsk-yinwei", stage: "SRS Stage 5 · Cause", before: "", blank: "因为", after: "坐地铁很快，所以我们每天都坐地铁上班。", en: "Because taking the subway is fast, we take it to work every day.", hint: "Paired with 所以 to introduce a reason.", speech: "因为坐地铁很快，所以我们每天都坐地铁上班。"),
            SRSPromptItem(id: "srs-h6", grammarId: "hsk-zhiyao", stage: "SRS Stage 4 · Conditional", before: "", blank: "只要", after: "每天练习，你的中文就会越来越好。", en: "As long as you practice every day, your Chinese will get better and better.", hint: "Sufficient condition paired with 就 ('as long as').", speech: "只要每天练习，你的中文就会越来越好。"),
            SRSPromptItem(id: "srs-h7", grammarId: "hsk-jishi", stage: "SRS Stage 3 · Concession", before: "", blank: "即使", after: "遇到困难，他也从来不放弃。", en: "Even if he faces difficulties, he never gives up.", hint: "Hypothetical concession paired with 也 ('even if').", speech: "即使遇到困难，他也从来不放弃。"),
            SRSPromptItem(id: "srs-h8", grammarId: "hsk-chufa", stage: "SRS Stage 4 · Preposition", before: "", blank: "除了", after: "汉语以外，她还会说英语和日语。", en: "Besides Chinese, she also speaks English and Japanese.", hint: "Means 'besides / in addition to' when paired with 还.", speech: "除了汉语以外，她还会说英语和日语。"),
        ],
        .topik: [
            SRSPromptItem(id: "srs-k1", grammarId: "topik-ppunman", stage: "SRS Stage 5 · Connector", before: "이 식당은 맛있을 ", blank: "뿐만 아니라", after: " 가격도 싸요.", en: "This restaurant is not only delicious but also affordable.", hint: "Not only... but also...", speech: "이 식당은 맛있을 뿐만 아니라 가격도 싸요."),
            SRSPromptItem(id: "srs-k2", grammarId: "topik-barame", stage: "SRS Stage 4 · Cause", before: "비가 오는 ", blank: "바람에", after: " 소풍을 못 갔어요.", en: "Because it rained, we could not go on the picnic.", hint: "Unintended negative result.", speech: "비가 오는 바람에 소풍을 못 갔어요."),
            SRSPromptItem(id: "srs-k3", grammarId: "topik-myeondoeda", stage: "SRS Stage 7 · Expression", before: "여기에 이름만 쓰", blank: "면 됩니다", after: ".", en: "All you need to do is write your name here.", hint: "Sufficient condition: 'All you need to do is...' (-(으)면 되다).", speech: "여기에 이름만 쓰면 됩니다."),
            SRSPromptItem(id: "srs-k4", grammarId: "topik-giwihae", stage: "SRS Stage 5 · Purpose", before: "건강을 지키", blank: "기 위해서", after: " 매일 아침 운동해요.", en: "I exercise every morning in order to stay healthy.", hint: "Expresses purpose ('in order to').", speech: "건강을 지키기 위해서 매일 아침 운동해요."),
            SRSPromptItem(id: "srs-k5", grammarId: "topik-geodeunyo", stage: "SRS Stage 4 · Reason", before: "오늘 일찍 가야 해요. 중요한 약속이 있", blank: "거든요", after: ".", en: "I have to leave early today. You see, I have an important appointment.", hint: "Explanatory ending giving new background info.", speech: "오늘 일찍 가야 해요. 중요한 약속이 있거든요."),
            SRSPromptItem(id: "srs-k6", grammarId: "topik-deokbune", stage: "SRS Stage 6 · Cause", before: "친구의 도움 ", blank: "덕분에", after: " 시험을 잘 볼 수 있었어요.", en: "Thanks to my friend's help, I was able to do well on the test.", hint: "Positive cause ('thanks to').", speech: "친구의 도움 덕분에 시험을 잘 볼 수 있었어요."),
            SRSPromptItem(id: "srs-k7", grammarId: "topik-janha", stage: "SRS Stage 3 · Shared Info", before: "내일이 시험이", blank: "잖아요", after: ". 오늘 밤에는 일찍 자세요.", en: "Tomorrow is the exam, you know. Go to sleep early tonight.", hint: "Reminds listener of shared knowledge.", speech: "내일이 시험이잖아요. 오늘 밤에는 일찍 자세요."),
            SRSPromptItem(id: "srs-k8", grammarId: "topik-eurago", stage: "SRS Stage 4 · Cause", before: "숙제를 하", blank: "느라고", after: " 전화를 못 받았어요.", en: "I couldn't answer the phone because I was busy doing homework.", hint: "Being occupied with an action prevented another action.", speech: "숙제를 하느라고 전화를 못 받았어요."),
        ],
    ]

    // Evidence: src/data/tracksData.ts QUIZZES_BY_TRACK (L662-769)
    public static let quizzesByTrack: [TrackKey: TrackQuizzes] = [
        .jlpt: TrackQuizzes(
            daily: [
                QuizQuestion(cat: "Verb Conjugation", prompt: "明日テストがあるので、今夜は寝る（　　）。", en: "I have a test tomorrow, so I cannot afford to sleep tonight.", options: ["わけにはいかない", "おかげで", "っこない", "くせに"], answer: 0),
                QuizQuestion(cat: "Particles & Conjunctions", prompt: "先生の（　　）、JLPT N3に合格できました。", en: "Thanks to my teacher, I was able to pass JLPT N3.", options: ["せいで", "おかげで", "くせに", "ばかりに"], answer: 1),
                QuizQuestion(cat: "Nuance", prompt: "こんな難しい漢字、一日で覚えられ（　　）。", en: "There is no way I can memorize such difficult kanji in one day.", options: ["ざるを得ない", "わけにはいかない", "っこない", "にかかっている"], answer: 2),
            ],
            mini: [
                QuizQuestion(cat: "Rapid Check", prompt: "雨がひどいので、試合は中止せ（　　）。", en: "Because the rain is heavy, we have no choice but to cancel.", options: ["ざるを得ない", "っこない", "おかげで", "くせに"], answer: 0),
                QuizQuestion(cat: "Rapid Check", prompt: "チームの勝利は、次の試合に（　　）。", en: "The team’s victory hinges on the next game.", options: ["わけにはいかない", "かかっている", "かわからない", "ざるを得ない"], answer: 1),
            ],
            sectionQuizzes: SectionQuizzes(
                verbs: [
                    QuizQuestion(cat: "Part 1 · Verb Conjugation", prompt: "予算が足りないため、計画を変更（　　）を得なかった。", en: "Because the budget was insufficient, we had no choice but to change the plan.", options: ["せざる", "するざる", "しざる", "したざる"], answer: 0),
                    QuizQuestion(cat: "Part 1 · Verb Conjugation", prompt: "秘密を他の人に話す（　　）。", en: "I cannot afford to tell this secret to anyone else.", options: ["わけにはいかない", "わけがある", "はずがない", "つもりだ"], answer: 0),
                    QuizQuestion(cat: "Part 1 · Verb Conjugation", prompt: "あの人は時間通りに（　　）よ。", en: "There is no way that person will wake up on time.", options: ["起きられっこない", "起きるっこない", "起きっこないだ", "起きたっこない"], answer: 0),
                ],
                particles: [
                    QuizQuestion(cat: "Part 2 · Connectors & Clauses", prompt: "合格できるかどうかは、毎日の努力（　　）。", en: "Whether you pass depends on daily effort.", options: ["にかかっている", "にとって", "について", "にくらべて"], answer: 0),
                    QuizQuestion(cat: "Part 2 · Connectors & Clauses", prompt: "彼がいつ来る（　　）わからない。", en: "I do not know when he is coming.", options: ["かまだ", "かのに", "かのを", "からに"], answer: 0),
                    QuizQuestion(cat: "Part 2 · Connectors & Clauses", prompt: "毎日練習した（　　）、日本語が上手になった。", en: "Thanks to practicing every day, my Japanese improved.", options: ["おかげで", "くせに", "せいで", "ために"], answer: 0),
                ],
                nuance: [
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "自分は何も知らない（　　）、文句ばかり言う。", en: "Even though he knows nothing himself, he just complains.", options: ["くせに", "おかげで", "ばかりに", "ように"], answer: 0),
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "上司の頼みだから、断る（　　）。", en: "Since it is my boss’s request, I cannot refuse.", options: ["わけにはいかない", "っこない", "かわからない", "おかげだ"], answer: 0),
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "終電を逃したので、タクシーで帰ら（　　）。", en: "I missed the last train, so I had no choice but to take a taxi home.", options: ["ざるを得ない", "わけにいく", "っこない", "くせに"], answer: 0),
                ]
            )
        ),
        .toeic: TrackQuizzes(
            daily: [
                QuizQuestion(cat: "TOEIC Part 5 · Preposition", prompt: "_______ the heavy rain, the outdoor event was not canceled.", en: "Choose the best connector before a noun phrase.", options: ["In spite of", "Although", "Even though", "Because"], answer: 0),
                QuizQuestion(cat: "TOEIC Part 5 · Word Form", prompt: "All employees are _______ to attend the safety briefing.", en: "Passive obligation structure.", options: ["require", "required", "requiring", "requirement"], answer: 1),
            ],
            mini: [
                QuizQuestion(cat: "Business Vocab", prompt: "The committee reached a _______ agreement on the budget.", en: "Provisional / not final yet.", options: ["tentative", "tentatively", "tentation", "tent"], answer: 0),
            ],
            sectionQuizzes: SectionQuizzes(
                verbs: [
                    QuizQuestion(cat: "Part 1 · Verb Forms & Modals", prompt: "The courier is _______ to arrive before noon with the contracts.", en: "Expected schedule using modal expression.", options: ["supposed", "suppose", "supposing", "supposedly"], answer: 0),
                    QuizQuestion(cat: "Part 1 · Verb Forms & Modals", prompt: "We had better _______ the quarterly figures before the board meeting.", en: "Use bare infinitive after \"had better\".", options: ["double-check", "to double-check", "double-checked", "double-checking"], answer: 0),
                    QuizQuestion(cat: "Part 1 · Verb Forms & Modals", prompt: "You had better _______ miss the morning shuttle to the airport.", en: "Negative form of \"had better\".", options: ["not", "do not", "not to", "never to"], answer: 0),
                ],
                particles: [
                    QuizQuestion(cat: "Part 2 · Prepositions & Clauses", prompt: "In spite of _______ costs, our regional branch stayed profitable.", en: "Connector followed by noun phrase.", options: ["rising", "rose", "they rose", "rise of"], answer: 0),
                    QuizQuestion(cat: "Part 2 · Prepositions & Clauses", prompt: "_______ the quarterly review was postponed, the team kept preparing.", en: "Full clause requires a subordinating conjunction.", options: ["Although", "In spite of", "Despite", "During"], answer: 0),
                    QuizQuestion(cat: "Part 2 · Prepositions & Clauses", prompt: "All receipts must be submitted _______ Friday at 5:00 PM.", en: "Deadline preposition.", options: ["by", "until", "since", "between"], answer: 0),
                ],
                nuance: [
                    QuizQuestion(cat: "Part 3 · Business Nuance", prompt: "Please send me your travel _______ so I can arrange the hotel pickup.", en: "Planned route and schedule for a trip.", options: ["itinerary", "inventory", "invoice", "initiative"], answer: 0),
                    QuizQuestion(cat: "Part 3 · Business Nuance", prompt: "The company will _______ employees for approved conference travel.", en: "Repay out-of-pocket expenses.", options: ["reimburse", "require", "reserve", "resign"], answer: 0),
                    QuizQuestion(cat: "Part 3 · Business Nuance", prompt: "Our marketing team tracks conversion rate as a primary _______.", en: "Measurable performance indicator.", options: ["KPI", "ETA", "NDA", "FAQ"], answer: 0),
                ]
            )
        ),
        .hsk: TrackQuizzes(
            daily: [
                QuizQuestion(cat: "HSK 4 · Conjunction", prompt: "她_______会说中文，而且写得很好。", en: "She not only speaks Chinese, but also writes well.", options: ["不但", "虽然", "因为", "所以"], answer: 0),
                QuizQuestion(cat: "HSK 4 · Sentence Order", prompt: "请_______门关上，外面风很大。", en: "Please close the door; it is windy outside.", options: ["被", "把", "让", "给"], answer: 1),
            ],
            mini: [
                QuizQuestion(cat: "Rapid Check", prompt: "天气_______冷了，多穿点衣服。", en: "The weather is getting colder and colder.", options: ["越来越", "一边", "还是", "虽然"], answer: 0),
            ],
            sectionQuizzes: SectionQuizzes(
                verbs: [
                    QuizQuestion(cat: "Part 1 · Verb & 把-Structures", prompt: "我把今天的作业都_______了。", en: "I finished all of today’s homework (requires result complement).", options: ["做完", "做", "很做", "做了做"], answer: 0),
                    QuizQuestion(cat: "Part 1 · Verb & 把-Structures", prompt: "请把窗户_______，屋里太闷了。", en: "Please open the window; it is stuffy inside.", options: ["打开", "打", "开很", "开在"], answer: 0),
                    QuizQuestion(cat: "Part 1 · Verb & 把-Structures", prompt: "我们_______下个月去上海出差。", en: "We plan to go on a business trip to Shanghai next month.", options: ["打算", "越来越", "不但", "而且"], answer: 0),
                ],
                particles: [
                    QuizQuestion(cat: "Part 2 · Conjunctions & Pairs", prompt: "这家店不但便宜，_______服务也很好。", en: "This shop is not only cheap, but the service is also good.", options: ["而且", "但是", "所以", "或者"], answer: 0),
                    QuizQuestion(cat: "Part 2 · Conjunctions & Pairs", prompt: "虽然外面下雨了，_______他还是去跑步了。", en: "Although it rained outside, he still went jogging.", options: ["但是", "而且", "因为", "所以"], answer: 0),
                    QuizQuestion(cat: "Part 2 · Conjunctions & Pairs", prompt: "_______坐地铁很快，所以我们每天都坐地铁上班。", en: "Because taking the subway is fast, we take it to work every day.", options: ["因为", "虽然", "不但", "即使"], answer: 0),
                ],
                nuance: [
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "现在城市里的公园_______多了。", en: "There are more and more parks in the city now (never add 很).", options: ["越来越", "越很", "非常越", "更加越"], answer: 0),
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "他终于做出了一个重要的_______。", en: "He finally made an important decision.", options: ["决定", "打算", "散步", "变化"], answer: 0),
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "晚饭后很多人在公园里_______。", en: "Many people take a walk in the park after dinner.", options: ["散步", "决定", "关上", "不但"], answer: 0),
                ]
            )
        ),
        .topik: TrackQuizzes(
            daily: [
                QuizQuestion(cat: "TOPIK II · Cause", prompt: "비가 오는 _______ 소풍을 못 갔어요.", en: "Because it rained, we could not go on the picnic.", options: ["바람에", "뿐만 아니라", "면 되다", "덕분에"], answer: 0),
                QuizQuestion(cat: "TOPIK II · Connector", prompt: "이 식당은 맛있을 _______ 가격도 싸요.", en: "This restaurant is not only delicious but also cheap.", options: ["바람에", "뿐만 아니라", "기 때문에", "거나"], answer: 1),
            ],
            mini: [
                QuizQuestion(cat: "Rapid Check", prompt: "여기에 이름만 쓰면 _______.", en: "All you need to do is write your name here.", options: ["됩니다", "바람입니다", "뿐입니다", "안 됩니다"], answer: 0),
            ],
            sectionQuizzes: SectionQuizzes(
                verbs: [
                    QuizQuestion(cat: "Part 1 · Verb Endings", prompt: "여기에 서명만 _______ 신청이 끝납니다.", en: "All you need to do is sign here to finish the application.", options: ["하면", "하는 바람에", "할 뿐만 아니라", "하느라고"], answer: 0),
                    QuizQuestion(cat: "Part 1 · Verb Endings", prompt: "지하철은 빠를 _______ 시간도 정확합니다.", en: "Attach -(으)ㄹ 뿐만 아니라 to a vowel/ㄹ-stem.", options: ["뿐만 아니라", "을 뿐만 아니라", "는 바람에", "면 되다"], answer: 0),
                    QuizQuestion(cat: "Part 1 · Verb Endings", prompt: "궁금한 점이 있으면 언제든지 _______ 돼요.", en: "If you have questions, you can just ask anytime.", options: ["물어보면", "물어보는 바람에", "물어볼 뿐만 아니라", "물어봤으면"], answer: 0),
                ],
                particles: [
                    QuizQuestion(cat: "Part 2 · Connectors & Cause", prompt: "늦잠을 자는 _______ 아침 버스를 놓쳤어요.", en: "Because I overslept, I missed the morning bus.", options: ["바람에", "덕분에", "뿐만 아니라", "면"], answer: 0),
                    QuizQuestion(cat: "Part 2 · Connectors & Cause", prompt: "그는 한국어_______ 영어도 아주 잘해요.", en: "Noun + 뿐만 아니라 (not only Korean, but also English).", options: ["뿐만 아니라", "는 바람에", "으면 되다", "기 위해"], answer: 0),
                    QuizQuestion(cat: "Part 2 · Connectors & Cause", prompt: "친구의 도움 _______ 시험을 잘 볼 수 있었어요.", en: "Thanks to my friend’s help (positive cause), I did well on the test.", options: ["덕분에", "바람에", "탓에", "때문에 못"], answer: 0),
                ],
                nuance: [
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "갑자기 정전이 되는 _______ 작업을 저장하지 못했어요.", en: "Unintended negative result from a sudden power outage.", options: ["바람에", "덕분에", "면 되다", "뿐만 아니라"], answer: 0),
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "오늘 친구와 중요한 _______이 있어서 일찍 가야 해요.", en: "I have an important appointment with a friend today.", options: ["약속", "결정", "환경", "지하철"], answer: 0),
                    QuizQuestion(cat: "Part 3 · Nuance & Usage", prompt: "모두와 상의한 끝에 어려운 _______을 내렸습니다.", en: "After consulting everyone, we made a difficult decision.", options: ["결정", "약속", "소풍", "바람"], answer: 0),
                ]
            )
        ),
    ]

    // Evidence: src/data/tracksData.ts NEWS_BY_TRACK (L686-973)
    public static let newsByTrack: [TrackKey: [NewsArticle]] = [
        .jlpt: [
            NewsArticle(
                id: "news-jlpt-1",
                track: .jlpt,
                lang: "ja-JP",
                badge: "Today's Read · JLPT N3",
                date: "Dec 8",
                readTime: "3 min",
                titleSegments: [
                    NewsSegment(text: "日本", ruby: "にほん"),
                    NewsSegment(text: "の"),
                    NewsSegment(text: "鉄道", ruby: "てつどう"),
                    NewsSegment(text: "とキャッシュレス"),
                    NewsSegment(text: "化", ruby: "か"),
                ],
                paragraphs: [
                    [
                        NewsSegment(text: "最近", ruby: "さいきん"),
                        NewsSegment(text: "、ICカードの"),
                        NewsSegment(
                            text: "おかげで",
                            dictWord: NewsDictWord(word: "おかげで", reading: "お陰で · okagede", meaning: "Thanks to, because of (positive)"),
                            grammarId: "jlpt-okagede"
                        ),
                        NewsSegment(text: "、"),
                        NewsSegment(
                            text: "切符",
                            ruby: "きっぷ",
                            dictWord: NewsDictWord(word: "切符", reading: "きっぷ · kippu", meaning: "Ticket (train, bus)")
                        ),
                        NewsSegment(text: "を"),
                        NewsSegment(text: "買", ruby: "か"),
                        NewsSegment(text: "わずに"),
                        NewsSegment(text: "電車", ruby: "でんしゃ"),
                        NewsSegment(text: "に"),
                        NewsSegment(text: "乗", ruby: "の"),
                        NewsSegment(text: "る"),
                        NewsSegment(text: "人", ruby: "ひと"),
                        NewsSegment(text: "が"),
                        NewsSegment(text: "増", ruby: "ふ"),
                        NewsSegment(text: "えています。"),
                    ],
                    [
                        NewsSegment(text: "しかし、"),
                        NewsSegment(text: "安全", ruby: "あんぜん"),
                        NewsSegment(text: "のため、"),
                        NewsSegment(text: "駅員", ruby: "えきいん"),
                        NewsSegment(text: "は"),
                        NewsSegment(
                            text: "点検",
                            ruby: "てんけん",
                            dictWord: NewsDictWord(word: "点検", reading: "てんけん · tenken", meaning: "Inspection, maintenance check")
                        ),
                        NewsSegment(text: "を"),
                        NewsSegment(text: "休", ruby: "やす"),
                        NewsSegment(text: "む"),
                        NewsSegment(
                            text: "わけにはいかない",
                            dictWord: NewsDictWord(word: "わけにはいかない", reading: "wake ni wa ikanai", meaning: "Must not / Cannot afford to"),
                            grammarId: "jlpt-wake"
                        ),
                        NewsSegment(text: "と"),
                        NewsSegment(text: "話", ruby: "はな"),
                        NewsSegment(text: "しています。"),
                    ],
                ],
                translation: "Recently, thanks to IC cards, more people ride trains without buying paper tickets. However, for safety, station staff say they cannot afford to skip inspections.",
                speech: "日本の鉄道とキャッシュレス化。最近、ICカードのおかげで、切符を買わずに電車に乗る人が増えています。しかし、安全のため、駅員は点検を休むわけにはいかないと話しています。",
                grammarIds: ["jlpt-okagede", "jlpt-wake"]
            ),
            NewsArticle(
                id: "news-jlpt-2",
                track: .jlpt,
                lang: "ja-JP",
                badge: "Dec 7 · 4 N3 grammar points",
                date: "Dec 7",
                readTime: "4 min",
                titleSegments: [
                    NewsSegment(text: "東京", ruby: "とうきょう"),
                    NewsSegment(text: "の"),
                    NewsSegment(text: "新", ruby: "あたら"),
                    NewsSegment(text: "しい"),
                    NewsSegment(text: "図書館", ruby: "としょかん"),
                    NewsSegment(text: "が"),
                    NewsSegment(text: "開館", ruby: "かいかん"),
                ],
                paragraphs: [
                    [
                        NewsSegment(text: "先週", ruby: "せんしゅう"),
                        NewsSegment(text: "、"),
                        NewsSegment(text: "駅前", ruby: "えきまえ"),
                        NewsSegment(text: "に"),
                        NewsSegment(text: "静", ruby: "しず"),
                        NewsSegment(text: "かな"),
                        NewsSegment(
                            text: "図書館",
                            ruby: "としょかん",
                            dictWord: NewsDictWord(word: "図書館", reading: "としょかん · toshokan", meaning: "Library")
                        ),
                        NewsSegment(text: "が"),
                        NewsSegment(text: "開館", ruby: "かいかん"),
                        NewsSegment(text: "しました。"),
                        NewsSegment(text: "夜遅", ruby: "よるおそ"),
                        NewsSegment(text: "くまで"),
                        NewsSegment(text: "開", ruby: "ひら"),
                        NewsSegment(text: "いている"),
                        NewsSegment(
                            text: "おかげで",
                            dictWord: NewsDictWord(word: "おかげで", reading: "okagede", meaning: "Thanks to"),
                            grammarId: "jlpt-okagede"
                        ),
                        NewsSegment(text: "、"),
                        NewsSegment(text: "仕事帰り", ruby: "しごとがえ"),
                        NewsSegment(text: "の"),
                        NewsSegment(text: "会社員", ruby: "かいしゃいん"),
                        NewsSegment(text: "もよく"),
                        NewsSegment(text: "利用", ruby: "りよう"),
                        NewsSegment(text: "しています。"),
                    ],
                ],
                translation: "Last week, a quiet library opened in front of the station. Thanks to staying open late at night, office workers returning from work also use it frequently.",
                speech: "東京の新しい図書館が開館。先週、駅前に静かな図書館が開館しました。夜遅くまで開いているおかげで、仕事帰りの会社員もよく利用しています。",
                grammarIds: ["jlpt-okagede"]
            ),
            NewsArticle(
                id: "news-jlpt-3",
                track: .jlpt,
                lang: "ja-JP",
                badge: "Dec 6 · 3 N3 grammar points",
                date: "Dec 6",
                readTime: "3 min",
                titleSegments: [
                    NewsSegment(text: "冬", ruby: "ふゆ"),
                    NewsSegment(text: "の"),
                    NewsSegment(text: "省エネ", ruby: "しょうえね"),
                    NewsSegment(text: "対策", ruby: "たいさく"),
                    NewsSegment(text: "について"),
                ],
                paragraphs: [
                    [
                        NewsSegment(text: "今年", ruby: "ことし"),
                        NewsSegment(text: "の"),
                        NewsSegment(text: "冬", ruby: "ふゆ"),
                        NewsSegment(text: "は"),
                        NewsSegment(text: "電気代", ruby: "でんきだい"),
                        NewsSegment(text: "が"),
                        NewsSegment(text: "高", ruby: "たか"),
                        NewsSegment(text: "いため、"),
                        NewsSegment(text: "家庭", ruby: "かてい"),
                        NewsSegment(text: "でも"),
                        NewsSegment(
                            text: "節電",
                            ruby: "せつでん",
                            dictWord: NewsDictWord(word: "節電", reading: "せつでん · setsuden", meaning: "Saving electricity")
                        ),
                        NewsSegment(text: "せ"),
                        NewsSegment(
                            text: "ざるを得ない",
                            dictWord: NewsDictWord(word: "ざるを得ない", reading: "zaru wo enai", meaning: "Have no choice but to"),
                            grammarId: "jlpt-zaru"
                        ),
                        NewsSegment(text: "という"),
                        NewsSegment(text: "声", ruby: "こえ"),
                        NewsSegment(text: "が"),
                        NewsSegment(text: "多", ruby: "おお"),
                        NewsSegment(text: "いです。"),
                    ],
                ],
                translation: "Because electricity bills are high this winter, many households say they have no choice but to conserve power.",
                speech: "冬の省エネ対策について。今年の冬は電気代が高いため、家庭でも節電せざるを得ないという声が多いです。",
                grammarIds: ["jlpt-zaru"]
            ),
        ],
        .toeic: [
            NewsArticle(
                id: "news-toeic-1",
                track: .toeic,
                lang: "en-US",
                badge: "Today's Read · TOEIC 750",
                date: "Dec 8",
                readTime: "3 min",
                titleSegments: [NewsSegment(text: "Remote Work Shifts Urban Office Demand")],
                paragraphs: [
                    [
                        NewsSegment(
                            text: "In spite of",
                            dictWord: NewsDictWord(word: "In spite of", reading: "/ɪn spaɪt əv/", meaning: "Regardless of / Despite (+ Noun/Gerund)"),
                            grammarId: "toeic-inspite"
                        ),
                        NewsSegment(text: " rising commercial rents, many tech firms are adopting flexible hybrid schedules."),
                    ],
                    [
                        NewsSegment(text: "Managers are "),
                        NewsSegment(
                            text: "supposed to",
                            dictWord: NewsDictWord(word: "supposed to", reading: "be supposed to + V", meaning: "Expected or required to"),
                            grammarId: "toeic-supposed"
                        ),
                        NewsSegment(text: " finalize "),
                        NewsSegment(
                            text: "tentative",
                            dictWord: NewsDictWord(word: "tentative", reading: "/ˈtentətɪv/", meaning: "Provisional, not fixed yet")
                        ),
                        NewsSegment(text: " Q3 budgets before Friday."),
                    ],
                ],
                translation: "Despite rising commercial office rents, many technology companies are implementing flexible hybrid work schedules. Department managers are expected to finalize provisional Q3 budgets prior to Friday.",
                speech: "Remote work shifts urban office demand. In spite of rising commercial rents, many tech firms are adopting flexible hybrid schedules. Managers are supposed to finalize tentative Q3 budgets before Friday.",
                grammarIds: ["toeic-inspite", "toeic-supposed"]
            ),
            NewsArticle(
                id: "news-toeic-2",
                track: .toeic,
                lang: "en-US",
                badge: "Dec 7 · Policy Memo",
                date: "Dec 7",
                readTime: "3 min",
                titleSegments: [NewsSegment(text: "Updated Travel Reimbursement Policy")],
                paragraphs: [
                    [
                        NewsSegment(
                            text: "Regarding",
                            dictWord: NewsDictWord(word: "Regarding", reading: "/rɪˈɡɑːrdɪŋ/", meaning: "Concerning / About + Noun"),
                            grammarId: "toeic-regarding"
                        ),
                        NewsSegment(text: " regional conference travel, employees may claim hotel meals "),
                        NewsSegment(
                            text: "provided that",
                            dictWord: NewsDictWord(word: "provided that", reading: "conjunction", meaning: "On the condition that"),
                            grammarId: "toeic-provided"
                        ),
                        NewsSegment(text: " itemized receipts are uploaded within five business days."),
                    ],
                    [
                        NewsSegment(text: "Please submit your "),
                        NewsSegment(
                            text: "itinerary",
                            dictWord: NewsDictWord(word: "itinerary", reading: "/aɪˈtɪnəreri/", meaning: "Planned travel route and schedule")
                        ),
                        NewsSegment(text: " "),
                        NewsSegment(
                            text: "prior to",
                            dictWord: NewsDictWord(word: "prior to", reading: "/ˈpraɪər tuː/", meaning: "Before (formal)"),
                            grammarId: "toeic-prior"
                        ),
                        NewsSegment(text: " departure."),
                    ],
                ],
                translation: "Concerning regional conference trips, employees may request reimbursement for hotel meals on the condition that itemized receipts are uploaded within five business days. Please submit your travel schedule before departing.",
                speech: "Updated travel reimbursement policy. Regarding regional conference travel, employees may claim hotel meals provided that itemized receipts are uploaded within five business days. Please submit your itinerary prior to departure.",
                grammarIds: ["toeic-regarding", "toeic-provided", "toeic-prior"]
            ),
            NewsArticle(
                id: "news-toeic-3",
                track: .toeic,
                lang: "en-US",
                badge: "Dec 6 · Operations",
                date: "Dec 6",
                readTime: "4 min",
                titleSegments: [NewsSegment(text: "Supply Chain Logistics Review")],
                paragraphs: [
                    [
                        NewsSegment(text: "Our warehouse team revised shipment labels "),
                        NewsSegment(
                            text: "so that",
                            dictWord: NewsDictWord(word: "so that", reading: "purpose clause", meaning: "In order that + Subject + Modal"),
                            grammarId: "toeic-so-that"
                        ),
                        NewsSegment(text: " customs inspectors can verify every pallet rapidly."),
                    ],
                    [
                        NewsSegment(text: "Coordinators "),
                        NewsSegment(
                            text: "had better",
                            dictWord: NewsDictWord(word: "had better", reading: "modal advisory", meaning: "Strongly recommended to"),
                            grammarId: "toeic-hadbetter"
                        ),
                        NewsSegment(text: " confirm "),
                        NewsSegment(
                            text: "whether",
                            dictWord: NewsDictWord(word: "whether", reading: "/ˈweðər/", meaning: "If / which of two alternatives"),
                            grammarId: "toeic-whether"
                        ),
                        NewsSegment(text: " air freight is needed before the holiday rush."),
                    ],
                ],
                translation: "Our warehouse team updated shipment labels so customs inspectors can check each pallet quickly. Logistics coordinators should make sure to confirm if air freight is required ahead of the holiday surge.",
                speech: "Supply chain logistics review. Our warehouse team revised shipment labels so that customs inspectors can verify every pallet rapidly. Coordinators had better confirm whether air freight is needed before the holiday rush.",
                grammarIds: ["toeic-so-that", "toeic-hadbetter", "toeic-whether"]
            ),
        ],
        .hsk: [
            NewsArticle(
                id: "news-hsk-1",
                track: .hsk,
                lang: "zh-CN",
                badge: "Today's Read · HSK 4",
                date: "Dec 8",
                readTime: "3 min",
                titleSegments: [NewsSegment(text: "城市公园的新变化")],
                paragraphs: [
                    [
                        NewsSegment(text: "现在城市里的公园"),
                        NewsSegment(
                            text: "越来越",
                            dictWord: NewsDictWord(word: "越来越", reading: "yuè lái yuè", meaning: "More and more..."),
                            grammarId: "hsk-yuelaiyue"
                        ),
                        NewsSegment(text: "多，周末去"),
                        NewsSegment(
                            text: "散步",
                            dictWord: NewsDictWord(word: "散步", reading: "sànbù", meaning: "To take a walk")
                        ),
                        NewsSegment(text: "的人也多了。"),
                    ],
                    [
                        NewsSegment(text: "大家"),
                        NewsSegment(
                            text: "不但",
                            dictWord: NewsDictWord(word: "不但……而且……", reading: "bùdàn... érqiě...", meaning: "Not only... but also..."),
                            grammarId: "hsk-budan"
                        ),
                        NewsSegment(text: "可以在那里跑步，而且可以和朋友聊天。"),
                    ],
                ],
                translation: "Nowadays there are more and more parks in the city, and more people go for walks on weekends. Everyone can not only jog there, but also chat with friends.",
                speech: "城市公园的新变化。现在城市里的公园越来越多，周末去散步的人也多了。大家不但可以在那里跑步，而且可以和朋友聊天。",
                grammarIds: ["hsk-yuelaiyue", "hsk-budan"]
            ),
            NewsArticle(
                id: "news-hsk-2",
                track: .hsk,
                lang: "zh-CN",
                badge: "Dec 7 · HSK 4 Commute",
                date: "Dec 7",
                readTime: "3 min",
                titleSegments: [NewsSegment(text: "坐地铁上班更方便")],
                paragraphs: [
                    [
                        NewsSegment(
                            text: "因为",
                            dictWord: NewsDictWord(word: "因为……所以……", reading: "yīnwèi... suǒyǐ...", meaning: "Because..., therefore..."),
                            grammarId: "hsk-yinwei"
                        ),
                        NewsSegment(text: "早上的"),
                        NewsSegment(
                            text: "地铁",
                            dictWord: NewsDictWord(word: "地铁", reading: "dìtiě", meaning: "Subway, metro")
                        ),
                        NewsSegment(text: "又快又准时，所以很多年轻人选择坐地铁去公司。"),
                    ],
                    [
                        NewsSegment(
                            text: "虽然",
                            dictWord: NewsDictWord(word: "虽然……但是……", reading: "suīrán... dànshì...", meaning: "Although..., yet..."),
                            grammarId: "hsk-suiran"
                        ),
                        NewsSegment(text: "有时候车厢里人有点多，但是大家都可以准时到达。"),
                    ],
                ],
                translation: "Because morning subways are both fast and punctual, many young commuters choose the subway to get to work. Although trains can be crowded at times, everyone arrives on schedule.",
                speech: "坐地铁上班更方便。因为早上的地铁又快又准时，所以很多年轻人选择坐地铁去公司。虽然有时候车厢里人有点多，但是大家都可以准时到达。",
                grammarIds: ["hsk-yinwei", "hsk-suiran"]
            ),
            NewsArticle(
                id: "news-hsk-3",
                track: .hsk,
                lang: "zh-CN",
                badge: "Dec 6 · HSK 4 Study",
                date: "Dec 6",
                readTime: "3 min",
                titleSegments: [NewsSegment(text: "坚持每天练习中文")],
                paragraphs: [
                    [
                        NewsSegment(
                            text: "除了",
                            dictWord: NewsDictWord(word: "除了……以外", reading: "chúle... yǐwài", meaning: "Besides / Except for"),
                            grammarId: "hsk-chufa"
                        ),
                        NewsSegment(text: "在课堂上学习以外，李明还坚持每天读一篇短文。"),
                    ],
                    [
                        NewsSegment(text: "老师告诉他，"),
                        NewsSegment(
                            text: "只要",
                            dictWord: NewsDictWord(word: "只要……就……", reading: "zhǐyào... jiù...", meaning: "As long as..., then..."),
                            grammarId: "hsk-zhiyao"
                        ),
                        NewsSegment(text: "把生词"),
                        NewsSegment(
                            text: "决定",
                            dictWord: NewsDictWord(word: "决定", reading: "juédìng", meaning: "Decision / decide")
                        ),
                        NewsSegment(text: "记下来并反复复习，进步就会很快。"),
                    ],
                ],
                translation: "Besides studying in class, Li Ming insists on reading a short passage every day. His teacher told him that as long as he notes down new words and reviews them repeatedly, he will progress quickly.",
                speech: "坚持每天练习中文。除了在课堂上学习以外，李明还坚持每天读一篇短文。老师告诉他，只要把生词记下来并反复复习，进步就会很快。",
                grammarIds: ["hsk-chufa", "hsk-zhiyao", "hsk-ba"]
            ),
        ],
        .topik: [
            NewsArticle(
                id: "news-topik-1",
                track: .topik,
                lang: "ko-KR",
                badge: "Today's Read · TOPIK II",
                date: "Dec 8",
                readTime: "3 min",
                titleSegments: [NewsSegment(text: "대중교통 이용과 친환경 생활")],
                paragraphs: [
                    [
                        NewsSegment(text: "요즘 "),
                        NewsSegment(
                            text: "환경 보호",
                            dictWord: NewsDictWord(word: "환경 보호", reading: "hwangyeong boho", meaning: "Environmental protection")
                        ),
                        NewsSegment(text: "를 위해 지하철을 이용하는 사람이 많습니다. 지하철은 빠를 "),
                        NewsSegment(
                            text: "뿐만 아니라",
                            dictWord: NewsDictWord(word: "-(으)ㄹ 뿐만 아니라", reading: "ppunman anira", meaning: "Not only... but also..."),
                            grammarId: "topik-ppunman"
                        ),
                        NewsSegment(text: " 시간도 정확합니다."),
                    ],
                ],
                translation: "Recently many people use the subway to protect the environment. Not only is the subway fast, but it is also punctual.",
                speech: "대중교통 이용과 친환경 생활. 요즘 환경 보호를 위해 지하철을 이용하는 사람이 많습니다. 지하철은 빠를 뿐만 아니라 시간도 정확합니다.",
                grammarIds: ["topik-ppunman"]
            ),
            NewsArticle(
                id: "news-topik-2",
                track: .topik,
                lang: "ko-KR",
                badge: "Dec 7 · TOPIK II Campus",
                date: "Dec 7",
                readTime: "3 min",
                titleSegments: [NewsSegment(text: "건강한 아침 습관 만들기")],
                paragraphs: [
                    [
                        NewsSegment(text: "학생들이 "),
                        NewsSegment(
                            text: "건강",
                            dictWord: NewsDictWord(word: "건강", reading: "geongang", meaning: "Health")
                        ),
                        NewsSegment(text: "을 지키"),
                        NewsSegment(
                            text: "기 위해서",
                            dictWord: NewsDictWord(word: "-기 위해서", reading: "-gi wihaeseo", meaning: "In order to / for the sake of"),
                            grammarId: "topik-giwihae"
                        ),
                        NewsSegment(text: " 아침 식사를 챙겨 먹고 있습니다."),
                    ],
                    [
                        NewsSegment(text: "규칙적인 운동 "),
                        NewsSegment(
                            text: "덕분에",
                            dictWord: NewsDictWord(word: "덕분에", reading: "deokbune", meaning: "Thanks to (positive)"),
                            grammarId: "topik-deokbune"
                        ),
                        NewsSegment(text: " 수업 집중력도 높아졌어요."),
                    ],
                ],
                translation: "Students are eating breakfast regularly in order to protect their health. Thanks to consistent exercise, their concentration in class has also improved.",
                speech: "건강한 아침 습관 만들기. 학생들이 건강을 지키기 위해서 아침 식사를 챙겨 먹고 있습니다. 규칙적인 운동 덕분에 수업 집중력도 높아졌어요.",
                grammarIds: ["topik-giwihae", "topik-deokbune"]
            ),
            NewsArticle(
                id: "news-topik-3",
                track: .topik,
                lang: "ko-KR",
                badge: "Dec 6 · TOPIK II Daily",
                date: "Dec 6",
                readTime: "3 min",
                titleSegments: [NewsSegment(text: "도서관 이용 안내와 시험 준비")],
                paragraphs: [
                    [
                        NewsSegment(text: "어제는 시험 준비를 하"),
                        NewsSegment(
                            text: "느라고",
                            dictWord: NewsDictWord(word: "-느라고", reading: "-neurago", meaning: "Because of doing (unable to do other things)"),
                            grammarId: "topik-eurago"
                        ),
                        NewsSegment(text: " 도서관에서 늦게까지 공부했어요."),
                    ],
                    [
                        NewsSegment(text: "회원 카드를 만들려면 안내 데스크에서 이름만 쓰"),
                        NewsSegment(
                            text: "면 됩니다",
                            dictWord: NewsDictWord(word: "-(으)면 되다", reading: "-myeon doeda", meaning: "All you need to do is..."),
                            grammarId: "topik-myeondoeda"
                        ),
                        NewsSegment(text: "."),
                    ],
                ],
                translation: "Yesterday I studied late at the library because I was busy preparing for the exam. To make a membership card, all you need to do is write your name at the information desk.",
                speech: "도서관 이용 안내와 시험 준비. 어제는 시험 준비를 하느라고 도서관에서 늦게까지 공부했어요. 회원 카드를 만들려면 안내 데스크에서 이름만 쓰면 됩니다.",
                grammarIds: ["topik-eurago", "topik-myeondoeda"]
            ),
        ],
    ]

    // Evidence: src/data/tracksData.ts KANJI_VOCAB_BY_TRACK (L975-1031)
    public static let kanjiVocabByTrack: [TrackKey: TrackKanjiVocab] = [
        .jlpt: TrackKanjiVocab(
            chars: [
                CharPracticeItem(ch: "鉄", meaning: "Iron / Railway", readings: "On: テツ · Kun: くろがね · 13 strokes", speak: "てつ"),
                CharPracticeItem(ch: "駅", meaning: "Train Station", readings: "On: エキ · 14 strokes", speak: "えき"),
                CharPracticeItem(ch: "届", meaning: "Deliver / Reach", readings: "On: カイ · Kun: とど(ける) · 8 strokes", speak: "とどける"),
                CharPracticeItem(ch: "信", meaning: "Believe / Trust", readings: "On: シン · 9 strokes", speak: "しんじる"),
                CharPracticeItem(ch: "図", meaning: "Diagram / Plan", readings: "On: ズ・ト · Kun: はか(る) · 7 strokes", speak: "ず"),
                CharPracticeItem(ch: "館", meaning: "Hall / Public Building", readings: "On: カン · Kun: やかた · 16 strokes", speak: "かん"),
                CharPracticeItem(ch: "勝", meaning: "Victory / Win", readings: "On: ショウ · Kun: か(つ) · 12 strokes", speak: "かつ"),
                CharPracticeItem(ch: "努", meaning: "Effort / Exert", readings: "On: ド · Kun: つと(める) · 7 strokes", speak: "つとめる"),
            ],
            vocab: [
                VocabItem(word: "鉄道（てつどう）", sub: "Railroad, railway · Noun", speak: "てつどう", raw: "鉄道", reading: "てつどう", meaning: "Railway"),
                VocabItem(word: "切符（きっぷ）", sub: "Ticket (train/bus) · Noun", speak: "きっぷ", raw: "切符", reading: "きっぷ", meaning: "Ticket"),
                VocabItem(word: "点検（てんけん）", sub: "Inspection, check · Suru-verb", speak: "てんけん", raw: "点検", reading: "てんけん", meaning: "Inspection"),
                VocabItem(word: "図書館（としょかん）", sub: "Library · Noun", speak: "としょかん", raw: "図書館", reading: "としょかん", meaning: "Library"),
                VocabItem(word: "勝利（しょうり）", sub: "Victory, triumph · Noun/Suru-verb", speak: "しょうり", raw: "勝利", reading: "しょうり", meaning: "Victory"),
                VocabItem(word: "努力（どりょく）", sub: "Effort, hard work · Noun/Suru-verb", speak: "どりょく", raw: "努力", reading: "どりょく", meaning: "Effort"),
            ]
        ),
        .toeic: TrackKanjiVocab(
            chars: [
                CharPracticeItem(ch: "KPI", meaning: "Key Performance Indicator", readings: "Business Metric · Abbreviation", speak: "Key performance indicator"),
                CharPracticeItem(ch: "ROI", meaning: "Return on Investment", readings: "Finance · Abbreviation", speak: "Return on investment"),
                CharPracticeItem(ch: "ETA", meaning: "Estimated Time of Arrival", readings: "Logistics · Abbreviation", speak: "Estimated time of arrival"),
                CharPracticeItem(ch: "B2B", meaning: "Business to Business", readings: "Commerce · Abbreviation", speak: "Business to business"),
                CharPracticeItem(ch: "NDA", meaning: "Non-Disclosure Agreement", readings: "Legal · Abbreviation", speak: "Non disclosure agreement"),
                CharPracticeItem(ch: "Q3", meaning: "Third Quarter", readings: "Fiscal Calendar · Abbreviation", speak: "Third quarter"),
                CharPracticeItem(ch: "RFQ", meaning: "Request for Quotation", readings: "Procurement · Abbreviation", speak: "Request for quotation"),
                CharPracticeItem(ch: "SLA", meaning: "Service Level Agreement", readings: "Operations · Abbreviation", speak: "Service level agreement"),
            ],
            vocab: [
                VocabItem(word: "Tentative", sub: "Not fixed; provisional · Adj", speak: "Tentative", raw: "Tentative", reading: "/ˈtentətɪv/", meaning: "Provisional, not final"),
                VocabItem(word: "Itinerary", sub: "Planned travel route · Noun", speak: "Itinerary", raw: "Itinerary", reading: "/aɪˈtɪnəreri/", meaning: "Planned travel route"),
                VocabItem(word: "Reimburse", sub: "Repay expenses · Verb", speak: "Reimburse", raw: "Reimburse", reading: "/ˌriːɪmˈbɜːrs/", meaning: "Repay expenses"),
                VocabItem(word: "Compliant", sub: "Following rules or standards · Adj", speak: "Compliant", raw: "Compliant", reading: "/kəmˈplaɪənt/", meaning: "In accordance with rules"),
                VocabItem(word: "Allocate", sub: "Distribute resources · Verb", speak: "Allocate", raw: "Allocate", reading: "/ˈæləkeɪt/", meaning: "Distribute for a purpose"),
                VocabItem(word: "Invoice", sub: "Itemized bill for goods · Noun", speak: "Invoice", raw: "Invoice", reading: "/ˈɪnvɔɪs/", meaning: "Bill for goods or services"),
            ]
        ),
        .hsk: TrackKanjiVocab(
            chars: [
                CharPracticeItem(ch: "铁", meaning: "Iron / Subway", readings: "tiě · 10 strokes", speak: "铁"),
                CharPracticeItem(ch: "站", meaning: "Station / Stand", readings: "zhàn · 10 strokes", speak: "站"),
                CharPracticeItem(ch: "信", meaning: "Letter / Trust", readings: "xìn · 9 strokes", speak: "信"),
                CharPracticeItem(ch: "电", meaning: "Electricity", readings: "diàn · 5 strokes", speak: "电"),
                CharPracticeItem(ch: "算", meaning: "Calculate / Plan", readings: "suàn · 14 strokes", speak: "算"),
                CharPracticeItem(ch: "决", meaning: "Decide / Determine", readings: "jué · 6 strokes", speak: "决"),
                CharPracticeItem(ch: "练", meaning: "Practice / Train", readings: "liàn · 8 strokes", speak: "练"),
                CharPracticeItem(ch: "习", meaning: "Study / Habit", readings: "xí · 3 strokes", speak: "习"),
            ],
            vocab: [
                VocabItem(word: "地铁 (dìtiě)", sub: "Subway, metro · Noun", speak: "地铁", raw: "地铁", reading: "dìtiě", meaning: "Subway, metro"),
                VocabItem(word: "打算 (dǎsuàn)", sub: "Plan, intend · Verb/Noun", speak: "打算", raw: "打算", reading: "dǎsuàn", meaning: "Plan, intend"),
                VocabItem(word: "决定 (juédìng)", sub: "Decide, decision · Verb", speak: "决定", raw: "决定", reading: "juédìng", meaning: "Decide, decision"),
                VocabItem(word: "练习 (liànxí)", sub: "Practice, exercise · Verb/Noun", speak: "练习", raw: "练习", reading: "liànxí", meaning: "Practice"),
                VocabItem(word: "散步 (sànbù)", sub: "Take a walk · Verb", speak: "散步", raw: "散步", reading: "sànbù", meaning: "Take a walk"),
                VocabItem(word: "准时 (zhǔnshí)", sub: "On time, punctual · Adj", speak: "准时", raw: "准时", reading: "zhǔnshí", meaning: "Punctual, on time"),
            ]
        ),
        .topik: TrackKanjiVocab(
            chars: [
                CharPracticeItem(ch: "한", meaning: "Korea / Great", readings: "ㅎ + ㅏ + ㄴ (han)", speak: "한"),
                CharPracticeItem(ch: "글", meaning: "Writing / Script", readings: "ㄱ + ㅡ + ㄹ (geul)", speak: "글"),
                CharPracticeItem(ch: "역", meaning: "Station", readings: "ㅇ + ㅕ + ㄱ (yeok)", speak: "역"),
                CharPracticeItem(ch: "약", meaning: "Promise / Medicine", readings: "ㅇ + ㅑ + ㄱ (yak)", speak: "약"),
                CharPracticeItem(ch: "건", meaning: "Health / Build", readings: "ㄱ + ㅓ + ㄴ (geon)", speak: "건"),
                CharPracticeItem(ch: "강", meaning: "Strong / River", readings: "ㄱ + ㅏ + ㅇ (gang)", speak: "강"),
                CharPracticeItem(ch: "시", meaning: "Time / Exam", readings: "ㅅ + ㅣ (si)", speak: "시"),
                CharPracticeItem(ch: "험", meaning: "Test / Experience", readings: "ㅎ + ㅓ + ㅁ (heom)", speak: "험"),
            ],
            vocab: [
                VocabItem(word: "지하철 (jihacheol)", sub: "Subway · Noun", speak: "지하철", raw: "지하철", reading: "jihacheol", meaning: "Subway"),
                VocabItem(word: "약속 (yaksok)", sub: "Promise, appointment · Noun", speak: "약속", raw: "약속", reading: "yaksok", meaning: "Promise, appointment"),
                VocabItem(word: "결정 (gyeoljeong)", sub: "Decision · Noun", speak: "결정", raw: "결정", reading: "gyeoljeong", meaning: "Decision"),
                VocabItem(word: "건강 (geongang)", sub: "Health · Noun", speak: "건강", raw: "건강", reading: "geongang", meaning: "Health"),
                VocabItem(word: "환경 (hwangyeong)", sub: "Environment · Noun", speak: "환경", raw: "환경", reading: "hwangyeong", meaning: "Environment"),
                VocabItem(word: "집중력 (jipjungnyeok)", sub: "Concentration · Noun", speak: "집중력", raw: "집중력", reading: "jipjungnyeok", meaning: "Focus, concentration"),
            ]
        ),
    ]

    // Evidence: src/data/tracksData.ts LISTENING_BY_TRACK (L1033-1090) + src/views/ListeningView.tsx EXTRA_LISTENING_TRACKS (L10-67)
    public static let listeningByTrack: [TrackKey: [ListeningExercise]] = [
        .jlpt: [
            ListeningExercise(
                badge: "JLPT N3 · Track 04",
                topic: "Station Conversation",
                native: "「明日テストがあるので、今夜は寝るわけにはいかないんです。」",
                trans: "\"Because I have a test tomorrow, I can't afford to sleep tonight.\"",
                speech: "明日テストがあるので、今夜は寝るわけにはいかないんです。",
                q: "Why won't the speaker sleep tonight?",
                opts: [
                    ListeningOption(text: "A. They have a test tomorrow", ok: true),
                    ListeningOption(text: "B. They missed the last train", ok: false),
                    ListeningOption(text: "C. They are working overtime", ok: false),
                ],
                shadow: "今夜は寝るわけにはいかない。"
            ),
            ListeningExercise(
                badge: "JLPT N3 · Track 05",
                topic: "Library Announcement",
                native: "「先生のおかげで、今年の試験に無事合格することができました。」",
                trans: "\"Thanks to my teacher, I was able to safely pass this year’s exam.\"",
                speech: "先生のおかげで、今年の試験に無事合格することができました。",
                q: "Why did the speaker pass the exam?",
                opts: [
                    ListeningOption(text: "A. Thanks to their teacher’s help", ok: true),
                    ListeningOption(text: "B. They studied abroad for a year", ok: false),
                    ListeningOption(text: "C. The exam was postponed", ok: false),
                ],
                shadow: "先生のおかげで、試験に合格できました。"
            ),
            ListeningExercise(
                badge: "JLPT N3 · Track 06",
                topic: "Rainy Match",
                native: "「雨がひどいので、今日の試合は中止せざるを得ません。」",
                trans: "\"Because the rain is heavy, we have no choice but to cancel today's match.\"",
                speech: "雨がひどいので、今日の試合は中止せざるを得ません。",
                q: "What will happen to today's match?",
                opts: [
                    ListeningOption(text: "A. It has to be canceled due to heavy rain", ok: true),
                    ListeningOption(text: "B. It will move indoors at 5 PM", ok: false),
                    ListeningOption(text: "C. Only the finals will be played", ok: false),
                ],
                shadow: "雨がひどいので、試合は中止せざるを得ません。"
            ),
            ListeningExercise(
                badge: "JLPT N3 · Track 07",
                topic: "Weather Uncertainty",
                native: "「明日雨が降るかどうかわからないので、傘を持って行きます。」",
                trans: "\"Because I don't know whether it will rain tomorrow, I'll bring an umbrella.\"",
                speech: "明日雨が降るかどうかわからないので、傘を持って行きます。",
                q: "Why is the speaker bringing an umbrella?",
                opts: [
                    ListeningOption(text: "A. They aren't sure whether it will rain", ok: true),
                    ListeningOption(text: "B. Their friend asked to borrow one", ok: false),
                    ListeningOption(text: "C. The forecast confirmed heavy snow", ok: false),
                ],
                shadow: "明日雨が降るかどうかわからない。"
            ),
        ],
        .toeic: [
            ListeningExercise(
                badge: "TOEIC Part 3 · Track 12",
                topic: "Office Schedule",
                native: "\"In spite of the delay, all staff are supposed to join the 3 PM briefing.\"",
                trans: "\"Despite the delay, all staff are required to join the 3:00 PM briefing.\"",
                speech: "In spite of the delay, all staff are supposed to join the 3 PM briefing.",
                q: "When will the staff briefing take place?",
                opts: [
                    ListeningOption(text: "A. At 3:00 PM", ok: true),
                    ListeningOption(text: "B. Tomorrow morning", ok: false),
                    ListeningOption(text: "C. It was canceled", ok: false),
                ],
                shadow: "All staff are supposed to join the briefing."
            ),
            ListeningExercise(
                badge: "TOEIC Part 4 · Track 15",
                topic: "Quarterly Briefing",
                native: "\"We had better finalize the tentative itinerary before the client arrives.\"",
                trans: "\"We should strongly make sure to finalize the provisional schedule before the client gets here.\"",
                speech: "We had better finalize the tentative itinerary before the client arrives.",
                q: "What should the team finalize?",
                opts: [
                    ListeningOption(text: "A. The tentative itinerary", ok: true),
                    ListeningOption(text: "B. The cafeteria menu", ok: false),
                    ListeningOption(text: "C. The parking permits", ok: false),
                ],
                shadow: "We had better finalize the tentative itinerary."
            ),
            ListeningExercise(
                badge: "TOEIC Part 3 · Track 18",
                topic: "Server Upgrade",
                native: "\"Please back up all project files prior to the server upgrade tonight.\"",
                trans: "\"Make sure to save copies of all project files before tonight's server upgrade.\"",
                speech: "Please back up all project files prior to the server upgrade tonight.",
                q: "What should staff do before tonight's upgrade?",
                opts: [
                    ListeningOption(text: "A. Back up all project files", ok: true),
                    ListeningOption(text: "B. Order new laptops", ok: false),
                    ListeningOption(text: "C. Cancel client invoices", ok: false),
                ],
                shadow: "Please back up all project files prior to the upgrade."
            ),
            ListeningExercise(
                badge: "TOEIC Part 4 · Track 21",
                topic: "Travel Policy",
                native: "\"Employees may claim meal expenses provided that itemized receipts are attached.\"",
                trans: "\"Staff can be reimbursed for meals only if detailed receipts are included.\"",
                speech: "Employees may claim meal expenses provided that itemized receipts are attached.",
                q: "What is required to claim meal expenses?",
                opts: [
                    ListeningOption(text: "A. Attaching itemized receipts", ok: true),
                    ListeningOption(text: "B. Waiting until next quarter", ok: false),
                    ListeningOption(text: "C. Paying in cash only", ok: false),
                ],
                shadow: "Claim meal expenses provided that receipts are attached."
            ),
        ],
        .hsk: [
            ListeningExercise(
                badge: "HSK 4 · Track 08",
                topic: "Daily Weather",
                native: "「天气越来越冷了，请把窗户关上吧。」",
                trans: "\"The weather is getting colder and colder; please close the window.\"",
                speech: "天气越来越冷了，请把窗户关上吧。",
                q: "What does the speaker ask you to do?",
                opts: [
                    ListeningOption(text: "A. Close the window", ok: true),
                    ListeningOption(text: "B. Turn on the fan", ok: false),
                    ListeningOption(text: "C. Go outside for a walk", ok: false),
                ],
                shadow: "天气越来越冷了，请把窗户关上。"
            ),
            ListeningExercise(
                badge: "HSK 4 · Track 09",
                topic: "Restaurant Review",
                native: "「这家店不但便宜，而且服务态度也非常好。」",
                trans: "\"This restaurant is not only affordable, but the service attitude is also very good.\"",
                speech: "这家店不但便宜，而且服务态度也非常好。",
                q: "What does the speaker praise about the restaurant?",
                opts: [
                    ListeningOption(text: "A. Both low prices and great service", ok: true),
                    ListeningOption(text: "B. It is open 24 hours", ok: false),
                    ListeningOption(text: "C. It is right next to the airport", ok: false),
                ],
                shadow: "这家店不但便宜，而且服务很好。"
            ),
            ListeningExercise(
                badge: "HSK 4 · Track 11",
                topic: "Morning Commute",
                native: "「因为坐地铁很快，所以我们每天都坐地铁上班。」",
                trans: "\"Because taking the subway is fast, we take the subway to work every day.\"",
                speech: "因为坐地铁很快，所以我们每天都坐地铁上班。",
                q: "Why do they take the subway to work every day?",
                opts: [
                    ListeningOption(text: "A. Because the subway is fast", ok: true),
                    ListeningOption(text: "B. Because parking is free", ok: false),
                    ListeningOption(text: "C. Because the office moved away", ok: false),
                ],
                shadow: "因为坐地铁很快，所以我们每天坐地铁上班。"
            ),
            ListeningExercise(
                badge: "HSK 4 · Track 14",
                topic: "Study Advice",
                native: "「只要每天练习，你的中文就会越来越好。」",
                trans: "\"As long as you practice every day, your Chinese will get better and better.\"",
                speech: "只要每天练习，你的中文就会越来越好。",
                q: "What does the speaker say leads to better Chinese?",
                opts: [
                    ListeningOption(text: "A. Practicing every day", ok: true),
                    ListeningOption(text: "B. Studying only on weekends", ok: false),
                    ListeningOption(text: "C. Memorizing only idioms", ok: false),
                ],
                shadow: "只要每天练习，你的中文就会越来越好。"
            ),
        ],
        .topik: [
            ListeningExercise(
                badge: "TOPIK II · Track 05",
                topic: "Weekend Plan",
                native: "「비가 오는 바람에 오늘 소풍을 못 갔어요.」",
                trans: "\"Because it rained, we could not go on the picnic today.\"",
                speech: "비가 오는 바람에 오늘 소풍을 못 갔어요.",
                q: "Why could they not go on the picnic?",
                opts: [
                    ListeningOption(text: "A. Because it rained", ok: true),
                    ListeningOption(text: "B. Because the bus was full", ok: false),
                    ListeningOption(text: "C. Because they woke up late", ok: false),
                ],
                shadow: "비가 오는 바람에 소풍을 못 갔어요."
            ),
            ListeningExercise(
                badge: "TOPIK II · Track 06",
                topic: "Campus Cafe",
                native: "「이 식당은 음식이 맛있을 뿐만 아니라 가격도 싸서 학생들에게 인기가 많아요.」",
                trans: "\"This restaurant is not only delicious but also affordable, so it is popular with students.\"",
                speech: "이 식당은 음식이 맛있을 뿐만 아니라 가격도 싸서 학생들에게 인기가 많아요.",
                q: "Why is the restaurant popular with students?",
                opts: [
                    ListeningOption(text: "A. Good food and reasonable prices", ok: true),
                    ListeningOption(text: "B. Free delivery all night", ok: false),
                    ListeningOption(text: "C. Live music every Friday", ok: false),
                ],
                shadow: "음식이 맛있을 뿐만 아니라 가격도 싸요."
            ),
            ListeningExercise(
                badge: "TOPIK II · Track 08",
                topic: "Morning Routine",
                native: "「건강을 지키기 위해서 매일 아침 공원에서 운동해요.」",
                trans: "\"I exercise at the park every morning in order to stay healthy.\"",
                speech: "건강을 지키기 위해서 매일 아침 공원에서 운동해요.",
                q: "Why does the speaker exercise every morning?",
                opts: [
                    ListeningOption(text: "A. To protect their health", ok: true),
                    ListeningOption(text: "B. To meet their boss", ok: false),
                    ListeningOption(text: "C. To walk their neighbor's dog", ok: false),
                ],
                shadow: "건강을 지키기 위해서 매일 운동해요."
            ),
            ListeningExercise(
                badge: "TOPIK II · Track 10",
                topic: "Missed Call",
                native: "「숙제를 하느라고 친구의 전화를 못 받았어요.」",
                trans: "\"I couldn't answer my friend's call because I was busy doing homework.\"",
                speech: "숙제를 하느라고 친구의 전화를 못 받았어요.",
                q: "Why did the speaker miss the phone call?",
                opts: [
                    ListeningOption(text: "A. They were busy doing homework", ok: true),
                    ListeningOption(text: "B. Their phone battery died", ok: false),
                    ListeningOption(text: "C. They were on a noisy subway", ok: false),
                ],
                shadow: "숙제를 하느라고 전화를 못 받았어요."
            ),
        ],
    ]

    // Evidence: src/data/tracksData.ts INITIAL_NOTIFICATIONS (L1092-1133)
    public static let initialNotifications: [NotificationItem] = [
        NotificationItem(
            id: "n1",
            section: .today,
            sfSymbol: "rectangle.stack.fill",
            iconStyle: .primarySoft,
            title: "142 N3 Reviews Ready",
            body: "Your evening SRS queue is ready. Clear 20 items to protect your 28-day streak.",
            time: "2h ago",
            unread: true
        ),
        NotificationItem(
            id: "n2",
            section: .today,
            sfSymbol: "flame.fill",
            iconStyle: .secondary,
            title: "28-Day Streak Milestone",
            body: "Four full weeks of daily Japanese grammar practice. Keep going toward 30 days!",
            time: "6h ago",
            unread: false
        ),
        NotificationItem(
            id: "n3",
            section: .earlier,
            sfSymbol: "trophy.fill",
            iconStyle: .tertiary,
            title: "Retention Up +2.1%",
            body: "Your 30-day retention climbed to 84.5% across JLPT N3 grammar points.",
            time: "Dec 7",
            unread: false
        ),
        NotificationItem(
            id: "n4",
            section: .earlier,
            sfSymbol: "speaker.wave.2.fill",
            iconStyle: .surface2,
            title: "Native Audio Pack Updated",
            body: "Natural Voice (Keiko) recordings added for 45 new JLPT N3 example sentences.",
            time: "Dec 5",
            unread: false
        ),
    ]

    // Evidence: src/views/NotificationsView.tsx NOTIFICATION_TARGET (L5-10)
    public static let notificationTargets: [String: RouteId] = [
        "n1": .srsSession,
        "n2": .profile,
        "n3": .stats,
        "n4": .listening,
    ]

    // Evidence: src/context/AppContext.tsx INITIAL_STUDY_HISTORY (L61-92)
    public static let initialStudyHistory: [StudyHistoryEntry] = [
        StudyHistoryEntry(
            id: "hist-1",
            grammarId: "jlpt-wake",
            track: .jlpt,
            title: "～わけにはいかない",
            subtitle: "Master · SRS Reviewed",
            dateLabel: "Dec 8",
            xp: 15,
            kind: .srs
        ),
        StudyHistoryEntry(
            id: "hist-2",
            grammarId: "jlpt-zaru",
            track: .jlpt,
            title: "～ざるを得ない",
            subtitle: "SRS Stage 4 · Practiced",
            dateLabel: "Dec 7",
            xp: 15,
            kind: .srs
        ),
        StudyHistoryEntry(
            id: "hist-3",
            grammarId: "jlpt-okagede",
            track: .jlpt,
            title: "～おかげで",
            subtitle: "SRS Stage 8 · Mastered",
            dateLabel: "Dec 6",
            xp: 20,
            kind: .srs
        ),
    ]
}

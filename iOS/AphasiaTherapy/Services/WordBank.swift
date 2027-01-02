//
//  WordBank.swift
//  AphasiaTherapy
//
//  The words behind the built-in exercises.
//
//  Each word has a picture that is easy to recognise, the names people use for it,
//  and two semantic cues, as in Semantic Feature Analysis: first what kind of thing
//  it is, then what sets it apart. The second one also has to work on its own,
//  because it is used as a description ("What is it? It purrs…").
//
//  The texts are written separately for each language, not translated: other
//  synonyms, other sounds, other hints. They still need to be reviewed by a
//  speech-language therapist working in that language (see CLINICAL_REVIEW.md).
//

import Foundation

struct PracticeWord: Equatable {
    enum Group: String {
        case animal, food, vehicle, household, wearable, place, nature
    }

    /// The same in every language, so that progress has a stable key.
    let key: String
    let emoji: String
    let group: Group
    let level: Difficulty

    let text: String
    let accepted: [String]
    /// What kind of thing it is; the least revealing cue.
    let kind: String
    /// What sets it apart; also used as a description.
    let feature: String
}

/// A sentence to finish or a phrase to repeat.
struct PracticePhrase: Equatable {
    let key: String
    let level: Difficulty
    let prompt: String
    let answer: String
    let accepted: [String]
    let hints: [String]
}

enum WordBank {
    static func words(language: String) -> [PracticeWord] {
        let texts = language == "pl" ? polishWords : englishWords
        return pictures.compactMap { picture in
            guard let text = texts[picture.key] else { return nil }
            return PracticeWord(key: picture.key, emoji: picture.emoji, group: picture.group, level: picture.level,
                                text: text.name, accepted: text.accepted, kind: text.kind, feature: text.feature)
        }
    }

    static func completions(language: String) -> [PracticePhrase] {
        language == "pl" ? polishCompletions : englishCompletions
    }

    static func repetitions(language: String) -> [PracticePhrase] {
        language == "pl" ? polishRepetitions : englishRepetitions
    }

    /// Every single word that names something here, and those that only look like one,
    /// in normalized form. An answer found here that is not the right one is a
    /// different word, not a misspelling.
    static func vocabulary(language: String) -> Set<String> {
        language == "pl" ? polishVocabulary : englishVocabulary
    }

    private static let englishVocabulary = makeVocabulary(language: "en")
    private static let polishVocabulary = makeVocabulary(language: "pl")

    private static func makeVocabulary(language: String) -> Set<String> {
        let names = words(language: language).flatMap { [$0.text] + $0.accepted }
            + completions(language: language).flatMap { [$0.answer] + $0.accepted }
        return Set((names + lookalikes(language: language)).map(AnswerEvaluator.normalize).filter { !$0.contains(" ") })
    }

    /// Everyday words that are a letter or two away from an answer and mean something
    /// else: without them, "mouse" would nearly be a "house". Found by scoring the most
    /// frequent words of each language. Left out are other forms of an answer ("domu")
    /// and what is more likely to be a slip ("tree" for "three").
    static func lookalikes(language: String) -> [String] {
        (language == "pl" ? polishLookalikes : englishLookalikes).split(separator: " ").map(String.init)
    }

    private static let englishLookalikes = """
        bead bite boat boot brain breed bush cafe cage cake cane cape cash cave chain choir coal coast \
        cork cost couch crush demon dish dome drain eight feather fight fist fleet food fool form fort \
        goat grades grain graves hair heat hike hole knight leaf light load loan meat mile mill mitten \
        mouse packet parrot pike pond poppy pork racket rain right root scar sea seal shop shore shot \
        show silk snake speaker stair start sweat threat trail trailer vase wish work
        """
    private static let polishLookalikes = """
        baran chlew czapla data dołek fotka gniazda kartka kartkę klacz kocyk komik korka kostka kółka \
        kurka lata lato luty łóżka łóżkiem łyżwa mata młotkiem motel motyw nora nosa nosem nota piasek piec \
        pierś pieśń pięć pięść pis pożyczka pożyczki rogi rowek stoły story szopy tama wieprz wieś
        """

    // MARK: - Pictures

    static let pictures: [(key: String, emoji: String, group: PracticeWord.Group, level: Difficulty)] = [
        ("cat", "🐱", .animal, .beginner),
        ("bread", "🍞", .food, .beginner),
        ("house", "🏠", .place, .beginner),
        ("key", "🔑", .household, .beginner),
        ("fish", "🐟", .animal, .beginner),
        ("sun", "☀️", .nature, .beginner),
        ("dog", "🐶", .animal, .beginner),
        ("egg", "🥚", .food, .beginner),
        ("shoe", "👟", .wearable, .beginner),
        ("milk", "🥛", .food, .beginner),
        ("horse", "🐴", .animal, .beginner),
        ("cheese", "🧀", .food, .beginner),

        ("apple", "🍎", .food, .intermediate),
        ("train", "🚆", .vehicle, .intermediate),
        ("chair", "🪑", .household, .intermediate),
        ("banana", "🍌", .food, .intermediate),
        ("bicycle", "🚲", .vehicle, .intermediate),
        ("scissors", "✂️", .household, .intermediate),
        ("carrot", "🥕", .food, .intermediate),
        ("car", "🚗", .vehicle, .intermediate),
        ("umbrella", "☂️", .household, .intermediate),
        ("lemon", "🍋", .food, .intermediate),
        ("bus", "🚌", .vehicle, .intermediate),
        ("glasses", "👓", .household, .intermediate),

        ("butterfly", "🦋", .animal, .advanced),
        ("strawberry", "🍓", .food, .advanced),
        ("suitcase", "🧳", .household, .advanced),
        ("giraffe", "🦒", .animal, .advanced),
        ("pineapple", "🍍", .food, .advanced),
        ("thermometer", "🌡️", .household, .advanced),
        ("penguin", "🐧", .animal, .advanced),
        ("watermelon", "🍉", .food, .advanced),
        ("toothbrush", "🪥", .household, .advanced),
        ("octopus", "🐙", .animal, .advanced),
        ("grapes", "🍇", .food, .advanced),
        ("calendar", "📅", .household, .advanced)
    ]

    private typealias WordText = (name: String, accepted: [String], kind: String, feature: String)

    // MARK: - English

    private static let englishWords: [String: WordText] = [
        "cat": ("cat", ["kitten", "kitty"], "It is a pet.", "It purrs and chases mice."),
        "dog": ("dog", ["puppy"], "It is a pet.", "It barks and likes to go for walks."),
        "fish": ("fish", [], "It is an animal.", "It swims and lives in water."),
        "horse": ("horse", ["pony"], "It is a farm animal.", "You can ride it in a saddle."),
        "bread": ("bread", ["loaf", "loaf of bread"], "It is food.", "You slice it to make a sandwich."),
        "cheese": ("cheese", [], "It is food.", "It is often yellow and can have holes."),
        "egg": ("egg", [], "It is food.", "A hen lays it. It has a shell."),
        "milk": ("milk", ["glass of milk"], "It is a drink.", "It is white and comes from a cow."),
        "key": ("key", [], "It is small and made of metal.", "You open a door with it."),
        "shoe": ("shoe", ["shoes", "sneaker", "sneakers", "trainer", "trainers"], "You wear it.", "It goes on your foot, over a sock."),
        "house": ("house", ["home"], "It is a building.", "A family lives in it."),
        "sun": ("sun", ["sunshine"], "You see it in the sky.", "It shines by day and keeps us warm."),

        "apple": ("apple", [], "It is a fruit.", "It is round, crunchy and often red."),
        "banana": ("banana", [], "It is a fruit.", "It is long and yellow. You peel it."),
        "carrot": ("carrot", [], "It is a vegetable.", "It is orange and rabbits like it."),
        "lemon": ("lemon", [], "It is a fruit.", "It is yellow and very sour."),
        "train": ("train", [], "It is a vehicle.", "It runs on rails and stops at stations."),
        "bicycle": ("bicycle", ["bike", "cycle"], "It is a vehicle.", "It has two wheels and pedals."),
        "car": ("car", ["automobile"], "It is a vehicle.", "You drive it and park it in a garage."),
        "bus": ("bus", ["coach"], "It is a vehicle.", "It carries many passengers through the city."),
        "scissors": ("scissors", ["pair of scissors"], "It is a tool.", "You cut paper with them."),
        "glasses": ("glasses", ["eyeglasses", "spectacles"], "You wear them.", "They help you see better."),
        "chair": ("chair", ["seat"], "It is a piece of furniture.", "You sit on it at the table."),
        "umbrella": ("umbrella", [], "You carry it in your hand.", "It keeps you dry in the rain."),

        "butterfly": ("butterfly", [], "It is an insect.", "It has colorful wings. It used to be a caterpillar."),
        "giraffe": ("giraffe", [], "It is an animal from Africa.", "It has a very long neck."),
        "penguin": ("penguin", [], "It is a bird.", "It cannot fly, but it swims well. It lives on the ice."),
        "octopus": ("octopus", [], "It lives in the sea.", "It has eight arms."),
        "strawberry": ("strawberry", [], "It is a fruit.", "It is small and red, with tiny seeds on the outside."),
        "pineapple": ("pineapple", [], "It is a fruit.", "It has a spiky skin and a crown of leaves."),
        "watermelon": ("watermelon", ["melon"], "It is a fruit.", "It is big and green outside, red and juicy inside."),
        "grapes": ("grapes", ["bunch of grapes"], "They are fruit.", "They grow in bunches. Dried, they are raisins."),
        "toothbrush": ("toothbrush", ["brush"], "You keep it in the bathroom.", "You clean your teeth with it."),
        "suitcase": ("suitcase", ["case", "luggage", "baggage"], "You use it when you travel.", "You pack your clothes in it."),
        "thermometer": ("thermometer", [], "It is a measuring tool.", "It shows if you have a fever."),
        "calendar": ("calendar", [], "It often hangs on the wall.", "It shows the days and the months.")
    ]

    private static let englishCompletions: [PracticePhrase] = [
        PracticePhrase(key: "night", level: .beginner, prompt: "Day and ___.", answer: "night", accepted: [],
                       hints: ["It is a time.", "It is dark then, and we sleep."]),
        PracticePhrase(key: "fork", level: .beginner, prompt: "Knife and ___.", answer: "fork", accepted: [],
                       hints: ["You eat with it.", "It has points to pick up food."]),
        PracticePhrase(key: "pepper", level: .beginner, prompt: "Salt and ___.", answer: "pepper", accepted: ["vinegar"],
                       hints: ["It is a spice.", "It is black and a little hot."]),
        PracticePhrase(key: "father", level: .beginner, prompt: "Mom and ___.", answer: "dad", accepted: ["father", "daddy"],
                       hints: ["It is someone in the family.", "It is the other parent."]),
        PracticePhrase(key: "three", level: .beginner, prompt: "One, two, ___.", answer: "three", accepted: ["3", "123"],
                       hints: ["It is a number.", "It is one more than two."]),
        PracticePhrase(key: "thread", level: .beginner, prompt: "Needle and ___.", answer: "thread", accepted: [],
                       hints: ["You use it for sewing.", "It goes through the eye of the needle."]),

        PracticePhrase(key: "spoon", level: .intermediate, prompt: "We eat soup with a ___.", answer: "spoon", accepted: [],
                       hints: ["It lies next to the plate.", "It is rounded, to hold liquid."]),
        PracticePhrase(key: "knife", level: .intermediate, prompt: "We cut bread with a ___.", answer: "knife", accepted: [],
                       hints: ["You find it in the kitchen.", "It is sharp."]),
        PracticePhrase(key: "stars", level: .intermediate, prompt: "At night you can see the moon and the ___.", answer: "stars",
                       accepted: ["star"], hints: ["They are very far away.", "They twinkle. There are very many."]),
        PracticePhrase(key: "pen", level: .intermediate, prompt: "I write a letter with a ___.", answer: "pen",
                       accepted: ["pencil", "ballpoint"], hints: ["You hold it in your hand.", "It has ink inside."]),
        PracticePhrase(key: "feet", level: .intermediate, prompt: "We wear shoes on our ___.", answer: "feet",
                       accepted: ["foot"], hints: ["They are a part of the body.", "They have toes and heels."]),
        PracticePhrase(key: "coat", level: .intermediate, prompt: "When it is cold, I put on a warm ___.", answer: "coat",
                       accepted: ["jacket", "sweater", "jumper", "hat", "scarf"], hints: ["You wear it.", "It has sleeves and buttons."])
    ]

    private static let englishRepetitions: [PracticePhrase] = [
        repetition("yes", .beginner, "Yes."),
        repetition("no", .beginner, "No."),
        repetition("water", .beginner, "Water."),
        repetition("please", .beginner, "Please."),
        repetition("thanks", .beginner, "Thank you."),
        repetition("help", .beginner, "Help!"),

        repetition("morning", .intermediate, "Good morning."),
        repetition("bye", .intermediate, "See you later."),
        repetition("howareyou", .intermediate, "How are you?"),
        repetition("thirsty", .intermediate, "I am thirsty.", ["I'm thirsty."]),
        repetition("headache", .intermediate, "My head hurts."),
        repetition("tea", .intermediate, "A cup of tea."),

        repetition("glass", .advanced, "I would like a glass of water.", ["I'd like a glass of water."]),
        repetition("call", .advanced, "Please call my family."),
        repetition("bathroom", .advanced, "Where is the bathroom?", ["Where's the bathroom?"]),
        repetition("gohome", .advanced, "I want to go home now."),
        repetition("slowly", .advanced, "Please speak more slowly."),
        repetition("weather", .advanced, "The weather is nice today.", ["The weather's nice today."])
    ]

    // MARK: - Polish

    private static let polishWords: [String: WordText] = [
        "cat": ("kot", ["kotek", "kotka", "kocur", "kicia"], "To zwierzę domowe.", "Mruczy i łapie myszy."),
        "dog": ("pies", ["piesek", "szczeniak"], "To zwierzę domowe.", "Szczeka i lubi spacery."),
        "fish": ("ryba", ["rybka"], "To zwierzę.", "Pływa i żyje w wodzie."),
        "horse": ("koń", ["konik", "kucyk"], "To zwierzę z gospodarstwa.", "Można na nim jeździć w siodle."),
        "bread": ("chleb", ["chlebek", "bochenek", "bochenek chleba", "kromka chleba"], "To jedzenie.", "Kroi się go na kromki i smaruje masłem."),
        "cheese": ("ser", ["serek", "żółty ser", "kawałek sera"], "To jedzenie.", "Jest żółty i czasem ma dziury."),
        "egg": ("jajko", ["jajo"], "To jedzenie.", "Znosi je kura. Ma skorupkę."),
        "milk": ("mleko", ["szklanka mleka", "kubek mleka"], "To napój.", "Jest białe i daje je krowa."),
        "key": ("klucz", ["kluczyk"], "To mały przedmiot z metalu.", "Otwiera się nim drzwi."),
        "shoe": ("but", ["buty", "para butów", "bucik", "adidas", "adidasy", "trampek", "trampki"], "To się nosi.", "Zakłada się go na stopę."),
        "house": ("dom", ["domek"], "To budynek.", "Mieszka w nim rodzina."),
        "sun": ("słońce", ["słoneczko", "słonko"], "Widać je na niebie.", "Świeci w dzień i nas ogrzewa."),

        "apple": ("jabłko", ["jabłuszko"], "To owoc.", "Jest okrągłe, chrupiące i często czerwone."),
        "banana": ("banan", [], "To owoc.", "Jest długi i żółty. Trzeba go obrać ze skórki."),
        "carrot": ("marchewka", ["marchew"], "To warzywo.", "Jest pomarańczowa i lubią ją króliki."),
        "lemon": ("cytryna", ["cytrynka"], "To owoc.", "Jest żółta i bardzo kwaśna."),
        "train": ("pociąg", ["lokomotywa"], "To pojazd.", "Jedzie po torach i zatrzymuje się na stacjach."),
        "bicycle": ("rower", ["rowerek"], "To pojazd.", "Ma dwa koła i pedały."),
        "car": ("samochód", ["auto", "samochodzik"], "To pojazd.", "Prowadzi się go i parkuje w garażu."),
        "bus": ("autobus", ["autokar"], "To pojazd.", "Wozi wielu pasażerów po mieście."),
        "scissors": ("nożyczki", ["nożyce"], "To narzędzie.", "Tnie się nimi papier."),
        "glasses": ("okulary", [], "To się nosi.", "Pomagają lepiej widzieć."),
        "chair": ("krzesło", ["krzesełko"], "To mebel.", "Siada się na nim przy stole."),
        "umbrella": ("parasol", ["parasolka"], "Nosi się go w ręku.", "Chroni przed deszczem."),

        "butterfly": ("motyl", ["motylek"], "To owad.", "Ma kolorowe skrzydła. Wcześniej był gąsienicą."),
        "giraffe": ("żyrafa", [], "To zwierzę z Afryki.", "Ma bardzo długą szyję."),
        "penguin": ("pingwin", [], "To ptak.", "Nie lata, ale świetnie pływa. Żyje na lodzie."),
        "octopus": ("ośmiornica", [], "Żyje w morzu.", "Ma osiem ramion."),
        "strawberry": ("truskawka", [], "To owoc.", "Jest mała i czerwona, z drobnymi pestkami na wierzchu."),
        "pineapple": ("ananas", [], "To owoc.", "Ma kolczastą skórkę i pióropusz z liści."),
        "watermelon": ("arbuz", [], "To owoc.", "Jest duży, z wierzchu zielony, a w środku czerwony i soczysty."),
        "grapes": ("winogrona", ["winogrono", "kiść winogron"], "To owoce.", "Rosną w kiściach. Suszone to rodzynki."),
        "toothbrush": ("szczoteczka", ["szczotka", "szczoteczka do zębów"], "Leży w łazience.", "Czyści się nią zęby."),
        "suitcase": ("walizka", ["bagaż"], "Przydaje się w podróży.", "Pakuje się do niej ubrania."),
        "thermometer": ("termometr", [], "To przyrząd.", "Pokazuje, czy masz gorączkę."),
        "calendar": ("kalendarz", [], "Często wisi na ścianie.", "Pokazuje dni i miesiące.")
    ]

    private static let polishCompletions: [PracticePhrase] = [
        PracticePhrase(key: "night", level: .beginner, prompt: "Dzień i ___.", answer: "noc", accepted: [],
                       hints: ["To pora doby.", "Jest wtedy ciemno i śpimy."]),
        PracticePhrase(key: "fork", level: .beginner, prompt: "Nóż i ___.", answer: "widelec", accepted: [],
                       hints: ["To sztuciec.", "Nabija się na niego jedzenie."]),
        PracticePhrase(key: "pepper", level: .beginner, prompt: "Sól i ___.", answer: "pieprz", accepted: [],
                       hints: ["To przyprawa.", "Jest czarny i ostry."]),
        PracticePhrase(key: "father", level: .beginner, prompt: "Mama i ___.", answer: "tata", accepted: ["ojciec", "tato", "tatuś"],
                       hints: ["To ktoś z rodziny.", "To drugi rodzic."]),
        PracticePhrase(key: "three", level: .beginner, prompt: "Raz, dwa, ___.", answer: "trzy", accepted: ["3", "123"],
                       hints: ["To liczba.", "Jest o jeden większa niż dwa."]),
        PracticePhrase(key: "thread", level: .beginner, prompt: "Igła i ___.", answer: "nitka", accepted: ["nić", "nici"],
                       hints: ["Służy do szycia.", "Nawleka się ją na igłę."]),

        PracticePhrase(key: "spoon", level: .intermediate, prompt: "Zupę jemy ___.", answer: "łyżką", accepted: ["łyżka"],
                       hints: ["To sztuciec.", "Nabiera się nią płyny."]),
        PracticePhrase(key: "knife", level: .intermediate, prompt: "Chleb kroimy ___.", answer: "nożem", accepted: ["nóż"],
                       hints: ["Leży w kuchni.", "Jest ostry."]),
        PracticePhrase(key: "stars", level: .intermediate, prompt: "W nocy na niebie widać księżyc i ___.", answer: "gwiazdy",
                       accepted: ["gwiazda"], hints: ["Są bardzo daleko.", "Migoczą. Jest ich bardzo dużo."]),
        PracticePhrase(key: "pen", level: .intermediate, prompt: "List piszę ___.", answer: "długopisem",
                       accepted: ["długopis", "piórem", "pióro", "ołówkiem", "ołówek"],
                       hints: ["To przybór do pisania.", "Ma w środku wkład z tuszem."]),
        PracticePhrase(key: "feet", level: .intermediate, prompt: "Buty zakładamy na ___.", answer: "stopy",
                       accepted: ["stopa", "nogi", "noga"], hints: ["To część ciała.", "Mają palce i pięty."]),
        PracticePhrase(key: "coat", level: .intermediate, prompt: "Kiedy jest zimno, zakładam ciepłą ___.", answer: "kurtkę",
                       accepted: ["kurtka", "czapkę", "czapka", "bluzę", "bluza", "bluzkę", "kamizelkę", "chustę"], hints: ["To ubranie.", "Ma rękawy i zamek."])
    ]

    private static let polishRepetitions: [PracticePhrase] = [
        repetition("yes", .beginner, "Tak."),
        repetition("no", .beginner, "Nie."),
        repetition("water", .beginner, "Woda."),
        repetition("please", .beginner, "Proszę."),
        repetition("thanks", .beginner, "Dziękuję."),
        repetition("help", .beginner, "Pomocy!"),

        repetition("morning", .intermediate, "Dzień dobry."),
        repetition("bye", .intermediate, "Do widzenia."),
        repetition("howareyou", .intermediate, "Jak się masz?"),
        repetition("thirsty", .intermediate, "Chce mi się pić."),
        repetition("headache", .intermediate, "Boli mnie głowa."),
        repetition("tea", .intermediate, "Kubek herbaty."),

        repetition("glass", .advanced, "Poproszę szklankę wody."),
        repetition("call", .advanced, "Zadzwoń do mojej rodziny."),
        repetition("bathroom", .advanced, "Gdzie jest łazienka?"),
        repetition("gohome", .advanced, "Chcę już iść do domu."),
        repetition("slowly", .advanced, "Proszę mówić wolniej."),
        repetition("weather", .advanced, "Dziś jest ładna pogoda.")
    ]

    private static func repetition(
        _ key: String, _ level: Difficulty, _ phrase: String, _ accepted: [String] = []
    ) -> PracticePhrase {
        PracticePhrase(key: key, level: level, prompt: phrase, answer: phrase, accepted: accepted, hints: [])
    }
}

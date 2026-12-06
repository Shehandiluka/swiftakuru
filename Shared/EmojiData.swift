import Foundation

enum EmojiData {
    static let categories: [(icon: String, name: String, emojis: [String])] = [
        ("😀", "Smileys", split("😀😃😄😁😆😅😂🤣🥲☺️😊😇🙂🙃😉😌😍🥰😘😗😙😚😋😛😝😜🤪🤨🧐🤓😎🥸🤩🥳😏😒😞😔😟😕🙁☹️😣😖😫😩🥺😢😭😤😠😡🤬🤯😳🥵🥶😱😨😰😥😓🤗🤔🫣🤭🫢🤫🤥😶😐😑😬🙄😯😦😧😮😲🥱😴🤤😪😵🤐🥴🤢🤮🤧😷🤒🤕🤑🤠😈👿👹👺🤡💩👻💀☠️👽🤖🎃😺😸😹😻😼😽🙀😿😾")),
        ("👋", "People", split("👋🤚🖐️✋🖖👌🤌🤏✌️🤞🫰🤟🤘🤙👈👉👆🖕👇☝️🫵👍👎✊👊🤛🤜👏🙌🫶👐🤲🤝🙏✍️💅🤳💪🦾👂👃🧠👀👁️👅👄💋👶🧒👦👧🧑👱👨🧔👩🧓👴👵🙍🙎🙅🙆💁🙋🧏🙇🤦🤷👮🕵️💂👷🤴👸👳👲🧕🤵👰🤰🤱👼🎅🤶🦸🦹🧙🧚🧛🧜🧝🧞🧟💆💇🚶🧍🧎🏃💃🕺👯🧖🧗🏇⛷️🏂🏌️🏄🚣🏊⛹️🏋️🚴🚵🤸🤼🤽🤾🤹🧘🛀🛌👭👫👬💏💑👪")),
        ("❤️", "Hearts", split("❤️🧡💛💚💙💜🖤🤍🤎💔❤️‍🔥❤️‍🩹❣️💕💞💓💗💖💘💝💟☮️✝️☪️🕉️☸️✡️🔯🕎☯️☦️🛐⛎♈♉♊♋♌♍♎♏♐♑♒♓🆔⚛️✅☑️✔️❌❎➕➖➗✖️💯💢💥💫💦💨🕳️💬👁️‍🗨️🗨️🗯️💭💤")),
        ("🐶", "Animals", split("🐶🐱🐭🐹🐰🦊🐻🐼🐻‍❄️🐨🐯🦁🐮🐷🐽🐸🐵🙈🙉🙊🐒🐔🐧🐦🐤🐣🐥🦆🦅🦉🦇🐺🐗🐴🦄🐝🪱🐛🦋🐌🐞🐜🪰🪲🦟🦗🕷️🦂🐢🐍🦎🦖🦕🐙🦑🦐🦞🦀🐡🐠🐟🐬🐳🐋🦈🐊🐅🐆🦓🦍🦧🦣🐘🦛🦏🐪🐫🦒🦘🦬🐃🐂🐄🐎🐖🐏🐑🦙🐐🦌🐕🐩🦮🐈🐓🦃🦤🦚🦜🦢🦩🕊️🐇🦝🦨🦡🦫🦦🦥🐁🐀🐿️🦔🌵🎄🌲🌳🌴🌱🌿☘️🍀🎍🎋🍃🍂🍁🍄🌾💐🌷🌹🥀🌺🌸🌼🌻🌞🌝🌛🌜🌚🌕🌙🌎⭐🌟✨⚡🔥🌈☀️⛅☁️🌧️⛈️❄️☃️🌊")),
        ("🍔", "Food", split("🍏🍎🍐🍊🍋🍌🍉🍇🍓🫐🍈🍒🍑🥭🍍🥥🥝🍅🍆🥑🥦🥬🥒🌶️🫑🌽🥕🧄🧅🥔🍠🥐🥯🍞🥖🥨🧀🥚🍳🧈🥞🧇🥓🥩🍗🍖🌭🍔🍟🍕🥪🥙🧆🌮🌯🥗🥘🥫🍝🍜🍲🍛🍣🍱🥟🍤🍙🍚🍘🍥🥠🥮🍢🍡🍧🍨🍦🥧🧁🍰🎂🍮🍭🍬🍫🍿🍩🍪🌰🥜🍯🥛🍼☕🫖🍵🧃🥤🧋🍶🍺🍻🥂🍷🥃🍸🍹🧉🍾🧊🥄🍴🍽️")),
        ("⚽", "Activity", split("⚽🏀🏈⚾🥎🎾🏐🏉🥏🎱🪀🏓🏸🏒🏑🥍🏏🪃🥅⛳🪁🏹🎣🤿🥊🥋🎽🛹🛼🛷⛸️🥌🎿🏆🥇🥈🥉🏅🎖️🏵️🎗️🎫🎟️🎪🎭🎨🎬🎤🎧🎼🎹🥁🎷🎺🎸🪕🎻🎲♟️🎯🎳🎮🎰🧩🎁🎈🎉🎊🎀🪔🎆🎇🧨")),
        ("🚗", "Travel", split("🚗🚕🚙🚌🚎🏎️🚓🚑🚒🚐🛻🚚🚛🚜🛵🏍️🛺🚲🛴🚨🚔🚍🚘🚖🚡🚠🚟🚃🚋🚞🚝🚄🚅🚈🚂🚆🚇🚊🚉✈️🛫🛬🛩️💺🛰️🚀🛸🚁🛶⛵🚤🛥️🛳️⛴️🚢⚓⛽🚧🚦🚥🗺️🗿🗽🗼🏰🏯🏟️🎡🎢🎠⛲⛱️🏖️🏝️🏜️🌋⛰️🏔️🗻🏕️⛺🏠🏡🏘️🏚️🏗️🏭🏢🏬🏣🏤🏥🏦🏨🏪🏫🏩💒🏛️⛪🕌🕍🛕🕋⛩️🌅🌄🌠🎇🌇🌆🏙️🌃🌌🌉🌁")),
        ("💡", "Objects", split("⌚📱📲💻⌨️🖥️🖨️🖱️💽💾💿📀📼📷📸📹🎥📞☎️📟📠📺📻🎙️⏰⏳⌛📡🔋🔌💡🔦🕯️🧯💸💵💴💶💷🪙💰💳💎⚖️🧰🔧🔨⚒️🛠️⛏️🔩⚙️🧱⛓️🧲🔫💣🧨🪓🔪🗡️⚔️🛡️🚬⚰️🔮📿🧿💈⚗️🔭🔬🩹🩺💊💉🩸🧬🦠🧫🧪🌡️🧹🧺🧻🚽🚰🚿🛁🧼🪥🪒🧽🧴🛎️🔑🗝️🚪🪑🛋️🛏️🧸🖼️🛍️🛒🎁📦📫📮📝📁📂📅📆📇📈📉📊📋📌📍📎🖇️📏📐✂️🗃️🗄️🗑️🔒🔓🔐🔏🖊️🖋️✒️📖📚📕📗📘📙📓📔📒📃📄📰🔖🏷️")),
        ("🇱🇰", "Flags", split("🇱🇰🇮🇳🇮🇱🇦🇪🇸🇦🇶🇦🇰🇼🇴🇲🇯🇵🇰🇷🇨🇳🇸🇬🇲🇾🇹🇭🇦🇺🇳🇿🇬🇧🇺🇸🇨🇦🇩🇪🇫🇷🇮🇹🇪🇸🇷🇺🇧🇷🇿🇦🇲🇻🇧🇩🇳🇵🇵🇰🏳️🏴🏁🚩🏳️‍🌈")),
    ]

    static func split(_ s: String) -> [String] { s.map { String($0) } }

    /// keyword → emojis (English + Singlish + Sinhala)
    static let keywords: [String: [String]] = [
        "love": ["❤️", "😍", "🥰", "💕"], "adare": ["❤️", "🥰", "💕"], "adarei": ["❤️", "🥰", "😘"], "ආදරෙයි": ["❤️", "🥰", "😘"], "ආදරය": ["❤️", "💕"],
        "haha": ["😂", "🤣", "😆"], "hahaha": ["😂", "🤣"], "lol": ["😂", "🤣"], "hinaa": ["😂", "😄"], "හිනා": ["😂", "😄"],
        "happy": ["😊", "😄", "🥳"], "sathutu": ["😊", "🥳"], "සතුටුයි": ["😊", "🥳"], "sad": ["😢", "😞", "💔"], "dukai": ["😢", "😞"], "දුකයි": ["😢", "😞"],
        "thanks": ["🙏", "😊"], "thank": ["🙏"], "sthuthi": ["🙏", "😊"], "ස්තුතියි": ["🙏", "😊"], "ok": ["👍", "👌"], "hari": ["👍", "👌"], "හරි": ["👍", "👌"],
        "good": ["👍", "👌", "😊"], "hodai": ["👍", "😊"], "හොඳයි": ["👍", "😊"], "wow": ["😮", "🤩"], "nice": ["👌", "😍"], "lassana": ["😍", "✨"], "ලස්සන": ["😍", "✨"],
        "birthday": ["🎂", "🎉", "🥳", "🎁"], "upandina": ["🎂", "🎉", "🥳"], "උපන්දිනය": ["🎂", "🎉", "🥳"], "party": ["🥳", "🎉"], "congrats": ["🎉", "👏"], "subha": ["🎉", "🙏"], "සුභ": ["🎉", "🙏"],
        "morning": ["☀️", "🌅"], "night": ["🌙", "😴"], "sleep": ["😴", "🛌"], "nidi": ["😴"], "food": ["🍛", "😋"], "kaema": ["🍛", "😋"], "කෑම": ["🍛", "😋"], "bath": ["🍚", "🍛"], "බත්": ["🍚", "🍛"],
        "tea": ["☕", "🫖"], "thee": ["☕"], "තේ": ["☕"], "coffee": ["☕"], "rain": ["🌧️", "☔"], "wessa": ["🌧️", "☔"], "වැස්ස": ["🌧️", "☔"], "sun": ["☀️"],
        "money": ["💰", "💵"], "salli": ["💰", "💵"], "සල්ලි": ["💰", "💵"], "car": ["🚗"], "bus": ["🚌"], "home": ["🏠"], "gedhara": ["🏠"], "ගෙදර": ["🏠"],
        "work": ["💼", "💻"], "phone": ["📱"], "call": ["📞"], "cool": ["😎"], "angry": ["😡", "😤"], "tharaha": ["😡"], "kiss": ["😘", "💋"], "hug": ["🤗"],
        "cry": ["😭"], "fire": ["🔥"], "yes": ["👍", "✅"], "ow": ["👍", "✅"], "ඔව්": ["👍", "✅"], "no": ["👎", "❌"], "naha": ["❌"], "නැහැ": ["❌"],
        "lanka": ["🇱🇰"], "srilanka": ["🇱🇰"], "ලංකාව": ["🇱🇰"], "cricket": ["🏏"], "music": ["🎵", "🎶"], "sindhu": ["🎵"], "pray": ["🙏"], "pin": ["🙏", "☸️"], "sadhu": ["🙏", "☸️"], "සාදු": ["🙏", "☸️"],
        "sorry": ["🙏", "😔"], "samaawenna": ["🙏", "😔"], "සමාවෙන්න": ["🙏", "😔"], "hello": ["👋"], "hi": ["👋"], "ayubowan": ["🙏"], "ආයුබෝවන්": ["🙏"], "bye": ["👋"],
    ]

    static func suggestions(for word: String) -> [String] {
        let w = word.lowercased().trimmingCharacters(in: .punctuationCharacters)
        return keywords[w] ?? []
    }

    static func search(_ q: String) -> [String] {
        let terms = q.lowercased().split(separator: " ").map(String.init).filter { !$0.isEmpty }
        guard let first = terms.first else { return [] }
        var out: [String] = []
        // Sinhala / Singlish / short keywords first
        if terms.count == 1 { for (k, v) in keywords where k.hasPrefix(first) { for e in v where !out.contains(e) { out.append(e) } } }
        // then every emoji whose English name has a word starting with each term ("red hea" → ❤️)
        for e in allEmojis where !out.contains(e) {
            guard let words = nameWords[e] else { continue }
            if terms.allSatisfy({ t in words.contains { $0.hasPrefix(t) } }) { out.append(e) }
            if out.count >= 80 { break }
        }
        return out
    }

    static let allEmojis: [String] = categories.flatMap { $0.emojis }
    private static let nameWords: [String: [String]] = EmojiNames.all.mapValues { $0.split(separator: " ").map(String.init) }
}

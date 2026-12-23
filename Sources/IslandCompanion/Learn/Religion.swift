import Foundation

/// Islamic content is never written by AI: it comes with the app from a published text, or from a person who names the source.
/// Words can't catch everything, so the prompt and the assistants' instructions say the same.
enum Religion {
    /// Enough to recognise a topic's short name.
    private static let topics = words("""
        islam islamic muslim religion religious deen quran koran surah ayah hadith hadiths sunnah fiqh tafsir seerah sirah aqeedah aqidah tawhid tajweed dua duas dhikr zikr adhkar azkar fatwa \
        sharia shariah prophet prophets sahaba ramadan salah hajj umrah zakat \
        إسلام إسلامي إسلامية إسلاميات مسلم مسلمون مسلمين دين ديني دينية قرآن سورة آية آيات حديث أحاديث سنة فقه تفسير سيرة عقيدة توحيد تجويد دعاء أدعية ذكر أذكار فتوى فتاوى شريعة نبي أنبياء رسول صحابة رمضان \
        صلاة حج عمرة زكاة
        """)
    /// Words that also mark a longer text; the others have everyday meanings.
    private static let texts = words("""
        allah islam islamic muslim muslims quran koran surah hadith hadiths sunnah fiqh tafsir sharia shariah fatwa ramadan الله إسلام إسلامي إسلامية قرآن مسلمون مسلمين فتوى رمضان
        """)

    static func covers(topic name: String) -> Bool { !words(name).isDisjoint(with: topics) }
    static func isMentioned(in text: String) -> Bool { !words(text).isDisjoint(with: texts) }

    /// Without vowel marks, and Arabic words also without a leading "and", "with", "for" or "the".
    private static func words(_ text: String) -> Set<String> {
        let letters = text.lowercased().decomposedStringWithCanonicalMapping.unicodeScalars.filter { $0.properties.generalCategory != .nonspacingMark }
        let plain = String(String.UnicodeScalarView(letters)).replacing(/['’ʼ]/, with: "")
        let words = plain.split { !$0.isLetter }.map(String.init)
        return Set(words + words.compactMap { word in word.firstMatch(of: /^[وفبكل]?(?:ال|لل)(.{2,})$/).map { String($0.1) } })
    }
}

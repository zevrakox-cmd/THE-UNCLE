# Pakistani Urdu Dialogue and TTS Research for THE UNCLE

Scope: how everyday spoken Pakistani Urdu (Karachi and Lahore middle-class family speech, 2020s) differs from Indian Hindi/Hindustani, Indian-Muslim Urdu, and formal/PTV-news Urdu; which words to use and avoid; how natural religious vocabulary is; writing rules for humanized horror lines; and which TTS engines and scripts can actually produce Pakistani-sounding Urdu.

Evidence key: **[S]** = backed by a source listed in the Sources section. **[K]** = common knowledge from the researcher's own knowledge, not confirmed by a fetched source. Every [K] item needs a native Karachi or Lahore speaker to confirm before it goes into a line.

Confidence summary: the TTS model facts are well sourced (official docs and model cards). The Karachi colloquial vocabulary is weakly sourced. Searches turned up almost no systematic study of Karachi slang, so the word lists are mostly [K] and should be treated as a checklist for the native reviewer, not as settled fact.

---

## 1. How spoken Pakistani Urdu differs

### 1a. Versus Hindi / Indian Hindustani

- The core is shared. Linguists treat Urdu and Hindi as two standardized forms of one spoken language, Hindustani. The Wikipedia Hindustani vocabulary article says the two "share a common vocabulary, especially on the colloquial level" and become "mutually intelligible and often difficult to tell apart" in informal speech [S: https://en.wikipedia.org/wiki/Hindustani_vocabulary].
- The split is in the vocabulary of formal and elevated registers. Hindi reaches for Sanskrit-derived words (pratham, prashn, samay, dhanyavaad), and Urdu reaches for Persian and Arabic words (avval, sawal, waqt, shukriya) [S: Hindustani vocabulary; https://ling-app.com/blog/urdu-versus-hindi/].
- Pakistani spoken Urdu has its own colloquial layer on top of the shared base. It absorbs Punjabi, Sindhi, and Pashto words and uses English borrowings heavily. New World Encyclopedia says Pakistani Urdu "has acquired a particularly Pakistani flavor" by absorbing indigenous words and proverbs [S: https://www.newworldencyclopedia.org/entry/Urdu]. A 2026 Friday Times piece argues that English words are displacing Urdu words in everyday talk and TV [S: https://thefridaytimes.com/23-Feb-2026/billboards-talk-shows-english-words-erase-urdu-vocabulary].
- Practical result: the same sentence can be Hindi or Pakistani depending on about 10 to 15 words (greetings, thanks, "question", "time", "help", "sorry", "money", "father/mother", the police terms, and a few particles) plus the sound of the speaker. Most of the damage in the current game is in those words and in greetings.

### 1b. Versus Indian-Muslim Urdu (Lucknowi, Hyderabadi, Delhi-Muslim)

- Indian-Muslim speech tends toward heavier Persian/Arabic vocabulary, courtly forms (tashreef laaiye, aadaab, khaadim), and more elaborate politeness. Pakistani urban speech is more casual and more English-mixed.
- Greetings differ. Indian-Muslim speech often uses "Aadaab" in a courtly way. Pakistani families use "Assalam-o-Alaikum" and "Walaikum Assalam" as the default, and "Adaab" mostly for elders [K].
- Pakistani speech is more likely to use "Abbu", "Ammi", "Bhai jaan", and "Chachu" as family terms, and "Sahab" (not "Saheb") in address [K].
- Lucknowi grammar (for example "aap" forms with heavy honorifics, "hazrat") would sound theatrical in a modern Karachi family. Avoid it.

### 1c. Versus formal / PTV-news Urdu

- News and official Urdu uses long Arabic/Persian compounds and passive verbs: "tafseelaat", "ittela", "maamlaat", "muta'alliq", "bayaan", "sarkari zaraye se". Ordinary families never say these in conversation.
- Everyday speech uses short verbs, drops "hai/hain" at the end of questions, and mixes English nouns ("phone", "signal", "case", "report", "police station"). A PTV-style line "Ye mamla tehqeeqaat ke baad waazeh ho jaye ga" would sound like a TV announcer in a horror scene. The natural version is "Ye case ki investigation ke baad pata chalega."
- Formal news also avoids contractions and fillers, which is exactly what humanized dialogue needs.

### 1d. Greetings, thanks, apologies: concrete word list

| Situation | Pakistani everyday | Notes |
|---|---|---|
| Hello (default) | Assalam-o-Alaikum | Reply: Walaikum Assalam [S/K] |
| Hello (casual) | Salam, Hi, Hello | "Salam" among friends/cousins [K] |
| Hello (to elder) | Assalam-o-Alaikum uncle/chachu, Adaab | "Adaab" mostly older generation [K] |
| Goodbye | Allah Hafiz (now dominant), Khuda Hafiz (older, secular) | Paracha's 2020 Dawn column says "Allah hafiz" largely displaced "Khuda hafiz" over the previous decade, used by clerics, models and anchors alike [S: https://globeistan.com/?p=86117] |
| Thank you | Shukriya, Thanks, Thank you | "Shukriya" is the standard Pakistani form [S: search summary: https://www.calendar-uk.co.uk/frequently-asked-questions/what-is-thank-you-in-pakistan] |
| Thank you (warmer) | Bohat shukriya, Shukriya beta | [K] |
| Please | Meherbani karke, Please, Zara | "Kripya" reads as a government notice [K] |
| Sorry (mild) | Sorry, Maaf kijiye | English "sorry" is everyday [K] |
| Sorry (strong) | Maaf kar dijiye, Maafi chahta hoon | "Maafi" is the spoken form [K] |
| You're welcome | Koi baat nahi, Koi masla nahi | [K] |

---

## 2. Concrete word lists

### 2a. Family terms

- **Chachu** (affectionate for father's younger brother) is used in Pakistani Punjabi-influenced and Urdu-speaking families. Formal form: **Chacha**. Pakistani Urdu also uses **Chacha jaan** for affection [K].
- **Mamu** (mother's brother), **Phupho** (father's sister), **Khala** (mother's sister) [K].
- **Abbu** / **Abba** (father), **Ammi** (mother). Middle-class urban families also say **Mummy** / **Mama** / **Papa** in English-medium households. Pick one per character and keep it. Ammi is the safer default for a traditional family [K].
- **Beta** (son or nephew, general), **Puttar** (Punjabi-tinged, affectionate; works with an uncle figure from Lahore) [K].
- **Bhai**, **Bhai jaan** (elder brother, respectful). **Behen**, **Baji** (elder sister, Karachi/Lahore) [K].
- **Dada / Nana** (paternal and maternal grandfather), **Dadi / Nani** [S: dadi appears in the Tribune article: https://tribune.com.pk/article/7184/why-saying-%e2%80%98scene-on-hai%e2%80%99-is-more-important-than-you-think].

### 2b. Exclamations (fear, surprise, relief)

Safe, natural, non-vulgar:

- **Ya Allah** (general shock, fear). Also **Ya Allah khair**, **Ya Rabb**, **Ya Allah rehem**.
- **Haye Allah** / **Hai Allah** (shock, pain, dismay).
- **Allah ka shukar hai** (relief). Used more than "Alhamdulillah" in casual speech [K; Paracha notes "Alhamdulillah" is replacing "Allah ka shukar" in some speech: https://globeistan.com/?p=86117].
- **Inshallah** (future: "kal aayega, inshallah").
- **Mashallah** (compliment, admiration).
- **Astaghfirullah** (shock, "I shouldn't have seen that").
- **Uff**, **Uff yaar** (exasperation, mild fear).
- **Oye** (grabbing attention, a bit rough).
- **Bas karo** (stop it), **Chup!** (quiet!), **Ruko!** (stop), **Bhaago!** (run!).
- **Oh God**, **Oh my God**, **What the**, **Shit** (English swear-ish) are common in Karachi urban speech [K]. For the game, keep it to "Oh God" and "Oh my God" and avoid profanity in Urdu.

### 2c. Everyday English code-switching (what Pakistanis actually say)

- **Phone**, **mobile**, **battery**, **signal**, **charger**, **network** (Pakistani Urdu says "network nahi aa raha" [K]).
- **Sorry**, **Okay**, **Please**, **Thanks**, **Yes**, **No**, **Hello**, **Bye**.
- **Petrol** (not "indhan"), **pump**, **tank full karo**, **gaari** or **car**, **driver**, **road**, **signal**.
- **Case**, **report**, **police station** (or **thana**), **investigation**, **statement**, **record**.
- Tribune's "Burger-speak" column argues that young Pakistanis mix English and Urdu because they are comfortable in both, not because they are lazy [S: Tribune "scene on hai": https://tribune.com.pk/article/7184/why-saying-%e2%80%98scene-on-hai%e2%80%99-is-more-important-than-you-think]. A Sindhi youth study in Karachi reports that Urdu and English are the dominant daily languages for young speakers there [S: https://journals.rudn.ru/linguistics/article/view/37234].
- Karachi mixing is heavier than Lahore mixing; a Tribune piece argues that Urdu has taken over Karachi speech more than Lahore speech [S: search summary: https://tribune.com.pk/story/2604750/600?amp=1].

### 2d. Police and official register (for FIR, SHO, sub-inspector scenes)

- **Thana** (police station), **Thanedar** (station chief, colloquial).
- **FIR** (the English acronym is spoken as is), **SHO** (Station House Officer, spoken as "S.H.O. sahab" or "SHO sahab").
- **Sub-Inspector** (spoken "Sub-Inspector sahab"), **Inspector sahab**, **Daroga** (old colloquial term for a police officer; natural in Karachi older speech and in villains' mouths) [K].
- **Jee sir**, **Jee sahab** (yes, sir; a subordinate's reply) [K].
- **Statement**, **report likhwao** (have a report written), **case darj karo** (register a case) [K].
- **Ghar ki talashi** (search of the house) [K].
- Police speech in Pakistan mixes Urdu with English nouns and uses short commands: "Naam batao." "Kahan thay raat ko?" "Dekho, sach bolo." [K]

### 2e. Petrol pump talk

- "Tank full karo", "Petrol kitna hai?", "Pump band hai", "Card chalega?", "Cash dena", "Bhai, paise?", "Baqi wapas", "Signal nahi" [K].
- Attendants speak casually and quickly: "Bhai, ruk jao" or "Sahab, ye lo". A petrol-station attendant would say "Sahab" to a stranger, not "Shriman" or "Mahoday". [K]

### 2f. Horror-appropriate folklore words (Pakistani)

- **Jinn**, **Bhoot** (ghost), **Churail** (female ghost in South Asian folklore, widely used in Pakistan), **Aasaib** (possession) [K].
- **Rooh** (spirit, soul), **Saaya** (shadow/presence), **Nazar** (evil eye: "nazar lag gayi"), **Ayatul Kursi** (protective verse recited in fear) [K].
- **Dehshat** (terror), **Dar** / **Khauf** (fear). **Atank** is Hindi-leaning; avoid it [K].

---

## 3. AVOID (Indian / Hindi / formal) -> USE (Pakistani spoken)

Column "Basis" uses **S** (supported by a source above), **K** (common knowledge, native check needed), or **S/K** (partly supported).

| # | AVOID (Hindi / Indian / formal) | USE (Pakistani spoken) | Basis | Note |
|---|---|---|---|---|
| 1 | Namaste | Assalam-o-Alaikum | S/K | Hindu greeting; default Muslim family greeting |
| 2 | Namaskar | Assalam-o-Alaikum | K | |
| 3 | Pranam | Adaab / Salam | K | Adaab for elders |
| 4 | Dhanyavaad | Shukriya | S/K | Shukriya is the Pakistani standard |
| 5 | Dhanyawad | Shukriya | K | |
| 6 | Aabhar | Shukriya / Meherbani | K | |
| 7 | Kripya (please) | Meherbani karke / Please | K | "Kripya" reads like an official notice |
| 8 | Kripya dhyan dein | Zara dhyan dijiye | K | |
| 9 | Kshama karein (sorry) | Maaf kijiye | K | |
| 10 | Kshama kijiye | Maaf kar dijiye | K | |
| 11 | Kshama (noun) | Maafi | K | |
| 12 | Prashn | Sawal | S | Sanskrit vs Perso-Arabic split [S: Hindustani vocabulary] |
| 13 | Uttar (answer) | Jawab | K | |
| 14 | Samay (time) | Waqt | S/K | Hindi-Sanskrit vs Urdu-Arabic [S/K] |
| 15 | Samay kya hua hai | Waqt kya hua? / Kitne baje hain? | K | Use "baje" for clock time |
| 16 | Samachar (news) | Khabar | K | |
| 17 | Sahayata (help) | Madad | K | |
| 18 | Sahayta | Madad | K | Typo-form, same meaning |
| 19 | Pratiksha (wait) | Intezar | K | |
| 20 | Bhojan (food) | Khana | K | |
| 21 | Jal (water) | Pani | K | |
| 22 | Dhyan (attention) | Khayal / Dhyan (only in "dhyan se") | K | "Khayal rakhna" = take care |
| 23 | Kaaran (reason) | Wajah | K | |
| 24 | Vyakti (person) | Bandah / Aadmi / Shakhs | K | Avoid "vyakti" entirely |
| 25 | Avashya | Zaroor | K | |
| 26 | Avashyakta (need) | Zaroorat | K | |
| 27 | Adhikari (officer) | Afsar / Officer | K | |
| 28 | Vidyalaya (school) | School | K | |
| 29 | Parivar (family) | Ghar walay / Khandan | K | |
| 30 | Pita ji | Abbu / Abba | K | |
| 31 | Maata ji | Ammi / Mummy | K | |
| 32 | Chachaji | Chachu / Chacha jaan | K | |
| 33 | Mamaji | Mamu | K | |
| 34 | Putra | Beta / Puttar | K | |
| 35 | Putri | Beti | K | |
| 36 | Dadaji | Dada jaan / Dada abbu | K | |
| 37 | Nanaji | Nana abbu | K | |
| 38 | Bhaiya (for elder brother, Hindi-North) | Bhai / Bhai jaan | K | "Bhaiya" is used in Pakistan for a shopkeeper; keep for that |
| 39 | Bahut | Bohat | K | Karachi and Lahore colloquial; strong marker |
| 40 | Paise (money) | Paisay | K | Plural and Pakistani spelling |
| 41 | Kitne | Kitnay | K | |
| 42 | Mujhe nahin pata | Mujhe nahi pata | K | Very minor; both are fine |
| 43 | Aap kaise hain | Aap kaise hain / Kya haal hai? / Kaisay ho? | K | Mix as the speaker's age demands |
| 44 | Aap ka shubh naam kya hai | Aap ka naam kya hai? | K | "Shubh naam" is formal Hindi |
| 45 | Sthaan (place) | Jagah | K | |
| 46 | Pradarshan | Dikhana | K | |
| 47 | Raat ka samay | Raat ka waqt | K | |
| 48 | Vaahan (vehicle) | Gaari / Car | K | |
| 49 | Indhan (fuel) | Petrol | K | |
| 50 | Suchna (information) | Itla / Khabar / Message | K | |
| 51 | Bhagwan (god, generic) | Khuda / Allah | S/K | Use "Allah" for Muslim characters; "Khuda" is still common and secular [S: Paracha on Khuda] |
| 52 | Bhagwan ke liye | Khuda ke liye / Allah ke liye | K | |
| 53 | Hey Ram | Ya Allah / Haye Allah | K | Hindu-coded phrase; never use |
| 54 | Shubh ratri | Shab bakhair | K | "Good night" in English is also common |
| 55 | Subh prabhat | Subah bakhair | K | |
| 56 | Swagat hai | Khush aamdeed | K | |
| 57 | Nirnay (decision) | Faisla | K | |
| 58 | Atank (terror) | Dehshat | K | |
| 59 | Bhay (fear) | Dar / Khauf | K | |
| 60 | Pret / Pretaatma | Bhoot / Rooh / Jinn | K | Use "bhoot" for ghost |
| 61 | Pishachini (female demon) | Churail | K | Folklore word |
| 62 | Atma (soul) | Rooh | K | |
| 63 | Shaant (calm) | Khamosh | K | |
| 64 | Stir ho jao (stay still) | Ruk jao / Hilna mat | K | |
| 65 | Chup raho | Chup karo / Chup ho jao | K | Both fine; "chup karo" is more natural |
| 66 | Sunno | Suno | K | Pakistani "suno" |
| 67 | Vyapar (business) | Karobar | K | |
| 68 | Shahar (city) | Shehar | K | Pakistani spelling/pronunciation |
| 69 | Sadak (road) | Sarak | K | |
| 70 | Mahila (woman) | Aurat | K | |
| 71 | Purush (man) | Mard | K | |
| 72 | Bachche (children) | Bachay | K | |
| 73 | Abhi turant | Abhi foran | K | "Foran" = right now |
| 74 | Turant | Foran | K | |
| 75 | Uchit (appropriate) | Theek / Munasib | K | |
| 76 | Ashcharya (surprise) | Hairat | K | |
| 77 | Sahib (in address) | Sahab | K | "Sahab" is the Pakistani address form |
| 78 | Adhikari sahib | SHO sahab / Sub-Inspector sahab | K | |
| 79 | Vilamb (delay) | Der | K | |
| 80 | Kathin (difficult) | Mushkil | K | |
| 81 | Sanket (signal) | Signal | K | English is used |
| 82 | Vishesh (special) | Khaas | K | |
| 83 | Vidhi (method) | Tareeqa | K | |
| 84 | Chalna (to walk) | Chalna (keep) | K | Fine in both; skip |
| 85 | Kaun hai wahan? | Kaun hai wahan? (keep) | K | Fine in both; skip |
| 86 | Shrimaan (sir) | Janab / Sahab | K | |
| 87 | Mahoday (sir, rare) | Janab | K | |

Rows 1, 4, 12, 14, and 51 are the highest priority for the current game and should be applied first.

Rows where Hindi and Pakistani Urdu are the same and no change is needed: "kya", "hai", "nahi", "kal", "abhi", "bolo", "ghar", "pani", "chai", "dawai", "theek hai", "achha", "sach mein", "koi baat nahi". Do not over-correct these.

---

## 4. How much religious vocabulary is natural

### 4a. What is natural in Pakistani Urdu

- **Allah Hafiz** is the dominant goodbye in 2020s Pakistan across social classes. Paracha's 2020 Dawn column argues the shift is widely noticed but not an Arabisation signal: "Allah hafiz" is not Arabic and is not used in Arab countries; the column cites Sanskrit scholar Sumit Paul that the phrase is used mainly by South Asian Muslims [S: https://globeistan.com/?p=86117]. A Karachi-raised writer in the same search results says "khuda hafiz" was the phrase he used for years [S/K: search summary].
- **Khuda hafiz** survives among older and more secular speakers. Use it for a grandfather or a secular character, or for the mother's "Khuda hafiz beta" as a tender goodbye [S/K].
- **Inshallah** (about future events), **Mashallah** (compliment or admiration), **Alhamdulillah** (thanks, relief), **Allah ka shukar** (relief), **Astaghfirullah** (shock), **Bismillah** (before opening a door or doing an act), **Ya Allah** (fear) are natural in ordinary Pakistani speech across religious practice levels [K; Alhamdulillah meaning S: search summary from https://urdupod101.com/lesson/absolute-beginner-urdu-for-every-day-1-top-25-urdu-phrases].
- **Nazar** (evil eye) and **Ayatul Kursi** are part of everyday Pakistani folklore and fit horror perfectly [K].

### 4b. What sounds fake, preachy, or Indian-Muslim

- Long Arabic formulas in ordinary speech ("Subhanallah wa bihamdihi", "La ilaha illallah" as a casual phrase). Use them only in a prayer scene.
- Repeating "Inshallah" after every sentence. Real speakers use it once, sometimes twice, in a scene.
- Preaching lines from a secular character: "Allah sab dekh raha hai" as an opening line. Keep it for a character who is actually religious and is in the middle of a crisis.
- Lucknowi courtesy: "Aap ne tashreef laaye", "Khaksar", "Aadaab arz hai" in a modern Karachi family. Sounds theatrical.
- Hindi-coded religious lines: "Hey Ram", "Bhagwan", "Mandir" (for a Muslim character), "Prabhu". Never use these in a Pakistani scene.
- Overuse of "Ya Allah" in every line of a fear scene. Use it at the peak, not in every line.

### 4c. Rule of thumb for the game

- Mostly secular everyday speech with Pakistani Muslim cultural markers: Assalam-o-Alaikum on entry, Allah Hafiz on exit, Ya Allah or Haye Allah at fear peaks, Inshallah once in a scene, Ayatul Kursi and Astaghfirullah for the scariest beats.
- Let the uncle, who is more religious, carry more religious phrases. Let Noor, the young man, carry fewer, mostly in English-mixed form ("Oh God").
- Let the police officer use formal sirs and minimal religion, and let the petrol-pump attendant use casual "sahab" and "bhai" without religious phrases.

---

## 5. Writing rules for humanized horror dialogue (Pakistani Urdu)

### 5a. Sentence shape

- Short, broken lines under fear. Break a sentence with a dash or ellipsis and let the TTS breathe: "Mujhe... mujhe samajh nahi aa raha." Use the same device in English subtitles.
- Drop the final "hai" or "hain" in casual speech: "Kya hua?" instead of "Kya hua hai?"; "Tum kahan ho" instead of "Tum kahan ho?". [K]
- Use English nouns for modern objects: "phone", "battery", "signal", "case", "report". Keep Urdu verbs.
- Contractions in Urdu are rare. Use clipped forms instead: "Kya kar raha hai" -> "Kya kar raha?" [K].

### 5b. Fillers and particles (natural, not overdone)

- **Yaar** (friend-like, warm or exasperated).
- **Acha** (okay, I see). Also **Acha, theek hai**.
- **Haan** (yes, also a filler in thought). **Nahi** (no, also "nahi na").
- **Matlab** (I mean, as in "matlab...").
- **Bas** (just, enough). Very common in Karachi speech: "Bas, ruk jao."
- **Arre** (hey, surprise), **Yaar suno**, **Dekho**, **Suno**, **Hmm**, **Ahh**, **Uff**.
- Use one or two fillers per line at most. Real Pakistani speech uses them, but TTS over-uses them and sounds like a sitcom.

### 5c. Trailing off and whispering

- End unfinished thoughts with "...". Example: "Wo... wo kal raat bhi wahin tha..."
- For whispered lines, write shorter sentences, drop particles, and keep vowels open. "Chup... suno. Koi hai." Use tags like [whispering] only on engines that support them (see TTS section).
- Use English for words the speaker would say in English under stress: "Oh God, please, please..." Pakistani urban speakers do this [K].

### 5d. An older uncle talking to a nephew

- Warm, teasing, protective. "Aao beta, andar aa jao." "Ghabrao mat, main hoon na." "Khana khaya?" "Kab aaye?" [K]
- Use "beta" as a default, "puttar" if the uncle is Punjabi-tinged (Lahore). Use Noor's name sparingly.
- Use "tum" (informal) with a nephew, not "aap", unless the uncle is being formal.
- Under stress he switches to shorter Urdu words: "Sun! Mere paas aao. Ruk."

### 5e. A young man talking to his mother

- Respectful but casual: "Ammi, main theek hoon." "Phone kyun nahi utha rahe thay?" "Kal se signal nahi tha, sorry." "Ammi, please, mujhe samajh aa raha hai." [K]
- Pakistani sons often say "Ammi" and "Ammi jaan" with affection; "Mummy" with English-medium families.
- On a voicemail, the mother's line should be a bit breathless, slightly English-mixed, and sound like real phone speech: "Noor, beta, call back karo na. Bohat der ho gayi."

### 5f. Police lines

- Short commands and questions: "Naam batao." "Kab aaye thay?" "Wahan kya dekha?" "Jee sir." [K]
- SHO or Sub-Inspector speaks flatter and more formal than a family member, but not newsreader formal. Use "sahab" and "ji", avoid "Adhikari" and "Vishesh".

---

## 6. TTS: script, engines, licenses, and the Hindi-script risk

### 6a. Script choice

**The risk.** Devanagari (Hindi script) pushes the TTS toward Hindi phonology. Urdu keeps Persian and Arabic sounds that many Hindi speakers replace: the Persian loan sounds /q, x, ɣ/ remain in Urdu, and some Hindi speakers replace them with /k, kʰ, ɡ/ [S: Wikipedia-derived consonant chart and Hindustani phonology notes: https://lonweb.org/links/hindi/lang/007.htm; https://en.wikipedia.org/wiki/Help:IPA/Hindi_and_Urdu (not fetched directly, summary only)]. Devanagari has nukta letters for some of these sounds, but many writers omit the nukta, so the text loses the distinction [K].

**Roman Urdu.** Roman Urdu has no standard orthography and a single word can have several spellings [S: https://arxiv.org/pdf/2004.00088]. A Gemini TTS blog says Roman Urdu spelling variations change pronunciation, so test the spellings you use [S: https://www.positioniseverything.net/why-does-an-urdu-ai-voice-break-in-gemini-tts-wav-or-whatsapp/]. The Urdu alphabet article says bare Latin transliteration omits phonemic elements with no English equivalent [S: https://wikipedia.com/wiki/Urdu_script].

**Nastaliq.** Nastaliq is the correct script for Urdu. The Interspeech 2025 Punjabi/Urdu TTS paper notes that script differences cause letter substitutions and omissions and pronunciation errors, so the script must be right and consistent [S: https://www.isca-archive.org/interspeech_2025/naseem25_interspeech.pdf]. The LREC 2026 URDUTTS dataset provides Urdu script, phonemized script, and romanized script side by side, which means research teams treat phonemes as a separate layer [S: https://aclanthology.org/2026.lrec-1.859/].

**Recommendation.**

1. Source of truth: Nastaliq Urdu with full diacritics where the word is ambiguous (zabar, zer, pesh on names and rare words).
2. For each engine, test Nastaliq first. Only fall back to a phoneme or romanized input if the Nastaliq output mispronounces a key word.
3. Never feed Devanagari Hindi to an Urdu voice. If a line exists only in Hindi script, rewrite it in Nastaliq.
4. Keep a pronunciation dictionary for the names: Noor, Nadeem, Farhan, Chachu, and the place names.

### 6b. Engines

Facts below are from official docs or model cards unless marked. "VRAM" and "Windows" entries marked [K] are the researcher's estimates from parameter counts, not published figures.

**(a) Google Gemini TTS (Cloud)**

- Urdu (Pakistan) is listed as a **Preview** language on the 2.5 models; Hindi (India) is GA. The docs say the list applies to the 2.5 models and do not give a separate list for Gemini 3.1 Flash TTS [S: https://docs.cloud.google.com/text-to-speech/docs/gemini-tts].
- Style is controlled by natural-language prompts ("Say the following in an elated way"). Bracketed tags like [sigh], [laughing], [whispering], and [short pause] are a Preview feature; the docs advise pairing tags with matching style prompts and emotionally consistent text [S: same page].
- Voices are fixed predefined voices (30 named voices listed). The page does not describe voice cloning. Voice replication is mentioned only for a later model in Preview in Agent Studio [S: same page].
- Urdu quality: a blog post recommends keeping the script the user typed and avoiding automatic transliteration, and says to test on real text rather than trusting a language badge [S: positioniseverything blog]. The blog's voice choice was an informal listening test, not a benchmark.
- License and cost: standard Google Cloud terms; not verified here. Preview status means the voice list and language support can change.

**(b) ElevenLabs**

- **Eleven v3** supports 70+ languages including Urdu (code `ur`). **Multilingual v2** lists 29 languages and does **not** include Urdu. Hindi is in both [S: https://elevenlabs.io/docs/help-center/other/what-languages-do-you-support].
- The page points to Eleven v4 as the latest model. Its language list was not checked here; check before buying a plan.
- Emotion control: v3 is described as having a high emotional range [S]. Specific audio tags (for example whisper tags) are [K] and should be checked in the current docs.
- Voice cloning: available on paid plans [K]. Check the commercial license terms of the plan before shipping.
- Windows: cloud API, so no local GPU needed. Cost per character [K].
- Accent note: a third-party analysis says default voices can carry an English accent into other languages [S: search summary; not a source for Urdu specifically].

**(c) Deepgram Aura / Flux**

- Aura-1 is English only. Aura-2 has seven languages (English, Spanish, German, French, Dutch, Italian, Japanese). **Urdu and Hindi are supported only by Flux TTS** (`flux-{voice}-ur` and `flux-{voice}-hi`) [S: https://developers.deepgram.com/docs/tts-models-languages-overview]. Flux covers 42 languages per that page.
- Conflict: some search snippets said Flux covers only 10 extra languages and omit Urdu. The official overview page is the authoritative source, so treat Urdu as supported but verify on the live page before building on it.
- Emotion control and voice cloning: not described on the overview page; not verified.
- Recommendation: Deepgram is a plausible cheap option for Urdu if the Flux Urdu voices sound right on a test line. Test it before choosing.

**(d) Open and local models**

| Model | Urdu | Hindi | License | Cloning | Emotion control | Windows / VRAM | Shippable commercially? |
|---|---|---|---|---|---|---|---|
| **Indic Parler-TTS** (ai4bharat) | Yes, listed in 21-language list; "Urdu" in eval table with native-speaker score 77.15 ± 3.47 [S: https://huggingface.co/ai4bharat/indic-parler-tts] | Yes | Apache-2.0 [S] | Not described on the page | Yes: style set by a text description (speaker, pitch, rate, expressivity, emotion for 10 languages) [S] | ~0.9B params; fp16 weights ~1.8 GB [K]; needs an NVIDIA GPU for practical speed. Gated access on HF (accept terms). | **Yes** on license |
| **IndicF5** (ai4bharat) | **Not listed** (11 Indic languages); the page recommends Indic-Speak (22 languages) instead [S: https://huggingface.co/ai4bharat/IndicF5] | Yes | MIT [S] | Yes: reference clip plus transcript required; terms say only clone voices you have permission for [S] | Not described | Not stated; gated repo [S] | Yes on license, but no Urdu |
| **XTTS-v2** (Coqui) | **Not listed** (17 languages; Hindi is listed) [S: https://huggingface.co/coqui/XTTS-v2] | Yes | Coqui Public Model License, which is restrictive; check CPML before any commercial use [S] | Yes, 6-second clip [S] | Limited (by style reference) [K] | ~0.5B params [K]; runs on consumer GPU | **Check CPML**; treat as no for a paid game unless cleared |
| **F5-TTS** | Not stated on the card [S] | Not stated | Model card: CC-BY-NC-4.0 for weights [S: https://huggingface.co/SWivid/F5-TTS] | Yes (reference audio) [K] | Limited [K] | ~0.3B params [K] | **No** (non-commercial) |
| **Chatterbox multilingual** (Resemble) | **Not listed** (23 languages; Hindi listed) [S: https://huggingface.co/ResembleAI/chatterbox] | Yes | MIT [S] | Yes [K] | Yes: exaggeration control (exaggeration 0.7+ and cfg about 0.3 for expressive speech) [S] | ~0.5B params [K] | Yes on license, but no Urdu. Strong candidate for fine-tuning on Urdu. |
| **OpenAudio S1-mini / Fish Speech** | **Not listed** (13 languages) [S: https://huggingface.co/fishaudio/openaudio-s1-mini] | No | CC-BY-NC-SA-4.0 [S] | Yes [K] | Strong: inline markers like (whispering), (sobbing), (sighing) [S] | 0.5B for mini [S] | **No** (non-commercial) |
| **Kokoro** | Not stated; a third-party site lists Hindi only [S: https://tts.ai/voices/kokoro/] | Claimed (unverified) | Apache-2.0 per third-party site [S/K] | No [S: third-party] | Limited | 82M params [S: third-party] | Likely yes on license; no Urdu verified |
| **Orpheus 3B (canopylabs)** | Not on the card (English only tag) [S: https://huggingface.co/canopylabs/orpheus-3b-0.1-ft] | No | Apache-2.0 [S] | Not on card | Tags for emotion/intonation [S, no list] | Card lists 4B params in F32, about 16 GB for weights [S/K]; quantized builds needed on 8-12 GB cards | Yes on license; Urdu needs fine-tune |
| **Community Urdu fine-tunes** (see 6c) | Yes (community) | — | Varies per card (MIT on at least two cards) | Some | Some | Varies | Check each card |
| **MMS-TTS urd** (facebook) | Yes (Arabic-script variant `mms-tts-urd-script_arabic`) [S: https://huggingface.co/facebook/mms-tts-urd-script_arabic] | No | CC-BY-NC-4.0 [S] | No | No | Small, runs anywhere [K] | **No** (non-commercial) |
| **CosyVoice 3** (Alibaba) | Not listed in the sources (only a reseller page with 9 languages) [S: https://tts.ai/voices/cosyvoice3/] | No | Apache-2.0 claimed by a reseller only [S/K] | Yes [K] | Yes [K] | ~0.5B params [K] | Verify on the official repo |

Recommendations from the table:

- **Shippable open option with Urdu:** Indic Parler-TTS (Apache-2.0, Urdu listed, style via text prompt). Its Urdu quality is unknown and needs an A/B test with native listeners. This is the strongest open candidate.
- **Shippable option to fine-tune:** Chatterbox multilingual (MIT, emotion control), with an Urdu fine-tune on a licensed dataset. Heavy effort.
- **Quickest route to good Urdu:** Gemini TTS (Urdu in Preview) or ElevenLabs v3 (Urdu GA). Both are paid cloud services with commercial terms to check.
- **Do not ship:** F5-TTS weights, Fish/OpenAudio S1-mini, MMS-TTS, XTTS-v2 (CPML terms) unless their licenses are cleared.

### 6c. Community Urdu models on Hugging Face (listen before using)

- **AhsanTalal/urdu-matcha-tts**: single-speaker Urdu TTS on Matcha-TTS, trained on UrduSpeech. Input Urdu graphemes. License and accent not documented [S: https://huggingface.co/AhsanTalal/urdu-matcha-tts].
- **mahwizzzz/orpheus-urdu-tts**: Orpheus 3B fine-tune, MIT per the search summary [S/K: https://huggingface.co/mahwizzzz/orpheus-urdu-tts].
- **suhaibrashid17/XTTS-v2-Urdu-FT**: fine-tuned XTTS-v2 for Urdu, MIT per the search summary, with a note that long inputs may fail. Inherits XTTS-v2's CPML question for the base model [S/K: https://huggingface.co/suhaibrashid17/XTTS-v2-Urdu-FT].
- **sufinity/urdu-s2s-mvp**: experimental Pakistani Urdu voice assistant, accepts Urdu, Roman Urdu, and Devanagari input [S: https://huggingface.co/sufinity/urdu-s2s-mvp]. The only result explicitly tied to Pakistani Urdu.

The accent of none of these was verified by any source. Treat them as experiments only.

### 6d. Prompt template for emotion and accent

Use the same structure for any engine that takes a style prompt (Gemini, Indic Parler's description, or a fine-tuned model's style field):

```
Speaker: a [age] [gender] from Karachi, middle-class family, speaking everyday Pakistani Urdu.
Accent: natural Pakistani Urdu from Karachi. Keep the sounds q, kh, gh, z, f clearly distinct. Retroflex t, d, r where the text has them. No Hindi or Indian accent. No newsreader or formal radio tone.
Context: [e.g. night, alone, a locked house, speaking in a whisper to a nephew on the phone].
Emotion: [e.g. terrified but trying to hold it together].
Delivery: [slow / broken / quick breath], short pauses at the ellipses, tremble on the last two words.
Line: <Urdu Nastaliq text>
```

Tag rules: use tags like [whispering] or [sigh] only on engines that document them (Gemini Preview, Fish/OpenAudio, Orpheus). For other engines, put the emotion in the description or style field, not in the text.

Negative prompts that help: "No Hindi words. No Sanskrit. No Indian accent. No news anchor voice." Test whether the engine honors negatives; if it does not, drop them and rely on the Nastaliq text.

---

## 7. Recommended pipeline for THE UNCLE

1. **Script source of truth.** Keep a single CSV with columns: id, speaker, scene, English, Urdu (Nastaliq), Urdu note, status. Urdu is written in Nastaliq with diacritics on ambiguous words. Hindi-script text is not allowed in this file.

2. **Rewrite pass.** Run every Urdu line against the AVOID table in section 3. Start with rows 1, 4, 12, 14, and 51, then the rest. Flag anything matching the regex list (namaste, dhanyavaad, prashn, samay, pranam, kshama, kripya, bhagwan, "hey ram") for rewrite. Keep a changelog of each change.

3. **Humanizing pass.** Apply section 5: shorten sentences under fear, drop final "hai", add one filler per line at most, add ellipses for trailing lines, switch to English for stressed words where a Karachi speaker would.

4. **Native speaker review.** Give the Urdu CSV, the English CSV, and the scene context to a native Urdu speaker from Karachi or Lahore (ideally aged 25 to 40, one from each city if possible). Ask for:
   - a yes/no on each line for "would a Pakistani family say this?"
   - a rewrite for every "no".
   - a list of words that sound Indian to them.
   - a separate check on the police and petrol-pump lines.
   Pay per line, not per hour, and record the reviewer's name in the credits only with their permission.

5. **TTS selection (test first).**
   - Shippable candidates to test: Gemini TTS Urdu (Preview), ElevenLabs v3 (Urdu), Deepgram Flux (Urdu, verify), Indic Parler-TTS (open, Urdu).
   - Run a 20-line bake-off: 5 calm lines, 5 whispers, 5 panicked lines, 5 police or petrol-pump lines. Each candidate gets the same lines in Nastaliq. Score with the native reviewer on accent (Pakistani or Indian), intelligibility, emotion, and naturalness.
   - Test the same 20 lines in Roman Urdu for the one engine that might do better with it, and keep whichever scores higher.
   - Exclude any engine whose license forbids commercial use.

6. **Voice assignment.** Pick one voice per character and keep it fixed. For cloning, use only voices the team owns or has written permission to use.

7. **Generation and caching.** Generate each line once, store the output with a hash of (text + voice + prompt + engine version). Regenerate only when the hash changes.

8. **Loudness.** Target -16 LUFS integrated for dialogue, with a true-peak ceiling of -1 dBTP. Measure with a LUFS meter (ffmpeg loudnorm, or any EBU R128 tool). For whispers, allow a lower integrated value (about -20 LUFS) and rely on the mix, not on boosting the whisper. These numbers are the researcher's recommendation for a mobile-first title; check with the audio lead.

9. **In-game check.** Listen to every line in the game, not in a DAW, through the phone speaker and headphones. Lines that are fine in isolation often fail in a scene with ambience.

---

## 8. Open risks

- The Karachi colloquial word lists are mostly [K]. A native reviewer must confirm them before they are treated as correct.
- Gemini Urdu support is Preview. Language and voice lists can change, so check before each release build.
- Deepgram's Urdu support conflicts across sources. Verify on the live TTS page.
- No open model with a clear commercial license was found that has been shown to produce good Pakistani Urdu. Indic Parler-TTS is the most promising open candidate, but it has not been tested here.
- The Matcha, orpheus-urdu, and XTTS-Urdu community models have no accent evaluation in any source found.

---

## Sources

Language and culture
- https://en.wikipedia.org/wiki/Hindustani_vocabulary
- https://ling-app.com/blog/urdu-versus-hindi/
- https://linguasphere.info/guides/language-families/hindi-vs-urdu-same-language/
- https://www.newworldencyclopedia.org/entry/Urdu
- https://thefridaytimes.com/23-Feb-2026/billboards-talk-shows-english-words-erase-urdu-vocabulary
- https://tribune.com.pk/article/7184/why-saying-%e2%80%98scene-on-hai%e2%80%99-is-more-important-than-you-think
- https://tribune.com.pk/story/2604750/600?amp=1 (search summary only)
- https://journals.rudn.ru/linguistics/article/view/37234
- https://globeistan.com/?p=86117 (Paracha, Dawn, reposted 2020)
- https://www.calendar-uk.co.uk/frequently-asked-questions/what-is-thank-you-in-pakistan (search summary only)
- https://urdupod101.com/lesson/absolute-beginner-urdu-for-every-day-1-top-25-urdu-phrases (search summary only)
- https://reddit.fabiomanganiello.com/r/thisorthatlanguage/comments/1eztls2/urdu_or_hindi/ljnjg0e/?context=3 (Reddit mirror, anecdotal; not used for facts)
- https://r.darklab.sh/r/Hindi/comments/1mfq9pp/why_do_hindi_and_urdu_differ_sometimes_even_when (Reddit mirror, anecdotal)
- https://www.isca-archive.org/interspeech_2025/naseem25_interspeech.pdf

Phonology and script
- https://lonweb.org/links/hindi/lang/007.htm
- https://en.wikipedia.org/wiki/Help:IPA/Hindi_and_Urdu (summary from a mirror; not fetched directly)
- https://arxiv.org/pdf/2004.00088 (Roman Urdu normalization)
- https://wikipedia.com/wiki/Urdu_script (Urdu alphabet article)
- https://aclanthology.org/2026.lrec-1.859/ (URDUTTS dataset)

TTS services
- https://docs.cloud.google.com/text-to-speech/docs/gemini-tts
- https://www.positioniseverything.net/why-does-an-urdu-ai-voice-break-in-gemini-tts-wav-or-whatsapp/
- https://elevenlabs.io/docs/help-center/other/what-languages-do-you-support
- https://developers.deepgram.com/docs/tts-models-languages-overview
- https://tts.ai/voices/kokoro/ (third-party; weak)
- https://tts.ai/voices/cosyvoice3/ (third-party; weak)

Open models
- https://huggingface.co/ai4bharat/indic-parler-tts
- https://huggingface.co/ai4bharat/IndicF5
- https://huggingface.co/coqui/XTTS-v2
- https://huggingface.co/SWivid/F5-TTS
- https://huggingface.co/ResembleAI/chatterbox
- https://huggingface.co/fishaudio/openaudio-s1-mini
- https://huggingface.co/canopylabs/orpheus-3b-0.1-ft
- https://huggingface.co/facebook/mms-tts-urd-script_arabic
- https://huggingface.co/AhsanTalal/urdu-matcha-tts
- https://huggingface.co/mahwizzzz/orpheus-urdu-tts
- https://huggingface.co/suhaibrashid17/XTTS-v2-Urdu-FT
- https://huggingface.co/sufinity/urdu-s2s-mvp

# Clinical Review — Aphasia Therapy iOS App

> **Disclaimer:** This review was prepared by an AI engineering assistant, **not a
> licensed speech-language pathologist (SLP)**. It is grounded in well-established
> aphasia-rehabilitation practice, but every clinical decision below (exercise
> content, scoring thresholds, cueing wording) should be validated by a qualified
> SLP before this app is used with real patients. This app should **supplement, not
> replace**, professional therapy.

## How this was assessed

The review is based on a full read of the source (models, services, views) — what
the app *actually does*, not what the marketing copy claims. Findings are mapped to
the specific file that needs to change, with a status:

- ✅ **Implemented**
- 🟡 **Partially addressed** (foundation added; content/clinical validation still needed)
- ⬜ **Recommended** (not yet implemented)

---

## Summary

The app's *structure* is reasonable — its categories (naming, comprehension,
repetition, reading, writing) map to genuine aphasia treatment domains, and
self-paced home practice with streaks supports adherence (an evidence-supported
adjunct to clinician-led therapy). However, several **core mechanics did not match
how aphasia is actually treated**, and the single biggest gap was that a "speech
therapy" app contained **no speech** at all.

| # | Finding | Severity | Status |
|---|---------|----------|--------|
| 1 | No speech: no text-to-speech, no audio, no voice capture | Critical | ✅ |
| 2 | Multiple choice tests *recognition*, not word *retrieval* | High | ✅ (36 pictures to name) |
| 3 | Exact-string scoring rejects normal aphasic near-misses | High | ✅ |
| 4 | Cueing was backwards (hints only *after* failure) | High | ✅ |
| 5 | Typed-text answers gate out users with agraphia/hemiparesis | High | ✅ (speaking or self-check instead) |
| 6 | Mandatory account/login is an access barrier | High | ✅ |
| 7 | "Comprehension"/"Reading" conflated; no auditory comprehension | Medium | ✅ |
| 8 | No personalization to aphasia type/severity; no adaptivity | Medium | 🟡 (adapts per skill; no formal assessment) |
| 9 | Forced light mode; low contrast; claims unmet | Medium | ✅ |
| 10 | Dead settings toggles (haptics/sound not wired) | Low | ✅ |
| 11 | Risk of machine-translating clinical stimuli | Medium | 🟡 (own Polish content; needs review) |
| 12 | A cue appeared after an error, but the answer was already locked | High | ✅ |
| 13 | Tolerance also applied to choices: "hat" passed for "cat" | High | ✅ |
| 14 | Polish users got English exercises and cues, read by a Polish voice | High | ✅ |
| 15 | Stopping lost the session; no connection lost the result | High | ✅ |

**What still needs a clinician** before use with patients: the words, hints and phrases in
both languages, the scoring tolerance, and the thresholds for repetition and difficulty.
All of them are engineering defaults.

---

## Detailed findings

### 1. A "speech therapy" app with no speech — Critical
**Files:** `Services/SpeechService.swift`, `Services/SpeechRecognitionService.swift`,
`Views/AnswerInputViews.swift`
There was no microphone, recording, speech recognition, or text-to-speech anywhere;
the `voiceResponse` / `audioURL` model fields were unused, and a "voice" exercise
silently fell back to a text field.
- ✅ **Read-aloud** of prompts, options and cues, at three speeds. When no voice is
  installed for a language, nothing is read: a wrong voice confuses more than silence.
- ✅ **Answering by voice.** The recogniser is told which word to expect, all of its readings
  are scored and the best one counts, and it waits for almost a minute. Silence is not
  scored as an error. Audio stays on the device where the system supports it, and Settings
  says whether it does.
- ✅ **Self-check.** Published accuracy for aphasic naming is roughly 80–90%, with large
  differences between people [3, 4], so recognition must not have the last word. The
  person can always hear the answer and judge their own attempt.

### 2. Multiple choice tests recognition, not retrieval — High
**Files:** `Services/WordBank.swift`, `Services/LocalContent.swift`
Anomia (word-finding) is the most common aphasia symptom, and naming is a *production*
task. Choosing the right word among four options trains recognition, which is usually
more preserved, so progress can look good without training the impaired skill.
- ✅ **36 pictures to name** on three levels, plus naming from a description. Multiple choice
  is only used for listening and reading.
- 🟡 **Validate:** name agreement of the pictures (emoji) has not been measured.

### 3. Scoring — High
**File:** `Services/TherapyEngine.swift`
Aphasic responses include phonemic paraphasias ("cay"→"cake"), self-corrections, and
spelling slips (agraphia).
- ✅ Near-misses are credited as **"Almost!"**: one letter in four, repeated letters, spelling
  by ear ("pociong"), another form of the word ("kota"), and self-corrections.
- ✅ **Fully correct:** synonyms ("bike", "auto"), missing accents, the whole sentence instead of
  the missing word, and the word with something added ("a black cat").
- ✅ **Tightened after testing:** no tolerance for words of up to three letters or for choices
  from a list, and another real word is not a slip. Scoring the 20,000 most frequent words of
  each language against every answer showed which ones passed by mistake: "horse" and "mouse"
  for "house", "mother" for "father", "jajko" (egg) for "jabłko" (apple).
- 🟡 **Validate:** the tolerance of one letter in four, per type of task.

### 4. Cueing hierarchy — High
**Files:** `Services/TherapyEngine.swift`, `Services/Phonology.swift`, `Services/SessionEngine.swift`
- ✅ An ordered hierarchy: **meaning → what sets it apart → first sound → syllables →
  partial spelling → whole word (modelled aloud)**, on request or after an error.
- ✅ After an error the person **tries again** with the next cue, up to three times, and only
  then hears the answer. The answer field used to be locked as soon as the cue appeared.
- ✅ Sounds and syllables follow the language: "szafa" starts with "sz", "morze" has two
  syllables. Languages without such rules get no syllable cue rather than a wrong one.
- ✅ Trying first and asking for help second also matches the finding that retrieval practice
  beats errorless learning for naming [1].

### 5. Typed-text answers — High
**File:** `Views/AnswerInputViews.swift`
Writing is commonly impaired and hemiparesis often affects the dominant hand.
- ✅ Speaking comes first, typing is optional, and self-check needs neither.

### 6. Mandatory login — High
**Files:** `Views/AuthenticationView.swift`, `Services/AuthenticationManager.swift`
- ✅ **"Practice without an account"** is the first and largest button, and is remembered.
- ✅ The language can be chosen before logging in and follows the device by default.
- ⬜ **Still needed:** caregiver-assisted / passwordless onboarding for the account path.

### 7. Comprehension vs. reading; auditory comprehension — Medium
**Files:** `Services/LocalContent.swift`, `Views/ExercisePromptView.swift`
- ✅ **Listening tasks** play the word and hide its text until the answer. Pictures are
  unrelated on the easy level and from one group on the medium level; the hard level uses
  descriptions.
- ✅ **Reading tasks** never read the word aloud by themselves; hearing it is a cue.

### 8. Personalization / adaptivity — Medium
**File:** `Services/PracticePlanner.swift`
Aphasia is heterogeneous (Broca's, Wernicke's, anomic, conduction, global, PPA…).
- ✅ **Daily practice** with spaced repetition: a missed word returns the same day, a known one
  after 3, 7 and 14 days. In a study with four people, spaced naming practice was better
  retained than massed practice [1]; this is promising, not settled.
- ✅ **A level per skill**, because aphasia affects skills unevenly. The skills take turns, also on
  days when many words come back.
- ⬜ **Still needed:** a baseline assessment and a clinician's view of the results.

### 9. Visual accessibility — Medium
**Files:** `Utilities/Palette.swift`, `Utilities/Theme.swift`
- ✅ Light, dark and high-contrast colors and a large-text setting. Contrast is tested: at least
  4.5:1 for text (WCAG AA), 7:1 with high contrast on.
- ✅ Main buttons are at least 56 points high, results never rely on color alone, and VoiceOver
  does not read out the name of a picture that is to be named.

### 10. Settings — Low
**Files:** `Views/SettingsView.swift`, `Models/AppPreferences.swift`
None of the toggles did anything, and none was remembered.
- ✅ Every setting works and is kept: speed of speech, reading aloud, sounds, vibration, saving
  unfinished sessions, and a daily reminder.

### 11. Translation of clinical content — Medium
**Files:** `Services/WordBank.swift`, `Services/LocalizationManager.swift`
Therapy *stimuli* (first-sound and syllable tasks; word frequency; picturability) are
language-specific and must not be machine translated.
- ✅ Polish and English exercises are written separately, with their own synonyms, hints and
  sentences. AI translation only ever applies to buttons and menus.
- ⬜ **Still needed:** review by a speech-language therapist (neurologopeda) in each language.

### 12–15. Found while testing — High
- ✅ **12, 13:** see findings 4 and 3.
- ✅ **14:** exercises, cues and the reading voice now share one language, whatever language
  the interface uses.
- ✅ **15:** unfinished sessions can be continued for a week, and a session counts as soon as its
  last answer is given. Results that cannot be sent wait on the device. Fatigue is common
  after a stroke; stopping should cost nothing.

---

## Highest-value next steps

1. **Review by a speech-language therapist** of the content, scoring and thresholds, in both
   languages.
2. **Trial with a few people with aphasia**, above all of answering by voice.
3. **Baseline assessment** and a report that can be shared with a therapist.
4. **More words.** 36 pictures last for a few weeks of daily practice.

## References (frameworks this aligns with)
- Aphasia Institute — Supported Conversation for Adults with Aphasia (SCA™); aphasia-friendly formatting.
- Stroke Association / Aphasia-friendly communication guidelines.
- Naming treatments: Semantic Feature Analysis (SFA), Phonological Components Analysis (PCA), cueing hierarchies.
- Dosage: intensive / constraint-induced aphasia therapy literature.

Studies cited above:

1. Middleton EL, Schwartz MF, Rawson KA, Traut H, Verkuilen J (2016). *Towards a theory of
   learning for naming rehabilitation: retrieval practice and spacing effects.* JSLHR 59,
   1111–1122. https://pubs.asha.org/doi/10.1044/2016_JSLHR-L-15-0303
2. Ericson et al. (2025), Brain Sciences 15(2), 122: self-administered computer and tablet
   treatments can be effective in chronic aphasia. https://www.mdpi.com/2076-3425/15/2/122
   The evidence is mixed: a meta-analysis of naming treatments found no significant effect
   for self-managed computerized therapy.
   https://apps.asha.org/EvidenceMaps/Articles/ArticleSummary/08bca9a6-f272-f011-815b-005056834e2b
3. NUVA, a naming utterance verifier for aphasia treatment (2021): 83.6–93.6% accuracy across
   eight people. https://pmc.ncbi.nlm.nih.gov/articles/PMC8117974/
4. Tablet-based therapy with speech recognition for apraxia of speech with aphasia (2019):
   about 80% agreement with human raters, five people.
   https://pubs.asha.org/doi/10.1044/2018_AJSLP-MSC18-18-0109

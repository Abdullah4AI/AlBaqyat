# Visible helper and promotional copy removal

Date: 2026-10-30. Scope: remove visible explanatory, helper and promotional prose in Arabic, English and French, while preserving functional controls, meaningful states/errors, devotional text, source references, attribution and nonvisual accessibility information. No catalog content, counts, persistence or navigation behavior was changed for this cleanup.

## Screen changes

### `App/Features/TasbihView.swift`

| Arabic removed | English removed | French removed | Reason |
|---|---|---|---|
| لحظة للذكر | A moment for remembrance | Un moment de recueillement | Promotional heading; the functional Tasbih navigation title remains. |
| عدّ براحتك، وسيبقى تقدمك محفوظًا. | Count at your own pace. Your progress is saved. | Comptez à votre rythme. Votre progression est enregistrée. | Reassurance/helper copy explicitly cited by the request. |
| اضغط على العداد لإضافة تسبيحة | Tap the counter to add one | Touchez le compteur pour ajouter une unité | Visible usage instruction; the counter button, plus symbol and accessibility hint remain. |
| بدء عدّ جديد لا يحذف مجموعك في الإنجازات. | Starting a new count keeps your progress total. | Recommencer le comptage conserve votre total dans Progrès. | Redundant explanatory footer. |
| يبقى مجموع الإنجازات محفوظًا. | Your progress total is kept. | Votre total dans Progrès sera conservé. | Removed the reassurance sentence from the reset confirmation. The direct consequence that this counter returns to zero remains. |

Removed the complete intro stack and instructional/footer views. The existing 20-point top inset now belongs to the counter itself; there is no empty intro container or reserved helper space. Unlimited/cycle-complete status, counts, goal selection and reset actions remain.

### `App/Features/SettingsView.swift`

| Arabic removed | English removed | French removed | Reason |
|---|---|---|---|
| يتكيّف النص أيضًا مع حجم الخط الذي تختاره في إعدادات جهازك. إخفاء التشكيل يغيّر العرض فقط. | Text also adapts to the size chosen in your device settings. Hiding diacritics only changes how Arabic text is displayed. | Le texte s’adapte aussi à la taille choisie dans les réglages de votre appareil. Masquer les signes diacritiques modifie uniquement l’affichage du texte arabe. | Explanatory reading-settings footer. |
| أذكارك معك، أينما كنت. | Your adhkar, wherever you are. | Vos invocations, où que vous soyez. | Promotional app tagline. |
| تُحفظ إعداداتك ومفضّلتك وتقدّمك على هذا الجهاز. | Your settings, favorites and progress are saved on this device. | Vos réglages, favoris et progrès sont enregistrés sur cet appareil. | Explanatory storage footer. |
| خُطُواتٌ صَغِيرَة، وَأَثَرٌ يَبْقَى. | Small steps, lasting meaning. | De petits pas, un sens durable. | Motivational text previously used as the font specimen. |

The font preview remains functional, using neutral specimens instead of a slogan:

- Arabic: `أَ بَ تَ ثَ جَ حَ خَ · ١٢٣`
- English: `Aa Bb Cc Dd Ee · 123`
- French: `Aa Éé Èè Çç Œœ · 123`

The Arabic specimen still demonstrates the diacritics toggle, and the French specimen retains accented characters. The About tile's one-item text stack was collapsed to its app-name text; the deleted tagline leaves no reserved line. The app name, developer attribution/link and all settings control labels remain.

### `App/Features/ProgressViewScreen.swift`

| Arabic removed | English removed | French removed | Reason |
|---|---|---|---|
| خطوات صغيرة، وأثر يبقى | Small steps, lasting impact | De petits pas, un effet durable | Promotional heading. |
| متابعة لعدّ الأذكار والسبحة على هذا الجهاز. | Your remembrance and tasbih counts on this device. | Vos comptages d’invocations et de chapelet sur cet appareil. | Introductory explanation. |
| الأرقام تسجّل ضغطات العدّ في الأذكار والسبحة. تصفير عداد القراءة أو السبحة لا يحذف المجموع. | These numbers record counter taps in Adhkar and Tasbih. Resetting a reading or tasbih counter keeps the total. | Ces chiffres comptabilisent les pressions sur les compteurs des invocations et du chapelet. Remettre un compteur à zéro conserve le total. | Explanatory info footer. |
| ابدأ من الأذكار أو السبحة، وسيظهر تقدمك هنا. | Start with Adhkar or Tasbih to see your progress here. | Commencez par les invocations ou le chapelet pour voir votre progression ici. | Empty-chart usage instruction; the functional zero counts and dates already describe the state. |

Removed the full intro stack, info-label row and conditional instructional text. The metric grid and seven-day chart remain with their labels and zero-value data; no empty card or spacer replaces the deleted content.

### `App/Features/ImageShareView.swift`

| Arabic removed | English removed | French removed | Reason |
|---|---|---|---|
| يُوزَّع النص والمصدر كاملين على الصور، دون اقتطاع. | The complete text and source continue across the images without truncation. | Le texte et la source sont répartis intégralement sur les images, sans troncature. | Explanatory pagination assurance below the preview. |

The visible fallback warning remains when the selected translation is unavailable: it communicates that the exported content will be Arabic rather than the selected translation. Image dimensions, preview/page controls, preparation status and actual rendering errors remain. Exported devotional text, citations and original-edition attribution were not edited.

### `App/AppRootView.swift` — visible copy audited

All visible text is functional: four tab labels and a conditional persistence error. These remain. Separately, the final integration refreshes the native tab bar when writing direction changes. The error must be visible because it warns that progress/settings may not be saved.

## Library and reader changes

### `App/Features/LibraryView.swift` — root

| Arabic removed/replaced | English removed/replaced | French removed/replaced | Reason |
|---|---|---|---|
| ذِكر يرافق يومك | Remembrance for your day | Le rappel au quotidien | Promotional library card heading. |
| اقرأ على مهل، وتابع وِردك من حيث توقفت. | Read at your pace and continue where you left off. | Lisez à votre rythme et reprenez où vous en étiez. | Promotional/helper library card text. |
| `{categoryCount}` بابًا / `{entryCount}` ذكرًا | `{categoryCount}` categories / `{entryCount}` entries | `{categoryCount}` catégories / `{entryCount}` textes | Duplicate totals removed together with the complete promotional header card; functional category-row counts remain. |
| مساحة لذِكرك | A space for remembrance | Un espace de rappel | Decorative empty-detail title replaced by functional `الأذكار` / `Remembrances` / `Invocations`. |
| اختر بابًا من القائمة لتبدأ القراءة.\nسيبقى تقدمك محفوظًا على هذا الجهاز. | Choose a category to begin.\nYour progress stays on this device. | Choisissez une catégorie pour commencer.\nVotre progression reste sur cet appareil. | Empty-detail usage and storage explanation. |
| جرّب كلمة أخرى أو أضف أذكارًا إلى المفضلة. | Try another word or add a favorite. | Essayez un autre mot ou ajoutez un favori. | Empty-results instruction; the functional no-results status remains. |

Root removed the entire header card/section, including its decoration, to avoid an empty tile. Content-loading errors remain.

### `App/Features/ReaderView.swift` — secondary_screens

| Arabic removed | English removed | French removed | Reason |
|---|---|---|---|
| وِردك اليومي | Your daily remembrance | Votre rappel quotidien | Decorative header label. |
| ` · تقدّمك يُحفظ تلقائيًا` | ` · Progress saved automatically` | ` · Progression enregistrée automatiquement` | Helper suffix removed from the entry-count line; the localized count remains. |
| الترجمة الواردة في المصدر | Translation from the original edition | Traduction de l’édition originale | Redundant translation caption; translation content and actual source references remain. |

The reader retains category/card titles, Arabic text and translations, missing-translation status, SourceSheet section labels, source/notes/full narration, no-additional-citation status, count/completion labels, functional reset confirmation consequences, sharing attribution and nonvisual VoiceOver information.

## Explicit retained exceptions

- Titles and functional labels: tabs, navigation titles, category/entry titles, metric labels, chart dates, counts, cycle length/unlimited/completed states, reset/cancel actions, language/size/appearance/toggle controls, image page count and sharing actions.
- Neutral font specimens and their functional preview label: they expose the effect of font-size/diacritic changes without promotional wording.
- Essential status/errors: missing translations and Arabic fallback, loading/export preparation, image-render failures, content-loading failures and persistence errors.
- Reset consequence: `سيعود هذا العداد إلى الصفر.` / `This counter will return to zero.` / `Ce compteur reviendra à zéro.` identifies the effect of the destructive action.
- Religious text, translations, source citations, source notes/full narrations and legal/original-edition attribution. These are content/provenance, not interface helper prose.
- App/developer identity and the developer link are attribution, not a promotional slogan.
- All `.accessibilityLabel`, `.accessibilityHint`, `.accessibilityValue` and accessibility announcements: these are nonvisual assistance and remain even where corresponding visible instructional prose was removed.

## Verification and limits

Audited remaining `Text`, `Label`, picker/section titles, dialogs, empty states and accessibility modifiers in the five owned screens. No build, signing, project generation or simulator action was performed by this agent for this copy cleanup; root owns integrated build/UI validation. Library/Reader inventory is supplied by the agents owning those files. No new test suite was added for this reversible copy-only change.

Final integration also removed the reader reset-dialog reassurance sentence (`Your lifetime total will be kept.` and its Arabic/French equivalents); the destructive reset title and action labels remain. Integrated UI checks passed on all four tabs in Arabic/English/French on Duo light and iPad dark at the largest text size. The final report and verification.json record the full build/test results.

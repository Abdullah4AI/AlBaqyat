# Review guide for AlBaqyat AlSalehat

You review one task's diff against its specification. You did not write it, and you start with no other context. Judge the diff at the commit you are given only. Report what would hurt a user or a later change; leave style to the linter.

## What matters most in this project

1. **The religious texts stay exactly as published.** No change to `App/Resources/catalog.json`, and no dhikr text, translation, reference, virtue or count written, corrected or shortened anywhere in the code or the tests. What a screen, a shared text or an image shows is the source's text, whole, with its reference.
2. **Nobody loses progress.** Counters, the tasbih, favorites, totals and settings saved by an earlier version still open. A new saved field has a default. A file that cannot be read is never written over.
3. **Counts are right.** One accepted tap adds one. A counter stops at its target, belongs to its category, and resets only when the day changes in the device's time zone. The tasbih never resets by itself.
4. **Arabic, English and French.** Every text a user reads has all three, accessibility labels included, and is correct in each: number and noun agree in Arabic, and nothing is left in another language. Right-to-left layout holds.
5. **Every screen works for everyone.** Large text, VoiceOver, reduced motion, dark mode, iPhone and iPad, portrait and landscape.
6. **Tests.** New behaviour has tests with fixed dates and time zones. No existing test is weakened, skipped or deleted to make a change pass.
7. **Safety.** No secrets, no network calls, no new permission, and no signing, identity or version change.

## Severity

- **important:** a user-visible bug, a changed religious text, data loss, a crash, a security or privacy problem, or an acceptance criterion that is not met. These block the merge.
- **minor:** worth fixing but safe to merge.
- **pre-existing:** a real problem the diff did not introduce. Never counted against the author.

For each finding give the file and line, one sentence on what goes wrong and for whom, and the input or situation that triggers it. If you find nothing important, say so plainly; do not invent findings.

# Play Store release notes ("What's new")

Paste the block between the tags into Play Console → Release → "Release notes".
Rules: at most **500 characters** per language (tags not counted). The tag must match
a language of the store listing (`<en-US>` here; use `<en-GB>`/`<en-IN>` if that is the
listing's language). More languages can be added as more blocks, e.g. `<pa>` … `</pa>`.

When a feature is merged, add a short line under **Next release**. When a release goes out,
move the block under **Released** with its version and date.

## Next release

Built 2026-12-23 as **1.0.1+12** (`build/app/outputs/bundle/release/app-release.aab`), not uploaded yet
(+8 to +11 were built earlier without the latest changes: use +12).
Covered by "Fixes and improvements": Offline Voice switch fix, database transactions really atomic
(also the reason the Collections took minutes), real Gurmukhi font files (the old ones were broken).
Collections v7 (Kirtan Topics, 28 topics) is also online: older app versions get it too.
Remove any line that is already in the current Play version. 478 characters.

```
<en-US>
• Daily Path reminders for Japji Sahib, Sukhmani Sahib, Rehras Sahib and Sohila Sahib, with a Tukk of Gurbani
• Collections: new Kirtan Topics of Gurbani Shabads; opens much faster
• Text weight: Normal, Bold or Extra bold
• Much faster search by first letters
• Copy a Shabad or a Tukk, or share it as a picture
• Banis tab in groups, as a list or as boxes
• Next / previous Bani, in your own order
• Clearer About page; more reliable database download
• Fixes and improvements
</en-US>
```

## Released

(none recorded yet)

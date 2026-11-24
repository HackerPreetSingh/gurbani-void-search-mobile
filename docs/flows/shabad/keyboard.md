# Detailed Flow: Custom In-App Keyboard Architecture

This document describes the design, layout, lifecycle, and state bindings of the in-app custom keyboard (`CustomKeyboard`).

---

## 1. Purpose & System Keyboard Isolation
* **File**: `lib/features/search/presentation/widgets/custom_keyboard.dart`.
* **System Keyboard Disabled**: The search text field uses `readOnly: true`, `showCursor: true`, and `enableInteractiveSelection: true` to prevent system keyboard popups.
* **Auto-Reopen**: Tapping the search text box automatically sets `customKeyboardVisibleProvider` to `true`.

---

## 2. Layouts & Key Placement

### **2.1 Punjabi Gurmukhi Layout (5 Keys x 7 Rows)**
Organized by traditional Gurmukhi Vargs with spacious 5-key row width:
* **Row 1 (ੳ-Varg)**: `ੳ`, `ਅ`, `ੲ`, `ਸ`, `ਹ`
* **Row 2 (ਕ-Varg)**: `ਕ`, `ਖ`, `ਗ`, `ਘ`, `ਙ`
* **Row 3 (ਚ-Varg)**: `ਚ`, `ਛ`, `ਜ`, `ਝ`, `ਞ`
* **Row 4 (ਟ-Varg)**: `ਟ`, `ਠ`, `ਡ`, `ਢ`, `ਣ`
* **Row 5 (ਤ-Varg)**: `ਤ`, `ਥ`, `ਦ`, `ਧ`, `ਨ`
* **Row 6 (ਪ-Varg)**: `ਪ`, `ਫ`, `ਬ`, `ਭ`, `ਮ`
* **Row 7 (ਅੰਤਿਮ Varg)**: `ਯ`, `ਰ`, `ਲ`, `ਵ`, `ੜ`

* **Compact Height**: Uses ultra-compact `verticalPadding = 1.5`, `fontSize = 16.5`, and `0.2` row padding for the 7-row Punjabi layout, saving 80+ pixels of vertical height and exposing significantly more screen area for search results.
* **Scroll Auto-Minimization**: Scrolling through search results automatically minimizes the custom keyboard via `UserScrollNotification`.
* **Re-open Controls**: Tapping the search text box or the dedicated keyboard toggle button in the search bar instantly re-opens the keyboard.

### **2.2 English Phonetic Layout (QWERTY)**
* 3 standard QWERTY rows with `fontSize = 25` and `verticalPadding = 8`.

### **2.3 Bottom Action Row**
`[ Minimize 🔽 (flex 2) ]  [ Spacebar ␣ (flex 4) ]  [ Dustbin/Clear 🗑️ (flex 1) ]  [ Backspace ⌫ (flex 2) ]`
* **Minimize / Hide Button** (Left): Sets `customKeyboardVisibleProvider` to `false`.
* **Spacebar** (Center): Appends `' '` to `searchQueryProvider`.
* **Dustbin / Clear All** (Next to Spacebar): Clears the entire search query via `setQuery('')`.
* **Backspace** (Far Right): Deletes the last character via `delete()`.

---

## 3. State Management & Text Synchronization
* **Keyboard Type Provider**: `keyboardTypeProvider` toggles between `KeyboardType.punjabi` and `KeyboardType.english`.
* **Search Query Notifier**: Key presses trigger `ref.read(searchQueryProvider.notifier).append(key)`.
* **Controller Synchronization**: `SearchScreen` listens to `searchQueryProvider` and synchronizes the text field cursor position smoothly.

# Task Prompt: Implementation of Predefined Prakarans (Occasion-Based Shabad Folders)

## Context & Objective
The `gurbani_voice_search` Flutter application currently allows users to create personal custom Prakaran folders saved in `user_tracker.sqlite`. 

We need to implement **Predefined Prakarans**—curated collections of Shabads organized by **Occasions** (e.g., *Prakash Purab*, *Shaheedi Diwas*, *Gurta Gaddi Diwas*, *Anand Karaj*, *Dukh Bhanjan*) and sub-grouped by **Gurus/Sants/Authors**.

These predefined folders must be updated remotely Over-The-Air (OTA) via a lightweight CDN JSON payload without requiring full app store updates or re-downloading the heavy scripture database (`shabads_offline.sqlite`).

---

## Technical Specifications & Architecture

### 1. Data Schema & Remote Updates (`predefined_prakarans.json`)
- **Format**: JSON file (`assets/json/predefined_prakarans.json` as local asset fallback; downloaded and cached locally in `getApplicationDocumentsDirectory()` when updated OTA).
- **Structure**:
```json
{
  "version": 1,
  "last_updated": "2025-02-23T00:00:00Z",
  "occasions": [
    {
      "id": "prakash_purab",
      "title_en": "Prakash Purab",
      "title_pa": "ਪ੍ਰਕਾਸ਼ ਪੁਰਬ",
      "icon": "auto_awesome",
      "authors": [
        {
          "author_id": "guru_nanak_dev_ji",
          "author_name_en": "Guru Nanak Dev Ji",
          "author_name_pa": "ਗੁਰੂ ਨਾਨਕ ਦੇਵ ਜੀ",
          "shabads": [
            {
              "shabad_id": "1234",
              "verse_id": "56789",
              "title_gurmukhi": "ਸਤਿਗੁਰ ਨਾਨਕ ਪ੍ਰਗਟਿਆ",
              "title_transliteration": "Satgur Nanak Pargatya",
              "ang": 1
            }
          ]
        }
      ]
    }
  ]
}
```
- **Sync Mechanism**:
  - Implement a `PredefinedPrakaranRepository` / service that fetches remote JSON from the server URL (or falls back to local asset `assets/json/predefined_prakarans.json`).
  - Compare version / ETag to cache updates locally on the device sandbox.
  - Zero modification to user custom data in `user_tracker.sqlite`.

---

### 2. Shabad Matching CLI Script (`bin/match_predefined_shabads.dart`)
Create a Dart script to assist in matching plain-text shabad lists to database IDs:
- **Input**: A text file / JSON input containing English transliterations, Gurmukhi text, or Ang numbers.
- **Process**: Queries `assets/database/shabads_offline.sqlite` matching transliteration first letters / text to extract exact `shabad_id`, `verse_id`, and `ang`.
- **Output**: Populates or appends to `assets/json/predefined_prakarans.json`.

---

### 3. Domain & Data Layer Changes
- Create Domain Models:
  - `PredefinedOccasion`
  - `PredefinedAuthorGroup`
  - `PredefinedShabadItem`
- Create `PredefinedPrakaranRepository` and Riverpod providers (`predefinedPrakaransProvider`).
- Verse loading: When a user taps a predefined shabad, resolve its full verses dynamically using `shabads_offline.sqlite` via existing database queries.

---

### 4. Presentation / UI Requirements
1. **`PrakaranListScreen` Update**:
   - Add top segmented tabs/toggle:
     - **"Occasions & Festivals"** (Predefined Prakarans - Read-only, grouped by Occasion $\rightarrow$ Author).
     - **"My Prakarans"** (Custom user folders saved in `user_tracker.sqlite`).
   - Include a view toggle on the Predefined tab: **"Group by Occasion"** vs **"Group by Author"**.
2. **"Copy to My Folders" Action**:
   - On the `PrakaranDetailsScreen` for a Predefined Prakaran, add a button: **"Copy to My Folders"**.
   - Clicking this imports the predefined folder and its shabad items into the user's personal `user_tracker.sqlite` database as an editable custom Prakaran.

---

## Implementation Checklist for the Agent

- [ ] **Step 1**: Create `assets/json/predefined_prakarans.json` with initial schema and seed data. Add file path to `pubspec.yaml` assets.
- [ ] **Step 2**: Create domain models (`PredefinedOccasion`, `PredefinedAuthorGroup`, `PredefinedShabadItem`).
- [ ] **Step 3**: Implement `bin/match_predefined_shabads.dart` script for automated shabad lookup against `shabads_offline.sqlite`.
- [ ] **Step 4**: Implement `PredefinedPrakaranRepository` with remote update check and local caching.
- [ ] **Step 5**: Update `PrakaranListScreen` UI with tabbed navigation ("Predefined Occasions" vs "My Prakarans").
- [ ] **Step 6**: Add "Copy to My Folders" functionality to duplicate predefined prakarans into `user_tracker.sqlite`.
- [ ] **Step 7**: Verify offline access, remote JSON caching, and navigation deep linking to reading view.

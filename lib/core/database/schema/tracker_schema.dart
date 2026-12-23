import 'package:drift/drift.dart';

class TrackerSchema {
  static Future<void> create(QueryExecutor executor) async {
    await executor.runCustom('''
      CREATE TABLE IF NOT EXISTS trackers (
        id TEXT PRIMARY KEY NOT NULL,
        template_type TEXT NOT NULL,
        title TEXT NOT NULL,
        total_goal INTEGER,
        daily_target INTEGER,
        start_date TEXT NOT NULL,
        deadline_date TEXT,
        unit_name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await executor.runCustom('''
      CREATE TABLE IF NOT EXISTS tracker_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        tracker_id TEXT NOT NULL,
        log_date TEXT NOT NULL,
        count INTEGER NOT NULL,
        input_mode TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (tracker_id) REFERENCES trackers (id) ON DELETE CASCADE
      )
    ''');
    
    await executor.runCustom('CREATE INDEX IF NOT EXISTS idx_logs_tracker ON tracker_logs (tracker_id)');
    await executor.runCustom('CREATE INDEX IF NOT EXISTS idx_logs_date ON tracker_logs (log_date)');

    // --- PRAKARAN EXTENSIONS ---
    await executor.runCustom('''
      CREATE TABLE IF NOT EXISTS prakarans (
        id TEXT PRIMARY KEY NOT NULL,
        name TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await executor.runCustom('''
      CREATE TABLE IF NOT EXISTS prakaran_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        prakaran_id TEXT NOT NULL,
        shabad_id TEXT NOT NULL,
        verse_id TEXT,
        title_gurmukhi TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (prakaran_id) REFERENCES prakarans (id) ON DELETE CASCADE
      )
    ''');

    await executor.runCustom('CREATE INDEX IF NOT EXISTS idx_prakaran_items_folder ON prakaran_items (prakaran_id)');
  }

  static Future<void> ensureColumns(QueryExecutor executor) async {
    try {
      final columns = await executor.runSelect('PRAGMA table_info(prakaran_items)', []);
      final hasVerseId = columns.any((c) => c['name'] == 'verse_id');
      if (!hasVerseId) {
        await executor.runCustom('ALTER TABLE prakaran_items ADD COLUMN verse_id TEXT');
      }
    } catch (_) {}
    // Sub-folders (parent_id) and predefined Prakarans (see PrakaranRepository.syncPresets):
    // preset_id = folder id in the JSON (or an Occasions-tab folder), preset_name = its
    // name as last received, preset_key = which JSON entry an item came from. Additive only.
    Future<void> addColumns(String table, List<String> wanted) async {
      final names = (await executor.runSelect('PRAGMA table_info($table)', [])).map((c) => c['name']).toSet();
      for (final column in wanted) {
        final def = column.contains(' ') ? column : '$column TEXT';
        if (!names.contains(def.split(' ').first)) await executor.runCustom('ALTER TABLE $table ADD COLUMN $def');
      }
    }

    // sort_order: set when the user drags rows (null = not moved yet).
    try {
      await addColumns('prakarans', ['parent_id', 'preset_id', 'preset_name', 'sort_order INTEGER']);
      await addColumns('prakaran_items', ['preset_key', 'sort_order INTEGER']);
      await executor.runCustom('CREATE INDEX IF NOT EXISTS idx_prakarans_parent ON prakarans (parent_id)');
      // Collections sync looks folders / items up by these (thousands of entries).
      await executor.runCustom('CREATE INDEX IF NOT EXISTS idx_prakarans_preset ON prakarans (preset_id)');
      await executor.runCustom('CREATE INDEX IF NOT EXISTS idx_prakaran_items_preset_key ON prakaran_items (preset_key)');
    } catch (_) {}
  }
}

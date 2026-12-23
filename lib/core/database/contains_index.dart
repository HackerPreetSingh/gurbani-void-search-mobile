/// The "contains" search index of the downloadable databases: an FTS5 trigram
/// table (verses_fts) over the initials columns of `verses`. Built by
/// bin/add_search_index.dart; used by search for "anywhere in the Tukk"
/// (LIKE '%…%') conditions when a database has it.
abstract final class ContainsIndex {
  static const table = 'verses_fts';
  static const columns = ['initials_pa', 'initials_en', 'first_letter_str'];

  /// Creates the (empty) index; fill it with [rebuildSql].
  static const createSql = '''
    CREATE VIRTUAL TABLE $table USING fts5(
      initials_pa, initials_en, first_letter_str,
      content='verses', content_rowid='id', tokenize='trigram'
    )
  ''';

  static const rebuildSql = "INSERT INTO $table($table) VALUES('rebuild')";

  /// Tiny query that fails when the table is missing or SQLite lacks FTS5 trigram.
  static const probeSql = "SELECT rowid FROM $table WHERE initials_en LIKE '%abc%' LIMIT 1";

  /// [condition] on `verses` (LIKE on [columns] only), answered by the index:
  /// the same Tukks, without reading every Tukk.
  static String match(String condition) => 'id IN (SELECT rowid FROM $table WHERE $condition)';
}

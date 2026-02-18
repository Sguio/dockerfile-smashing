require 'json'
require 'fileutils'
require 'sqlite3'

DB_PATH = '/smashing/data/scans.db'.freeze
PUBLIC_COUNTS_PATH = '/smashing/public/scan_counts.json'.freeze

FileUtils.mkdir_p(File.dirname(DB_PATH))

db = SQLite3::Database.new(DB_PATH)
db.results_as_hash = true

db.execute <<~SQL
  CREATE TABLE IF NOT EXISTS scans (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    ingredient_name TEXT NOT NULL,
    ingredient_count INTEGER NOT NULL DEFAULT 1,
    scanned_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
  )
SQL

existing_count = db.get_first_value('SELECT COUNT(*) FROM scans').to_i

if existing_count.zero?
  sample_rows = [
    ['Tomato', 4],
    ['Onion', 3],
    ['Garlic', 5],
    ['Basil', 2]
  ]

  sample_rows.each do |ingredient_name, ingredient_count|
    db.execute(
      'INSERT INTO scans (ingredient_name, ingredient_count) VALUES (?, ?)',
      [ingredient_name, ingredient_count]
    )
  end
end

def write_scan_count_snapshot(db)
  rows = db.execute(
    <<~SQL
      SELECT ingredient_name, SUM(ingredient_count) AS scan_count
      FROM scans
      GROUP BY ingredient_name
      ORDER BY ingredient_name ASC
    SQL
  )

  normalized = rows.map do |row|
    {
      ingredient_name: row['ingredient_name'],
      scan_count: row['scan_count']
    }
  end

  File.write(PUBLIC_COUNTS_PATH, JSON.pretty_generate(normalized))
end

write_scan_count_snapshot(db)

SCHEDULER.every '30s', first_in: 0 do
  write_scan_count_snapshot(db)
end

class AddFullTextSearchToBooks < ActiveRecord::Migration[7.2]
  def up
    # Add indexes for full-text search on title and description
    execute <<-SQL
      CREATE VIRTUAL TABLE IF NOT EXISTS books_fts USING fts5(
        id UNINDEXED,
        title,
        description,
        content='books',
        content_rowid='id'
      );
    SQL

    # Populate the FTS table with existing data
    execute <<-SQL
      INSERT INTO books_fts(id, title, description)
      SELECT id, title, description FROM books;
    SQL

    # Create triggers to keep the FTS table in sync with the books table
    execute <<-SQL
      CREATE TRIGGER books_ai AFTER INSERT ON books BEGIN
        INSERT INTO books_fts(id, title, description)
        VALUES (new.id, new.title, new.description);
      END;
    SQL

    execute <<-SQL
      CREATE TRIGGER books_ad AFTER DELETE ON books BEGIN
        DELETE FROM books_fts WHERE id = old.id;
      END;
    SQL

    execute <<-SQL
      CREATE TRIGGER books_au AFTER UPDATE ON books BEGIN
        DELETE FROM books_fts WHERE id = old.id;
        INSERT INTO books_fts(id, title, description)
        VALUES (new.id, new.title, new.description);
      END;
    SQL
  end

  def down
    # Drop triggers
    execute "DROP TRIGGER IF EXISTS books_ai;"
    execute "DROP TRIGGER IF EXISTS books_ad;"
    execute "DROP TRIGGER IF EXISTS books_au;"
    
    # Drop the FTS table
    execute "DROP TABLE IF EXISTS books_fts;"
  end
end
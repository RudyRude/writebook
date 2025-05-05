class CreateChapterSearchIndices < ActiveRecord::Migration[7.2]
  def change
    create_table :chapter_search_indices do |t|
      t.references :chapter, null: false, foreign_key: true
      t.references :book, null: false, foreign_key: true
      t.text :content, null: false
      t.datetime :indexed_at, null: false
      t.timestamps
    end

    # Create virtual FTS table for chapter content
    execute <<-SQL
      CREATE VIRTUAL TABLE IF NOT EXISTS chapters_fts USING fts5(
        id UNINDEXED,
        chapter_id UNINDEXED,
        book_id UNINDEXED,
        title,
        content,
        content='chapter_search_indices',
        content_rowid='id'
      );
    SQL

    # Create triggers to keep the FTS table in sync
    execute <<-SQL
      CREATE TRIGGER chapter_search_indices_ai AFTER INSERT ON chapter_search_indices BEGIN
        INSERT INTO chapters_fts(id, chapter_id, book_id, title, content)
        SELECT new.id, new.chapter_id, new.book_id, 
               (SELECT title FROM chapters WHERE id = new.chapter_id), 
               new.content;
      END;
    SQL

    execute <<-SQL
      CREATE TRIGGER chapter_search_indices_ad AFTER DELETE ON chapter_search_indices BEGIN
        DELETE FROM chapters_fts WHERE id = old.id;
      END;
    SQL

    execute <<-SQL
      CREATE TRIGGER chapter_search_indices_au AFTER UPDATE ON chapter_search_indices BEGIN
        DELETE FROM chapters_fts WHERE id = old.id;
        INSERT INTO chapters_fts(id, chapter_id, book_id, title, content)
        SELECT new.id, new.chapter_id, new.book_id, 
               (SELECT title FROM chapters WHERE id = new.chapter_id), 
               new.content;
      END;
    SQL
  end

  def down
    # Drop triggers
    execute "DROP TRIGGER IF EXISTS chapter_search_indices_ai;"
    execute "DROP TRIGGER IF EXISTS chapter_search_indices_ad;"
    execute "DROP TRIGGER IF EXISTS chapter_search_indices_au;"
    
    # Drop the FTS table
    execute "DROP TABLE IF EXISTS chapters_fts;"
    
    # Drop the main table
    drop_table :chapter_search_indices
  end
end
class ChapterSearchIndex < ApplicationRecord
  belongs_to :chapter
  belongs_to :book

  validates :content, presence: true
  validates :indexed_at, presence: true

  before_validation :set_indexed_at, on: :create

  # Class methods for searching
  class << self
    def index_chapter(chapter)
      # Get the chapter content from the file system
      content = chapter.content

      # Find or initialize a new index record
      index = find_or_initialize_by(chapter_id: chapter.id)
      index.book_id = chapter.book_id
      index.content = content
      index.save
    end

    def search(query, options = {})
      return [] if query.blank?

      # Default options
      options = {
        book_id: nil,
        limit: 20,
        offset: 0
      }.merge(options)

      # Build the SQL query
      sql = <<-SQL
        SELECT 
          chapters_fts.rowid,
          chapters_fts.chapter_id,
          chapters_fts.book_id,
          chapters_fts.title,
          snippet(chapters_fts, 2, '<mark>', '</mark>', '...', 10) AS snippet,
          bm25(chapters_fts) AS relevance
        FROM 
          chapters_fts
      SQL

      # Add book filter if specified
      if options[:book_id].present?
        sql += " WHERE chapters_fts.book_id = #{sanitize_sql(options[:book_id])}"
        sql += " AND chapters_fts MATCH ?"
      else
        sql += " WHERE chapters_fts MATCH ?"
      end

      # Add ordering and limits
      sql += " ORDER BY relevance LIMIT ? OFFSET ?"

      # Execute the query
      params = [query, options[:limit], options[:offset]]
      results = connection.execute(sanitize_sql_array([sql] + params))

      # Convert to array of hashes
      results.map do |row|
        {
          id: row['rowid'],
          chapter_id: row['chapter_id'],
          book_id: row['book_id'],
          title: row['title'],
          snippet: row['snippet'],
          relevance: row['relevance']
        }
      end
    end

    def reindex_all
      Chapter.find_each do |chapter|
        index_chapter(chapter)
      end
    end
  end

  private

  def set_indexed_at
    self.indexed_at = Time.current
  end
end
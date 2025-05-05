class SearchIndexingJob < ApplicationJob
  queue_as :default

  def perform(options = {})
    if options[:book_id].present?
      # Index a specific book
      book = Book.find_by(id: options[:book_id])
      index_book(book) if book
    elsif options[:chapter_id].present?
      # Index a specific chapter
      chapter = Chapter.find_by(id: options[:chapter_id])
      index_chapter(chapter) if chapter
    else
      # Index all content
      index_all
    end
  end

  private

  def index_all
    # Index all books
    Book.find_each do |book|
      index_book(book)
    end
  end

  def index_book(book)
    # Update book FTS index (handled by triggers)
    
    # Index all chapters in the book
    book.chapters.find_each do |chapter|
      index_chapter(chapter)
    end
  end

  def index_chapter(chapter)
    # Get chapter content
    content = chapter.content
    return if content.blank?

    # Create or update search index
    index = ChapterSearchIndex.find_or_initialize_by(chapter_id: chapter.id)
    index.book_id = chapter.book_id
    index.content = content
    index.indexed_at = Time.current
    index.save
  end
end
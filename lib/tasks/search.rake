namespace :search do
  desc "Reindex all books and chapters for search"
  task reindex: :environment do
    puts "Starting full search reindexing..."
    
    # Count items to be indexed
    book_count = Book.count
    chapter_count = Chapter.count
    puts "Found #{book_count} books and #{chapter_count} chapters to index"
    
    # Reindex books
    puts "Indexing books..."
    Book.find_each.with_index do |book, index|
      print "\rIndexing book #{index + 1}/#{book_count}"
      # Book metadata is indexed via database triggers
      
      # Reindex chapters
      book.chapters.find_each do |chapter|
        ChapterSearchIndex.index_chapter(chapter)
      end
    end
    
    puts "\nReindexing completed!"
  end
  
  desc "Reindex a specific book and its chapters"
  task :reindex_book, [:book_id] => :environment do |t, args|
    book_id = args[:book_id]
    
    if book_id.blank?
      puts "Error: Book ID is required"
      puts "Usage: rake search:reindex_book[book_id]"
      exit 1
    end
    
    book = Book.find_by(id: book_id)
    
    if book.nil?
      puts "Error: Book with ID #{book_id} not found"
      exit 1
    end
    
    puts "Reindexing book: #{book.title} (ID: #{book.id})"
    
    # Book metadata is indexed via database triggers
    
    # Reindex chapters
    chapter_count = book.chapters.count
    puts "Found #{chapter_count} chapters to index"
    
    book.chapters.find_each.with_index do |chapter, index|
      print "\rIndexing chapter #{index + 1}/#{chapter_count}"
      ChapterSearchIndex.index_chapter(chapter)
    end
    
    puts "\nReindexing completed!"
  end
  
  desc "Clear all search indices"
  task clear: :environment do
    puts "Clearing search indices..."
    
    # Clear chapter search indices
    ChapterSearchIndex.delete_all
    ActiveRecord::Base.connection.execute("DELETE FROM chapters_fts")
    
    # Rebuild book FTS index
    ActiveRecord::Base.connection.execute("DELETE FROM books_fts")
    ActiveRecord::Base.connection.execute("INSERT INTO books_fts(id, title, description) SELECT id, title, description FROM books")
    
    puts "Search indices cleared!"
  end
end
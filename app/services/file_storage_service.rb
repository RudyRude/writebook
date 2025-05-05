# frozen_string_literal: true

class FileStorageService
  class FileOperationError < StandardError; end

  BOOKS_ROOT = Rails.root.join('storage', 'books')

  def initialize
    ensure_storage_directory
  end

  # Book directory operations
  def book_directory(book)
    BOOKS_ROOT.join(book.uuid)
  end

  def ensure_book_directory(book)
    dir = book_directory(book)
    FileUtils.mkdir_p(dir) unless Dir.exist?(dir)
    FileUtils.mkdir_p(dir.join('chapters')) unless Dir.exist?(dir.join('chapters'))
    FileUtils.mkdir_p(dir.join('assets')) unless Dir.exist?(dir.join('assets'))
    dir
  end

  def book_metadata_path(book)
    book_directory(book).join('book.json')
  end

  def write_book_metadata(book)
    ensure_book_directory(book)
    metadata = {
      uuid: book.uuid,
      title: book.title,
      description: book.description,
      owner_id: book.owner_id,
      is_public: book.is_public,
      last_edited_at: book.last_edited_at,
      updated_at: book.updated_at
    }

    write_file(book_metadata_path(book), JSON.pretty_generate(metadata))
  end

  def read_book_metadata(book)
    path = book_metadata_path(book)
    return nil unless File.exist?(path)
    
    JSON.parse(read_file(path))
  rescue JSON::ParserError => e
    Rails.logger.error("Failed to parse book metadata: #{e.message}")
    nil
  end

  # Chapter file operations
  def chapter_path(chapter)
    book_directory(chapter.book).join('chapters', chapter.filename)
  end

  def write_chapter_content(chapter, content)
    ensure_book_directory(chapter.book)
    write_file(chapter_path(chapter), content)
  end

  def read_chapter_content(chapter)
    path = chapter_path(chapter)
    return nil unless File.exist?(path)
    
    read_file(path)
  end

  # Asset operations
  def asset_directory(book)
    book_directory(book).join('assets')
  end

  def store_asset(book, file, filename = nil)
    ensure_book_directory(book)
    
    # Generate a unique filename if not provided
    unless filename
      ext = File.extname(file.original_filename)
      filename = "#{SecureRandom.uuid}#{ext}"
    end
    
    path = asset_directory(book).join(filename)
    
    # Write the file
    File.open(path, 'wb') do |f|
      f.write(file.read)
    end
    
    # Return the relative path to the asset
    "assets/#{filename}"
  end

  def asset_path(book, filename)
    asset_directory(book).join(filename)
  end

  def asset_exists?(book, filename)
    File.exist?(asset_path(book, filename))
  end

  def delete_asset(book, filename)
    path = asset_path(book, filename)
    File.delete(path) if File.exist?(path)
  end

  # General file operations
  def write_file(path, content)
    # Write to a temporary file first to ensure atomic write
    temp_path = "#{path}.tmp"
    
    begin
      File.open(temp_path, 'w') do |f|
        f.write(content)
      end
      
      # Use FileUtils.mv for atomic rename
      FileUtils.mv(temp_path, path)
      true
    rescue => e
      Rails.logger.error("Failed to write file #{path}: #{e.message}")
      raise FileOperationError, "Failed to write file: #{e.message}"
    ensure
      # Clean up temp file if it still exists
      File.delete(temp_path) if File.exist?(temp_path)
    end
  end

  def read_file(path)
    File.read(path)
  rescue => e
    Rails.logger.error("Failed to read file #{path}: #{e.message}")
    raise FileOperationError, "Failed to read file: #{e.message}"
  end

  def delete_file(path)
    File.delete(path) if File.exist?(path)
    true
  rescue => e
    Rails.logger.error("Failed to delete file #{path}: #{e.message}")
    raise FileOperationError, "Failed to delete file: #{e.message}"
  end

  def ensure_directory(path)
    FileUtils.mkdir_p(path) unless Dir.exist?(path)
    true
  rescue => e
    Rails.logger.error("Failed to create directory #{path}: #{e.message}")
    raise FileOperationError, "Failed to create directory: #{e.message}"
  end

  private

  def ensure_storage_directory
    FileUtils.mkdir_p(BOOKS_ROOT) unless Dir.exist?(BOOKS_ROOT)
  end
end
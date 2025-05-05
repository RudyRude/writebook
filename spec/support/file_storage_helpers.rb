# frozen_string_literal: true

module FileStorageHelpers
  # Create a temporary test directory for file storage
  def setup_test_storage
    @test_storage_path = Rails.root.join('tmp', 'storage_test')
    FileUtils.mkdir_p(@test_storage_path)
    
    # Stub the BOOKS_ROOT constant to use our test directory
    allow(FileStorageService).to receive(:const_get).with(:BOOKS_ROOT).and_return(@test_storage_path)
    
    # Return the path for use in tests
    @test_storage_path
  end
  
  # Clean up the temporary test directory
  def cleanup_test_storage
    FileUtils.rm_rf(@test_storage_path) if @test_storage_path && Dir.exist?(@test_storage_path)
  end
  
  # Create a test file with content
  def create_test_file(path, content = "Test content")
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
    path
  end
  
  # Create a test chapter file
  def create_test_chapter_file(book, chapter, content = "# Test Chapter\n\nThis is a test chapter.")
    dir_path = File.join(@test_storage_path, book.uuid, 'chapters')
    FileUtils.mkdir_p(dir_path)
    file_path = File.join(dir_path, chapter.filename)
    File.write(file_path, content)
    file_path
  end
  
  # Create a test asset file
  def create_test_asset(book, filename, content = "test asset content")
    dir_path = File.join(@test_storage_path, book.uuid, 'assets')
    FileUtils.mkdir_p(dir_path)
    file_path = File.join(dir_path, filename)
    File.write(file_path, content)
    file_path
  end
end

RSpec.configure do |config|
  config.include FileStorageHelpers
  
  config.before(:each, :file_storage) do
    setup_test_storage
  end
  
  config.after(:each, :file_storage) do
    cleanup_test_storage
  end
end
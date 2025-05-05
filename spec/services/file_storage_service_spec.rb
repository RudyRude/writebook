# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FileStorageService, type: :service do
  let(:service) { FileStorageService.new }
  let(:book) { create(:book) }
  let(:chapter) { create(:chapter, book: book) }
  
  before do
    # Set up test storage for each test
    @test_storage_path = Rails.root.join('tmp', 'storage_test')
    FileUtils.mkdir_p(@test_storage_path)
    
    # Stub the BOOKS_ROOT constant
    allow(FileStorageService).to receive(:const_get).with(:BOOKS_ROOT).and_return(@test_storage_path)
  end
  
  after do
    # Clean up test storage after each test
    FileUtils.rm_rf(@test_storage_path) if Dir.exist?(@test_storage_path)
  end
  
  describe '#initialize' do
    it 'ensures the storage directory exists' do
      FileUtils.rm_rf(@test_storage_path)
      
      FileStorageService.new
      
      expect(Dir.exist?(@test_storage_path)).to be true
    end
  end
  
  describe '#book_directory' do
    it 'returns the correct directory path for a book' do
      expected_path = File.join(@test_storage_path, book.uuid)
      
      expect(service.book_directory(book)).to eq(expected_path)
    end
  end
  
  describe '#ensure_book_directory' do
    it 'creates the book directory if it does not exist' do
      dir = service.book_directory(book)
      FileUtils.rm_rf(dir) if Dir.exist?(dir)
      
      service.ensure_book_directory(book)
      
      expect(Dir.exist?(dir)).to be true
      expect(Dir.exist?(File.join(dir, 'chapters'))).to be true
      expect(Dir.exist?(File.join(dir, 'assets'))).to be true
    end
    
    it 'returns the directory path' do
      expect(service.ensure_book_directory(book)).to eq(service.book_directory(book))
    end
  end
  
  describe '#book_metadata_path' do
    it 'returns the correct path for book metadata' do
      expected_path = File.join(service.book_directory(book), 'book.json')
      
      expect(service.book_metadata_path(book)).to eq(expected_path)
    end
  end
  
  describe '#write_book_metadata' do
    it 'ensures the book directory exists' do
      dir = service.book_directory(book)
      FileUtils.rm_rf(dir) if Dir.exist?(dir)
      
      service.write_book_metadata(book)
      
      expect(Dir.exist?(dir)).to be true
    end
    
    it 'writes book metadata to a JSON file' do
      service.write_book_metadata(book)
      
      metadata_path = service.book_metadata_path(book)
      expect(File.exist?(metadata_path)).to be true
      
      metadata = JSON.parse(File.read(metadata_path))
      expect(metadata['uuid']).to eq(book.uuid)
      expect(metadata['title']).to eq(book.title)
    end
  end
  
  describe '#read_book_metadata' do
    it 'returns nil if metadata file does not exist' do
      expect(service.read_book_metadata(book)).to be_nil
    end
    
    it 'returns parsed JSON if metadata file exists' do
      metadata = {
        uuid: book.uuid,
        title: book.title,
        description: book.description
      }
      
      File.write(service.book_metadata_path(book), JSON.pretty_generate(metadata))
      
      result = service.read_book_metadata(book)
      expect(result).to be_a(Hash)
      expect(result['uuid']).to eq(book.uuid)
      expect(result['title']).to eq(book.title)
    end
    
    it 'returns nil and logs error if JSON is invalid' do
      File.write(service.book_metadata_path(book), 'invalid json')
      
      allow(Rails.logger).to receive(:error)
      expect(service.read_book_metadata(book)).to be_nil
      expect(Rails.logger).to have_received(:error).with(/Failed to parse book metadata/)
    end
  end
  
  describe '#chapter_path' do
    it 'returns the correct path for a chapter' do
      expected_path = File.join(service.book_directory(book), 'chapters', chapter.filename)
      
      expect(service.chapter_path(chapter)).to eq(expected_path)
    end
  end
  
  describe '#write_chapter_content' do
    let(:content) { "# Test Chapter\n\nThis is test content." }
    
    it 'ensures the book directory exists' do
      dir = service.book_directory(book)
      FileUtils.rm_rf(dir) if Dir.exist?(dir)
      
      service.write_chapter_content(chapter, content)
      
      expect(Dir.exist?(dir)).to be true
      expect(Dir.exist?(File.join(dir, 'chapters'))).to be true
    end
    
    it 'writes content to the chapter file' do
      service.write_chapter_content(chapter, content)
      
      chapter_path = service.chapter_path(chapter)
      expect(File.exist?(chapter_path)).to be true
      expect(File.read(chapter_path)).to eq(content)
    end
  end
  
  describe '#read_chapter_content' do
    let(:content) { "# Test Chapter\n\nThis is test content." }
    
    it 'returns nil if chapter file does not exist' do
      expect(service.read_chapter_content(chapter)).to be_nil
    end
    
    it 'returns file content if chapter file exists' do
      service.write_chapter_content(chapter, content)
      
      expect(service.read_chapter_content(chapter)).to eq(content)
    end
  end
  
  describe '#asset_directory' do
    it 'returns the correct directory path for book assets' do
      expected_path = File.join(service.book_directory(book), 'assets')
      
      expect(service.asset_directory(book)).to eq(expected_path)
    end
  end
  
  describe '#store_asset' do
    let(:file) do
      file = double('file')
      allow(file).to receive(:original_filename).and_return('test.jpg')
      allow(file).to receive(:read).and_return('test file content')
      file
    end
    
    it 'ensures the book directory exists' do
      dir = service.book_directory(book)
      FileUtils.rm_rf(dir) if Dir.exist?(dir)
      
      service.store_asset(book, file)
      
      expect(Dir.exist?(dir)).to be true
      expect(Dir.exist?(File.join(dir, 'assets'))).to be true
    end
    
    it 'generates a unique filename if not provided' do
      allow(SecureRandom).to receive(:uuid).and_return('test-uuid')
      
      result = service.store_asset(book, file)
      
      expect(result).to eq('assets/test-uuid.jpg')
      expect(File.exist?(File.join(service.asset_directory(book), 'test-uuid.jpg'))).to be true
    end
    
    it 'uses provided filename if specified' do
      result = service.store_asset(book, file, 'custom.jpg')
      
      expect(result).to eq('assets/custom.jpg')
      expect(File.exist?(File.join(service.asset_directory(book), 'custom.jpg'))).to be true
    end
    
    it 'writes file content to the asset file' do
      service.store_asset(book, file, 'test.jpg')
      
      asset_path = File.join(service.asset_directory(book), 'test.jpg')
      expect(File.exist?(asset_path)).to be true
      expect(File.read(asset_path)).to eq('test file content')
    end
  end
  
  describe '#asset_path' do
    it 'returns the correct path for an asset' do
      expected_path = File.join(service.asset_directory(book), 'test.jpg')
      
      expect(service.asset_path(book, 'test.jpg')).to eq(expected_path)
    end
  end
  
  describe '#asset_exists?' do
    it 'returns false if asset does not exist' do
      expect(service.asset_exists?(book, 'nonexistent.jpg')).to be false
    end
    
    it 'returns true if asset exists' do
      asset_path = File.join(service.asset_directory(book), 'test.jpg')
      FileUtils.mkdir_p(File.dirname(asset_path))
      File.write(asset_path, 'test content')
      
      expect(service.asset_exists?(book, 'test.jpg')).to be true
    end
  end
  
  describe '#delete_asset' do
    it 'does nothing if asset does not exist' do
      expect { service.delete_asset(book, 'nonexistent.jpg') }.not_to raise_error
    end
    
    it 'deletes the asset if it exists' do
      asset_path = File.join(service.asset_directory(book), 'test.jpg')
      FileUtils.mkdir_p(File.dirname(asset_path))
      File.write(asset_path, 'test content')
      
      service.delete_asset(book, 'test.jpg')
      
      expect(File.exist?(asset_path)).to be false
    end
  end
  
  describe '#write_file' do
    let(:path) { File.join(@test_storage_path, 'test.txt') }
    let(:content) { 'Test content' }
    
    it 'writes content to a file' do
      service.write_file(path, content)
      
      expect(File.exist?(path)).to be true
      expect(File.read(path)).to eq(content)
    end
    
    it 'creates a temporary file during write' do
      temp_path = "#{path}.tmp"
      
      expect(File).to receive(:open).with(temp_path, 'w').and_call_original
      expect(FileUtils).to receive(:mv).with(temp_path, path).and_call_original
      
      service.write_file(path, content)
    end
    
    it 'cleans up temporary file if it exists after error' do
      temp_path = "#{path}.tmp"
      
      allow(FileUtils).to receive(:mv).and_raise(StandardError.new('Test error'))
      
      expect { service.write_file(path, content) }.to raise_error(FileStorageService::FileOperationError)
      expect(File.exist?(temp_path)).to be false
    end
    
    it 'raises FileOperationError on failure' do
      allow(File).to receive(:open).and_raise(StandardError.new('Test error'))
      
      expect { service.write_file(path, content) }.to raise_error(FileStorageService::FileOperationError, /Failed to write file/)
    end
  end
  
  describe '#read_file' do
    let(:path) { File.join(@test_storage_path, 'test.txt') }
    let(:content) { 'Test content' }
    
    before do
      File.write(path, content)
    end
    
    it 'reads content from a file' do
      expect(service.read_file(path)).to eq(content)
    end
    
    it 'raises FileOperationError if file does not exist' do
      nonexistent_path = File.join(@test_storage_path, 'nonexistent.txt')
      
      expect { service.read_file(nonexistent_path) }.to raise_error(FileStorageService::FileOperationError, /Failed to read file/)
    end
  end
  
  describe '#delete_file' do
    let(:path) { File.join(@test_storage_path, 'test.txt') }
    
    it 'deletes a file if it exists' do
      File.write(path, 'Test content')
      
      service.delete_file(path)
      
      expect(File.exist?(path)).to be false
    end
    
    it 'does nothing if file does not exist' do
      expect { service.delete_file(path) }.not_to raise_error
      expect(service.delete_file(path)).to be true
    end
    
    it 'raises FileOperationError on failure' do
      allow(File).to receive(:delete).and_raise(StandardError.new('Test error'))
      
      expect { service.delete_file(path) }.to raise_error(FileStorageService::FileOperationError, /Failed to delete file/)
    end
  end
  
  describe '#ensure_directory' do
    let(:dir_path) { File.join(@test_storage_path, 'test_dir') }
    
    it 'creates a directory if it does not exist' do
      FileUtils.rm_rf(dir_path) if Dir.exist?(dir_path)
      
      service.ensure_directory(dir_path)
      
      expect(Dir.exist?(dir_path)).to be true
    end
    
    it 'does nothing if directory already exists' do
      FileUtils.mkdir_p(dir_path)
      
      expect { service.ensure_directory(dir_path) }.not_to raise_error
      expect(service.ensure_directory(dir_path)).to be true
    end
    
    it 'raises FileOperationError on failure' do
      allow(FileUtils).to receive(:mkdir_p).and_raise(StandardError.new('Test error'))
      
      expect { service.ensure_directory(dir_path) }.to raise_error(FileStorageService::FileOperationError, /Failed to create directory/)
    end
  end
end
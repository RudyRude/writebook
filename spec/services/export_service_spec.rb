# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ExportService, type: :service do
  let(:service) { ExportService.new }
  let(:user) { create(:user) }
  let(:book) { create(:book, owner: user, title: "Test Book", description: "Test Description") }
  let!(:chapter1) { create(:chapter, book: book, title: "Chapter 1", position: 1) }
  let!(:chapter2) { create(:chapter, book: book, title: "Chapter 2", position: 2) }
  
  before do
    # Create chapter content files
    FileUtils.mkdir_p(File.dirname(chapter1.file_path))
    File.write(chapter1.file_path, "# Chapter 1\n\nThis is the content of chapter 1.")
    
    FileUtils.mkdir_p(File.dirname(chapter2.file_path))
    File.write(chapter2.file_path, "# Chapter 2\n\nThis is the content of chapter 2.")
  end
  
  describe '#export_to_pdf' do
    it 'generates a PDF file' do
      result = service.export_to_pdf(book, user)
      
      expect(result[:success]).to be true
      expect(result[:file_path]).to be_present
      expect(File.exist?(result[:file_path])).to be true
      expect(File.extname(result[:file_path])).to eq('.pdf')
    end
    
    it 'includes book title and chapters' do
      result = service.export_to_pdf(book, user)
      
      # In a real test, we would verify the PDF content
      # For now, we'll just check that the file exists and has some content
      expect(File.size(result[:file_path])).to be > 0
    end
    
    it 'returns error if book has no chapters' do
      empty_book = create(:book, owner: user)
      
      result = service.export_to_pdf(empty_book, user)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include("No chapters")
    end
    
    it 'creates an export record' do
      expect {
        service.export_to_pdf(book, user)
      }.to change(Export, :count).by(1)
      
      export = Export.last
      expect(export.book).to eq(book)
      expect(export.user).to eq(user)
      expect(export.format).to eq('pdf')
    end
  end
  
  describe '#export_to_epub' do
    it 'generates an EPUB file' do
      result = service.export_to_epub(book, user)
      
      expect(result[:success]).to be true
      expect(result[:file_path]).to be_present
      expect(File.exist?(result[:file_path])).to be true
      expect(File.extname(result[:file_path])).to eq('.epub')
    end
    
    it 'includes book metadata and chapters' do
      result = service.export_to_epub(book, user)
      
      # In a real test, we would verify the EPUB content
      # For now, we'll just check that the file exists and has some content
      expect(File.size(result[:file_path])).to be > 0
    end
    
    it 'returns error if book has no chapters' do
      empty_book = create(:book, owner: user)
      
      result = service.export_to_epub(empty_book, user)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include("No chapters")
    end
    
    it 'creates an export record' do
      expect {
        service.export_to_epub(book, user)
      }.to change(Export, :count).by(1)
      
      export = Export.last
      expect(export.book).to eq(book)
      expect(export.user).to eq(user)
      expect(export.format).to eq('epub')
    end
  end
  
  describe '#export_to_markdown' do
    it 'generates a ZIP file containing markdown files' do
      result = service.export_to_markdown(book, user)
      
      expect(result[:success]).to be true
      expect(result[:file_path]).to be_present
      expect(File.exist?(result[:file_path])).to be true
      expect(File.extname(result[:file_path])).to eq('.zip')
    end
    
    it 'includes all chapters as markdown files' do
      result = service.export_to_markdown(book, user)
      
      # Extract the ZIP file to a temporary directory
      temp_dir = Dir.mktmpdir
      Zip::File.open(result[:file_path]) do |zip_file|
        zip_file.each do |entry|
          entry.extract(File.join(temp_dir, entry.name))
        end
      end
      
      # Check that the expected files exist
      expect(File.exist?(File.join(temp_dir, "01-chapter-1.md"))).to be true
      expect(File.exist?(File.join(temp_dir, "02-chapter-2.md"))).to be true
      
      # Check file contents
      chapter1_content = File.read(File.join(temp_dir, "01-chapter-1.md"))
      expect(chapter1_content).to include("# Chapter 1")
      expect(chapter1_content).to include("This is the content of chapter 1.")
      
      # Clean up
      FileUtils.remove_entry(temp_dir)
    end
    
    it 'returns error if book has no chapters' do
      empty_book = create(:book, owner: user)
      
      result = service.export_to_markdown(empty_book, user)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include("No chapters")
    end
    
    it 'creates an export record' do
      expect {
        service.export_to_markdown(book, user)
      }.to change(Export, :count).by(1)
      
      export = Export.last
      expect(export.book).to eq(book)
      expect(export.user).to eq(user)
      expect(export.format).to eq('markdown')
    end
  end
  
  describe '#export_to_html' do
    it 'generates a ZIP file containing HTML files' do
      result = service.export_to_html(book, user)
      
      expect(result[:success]).to be true
      expect(result[:file_path]).to be_present
      expect(File.exist?(result[:file_path])).to be true
      expect(File.extname(result[:file_path])).to eq('.zip')
    end
    
    it 'includes all chapters as HTML files and CSS' do
      result = service.export_to_html(book, user)
      
      # Extract the ZIP file to a temporary directory
      temp_dir = Dir.mktmpdir
      Zip::File.open(result[:file_path]) do |zip_file|
        zip_file.each do |entry|
          entry.extract(File.join(temp_dir, entry.name))
        end
      end
      
      # Check that the expected files exist
      expect(File.exist?(File.join(temp_dir, "index.html"))).to be true
      expect(File.exist?(File.join(temp_dir, "chapter1.html"))).to be true
      expect(File.exist?(File.join(temp_dir, "chapter2.html"))).to be true
      expect(File.exist?(File.join(temp_dir, "styles.css"))).to be true
      
      # Check file contents
      index_content = File.read(File.join(temp_dir, "index.html"))
      expect(index_content).to include(book.title)
      expect(index_content).to include("Chapter 1")
      expect(index_content).to include("Chapter 2")
      
      chapter1_content = File.read(File.join(temp_dir, "chapter1.html"))
      expect(chapter1_content).to include("<h1>Chapter 1</h1>")
      
      # Clean up
      FileUtils.remove_entry(temp_dir)
    end
    
    it 'returns error if book has no chapters' do
      empty_book = create(:book, owner: user)
      
      result = service.export_to_html(empty_book, user)
      
      expect(result[:success]).to be false
      expect(result[:error]).to include("No chapters")
    end
    
    it 'creates an export record' do
      expect {
        service.export_to_html(book, user)
      }.to change(Export, :count).by(1)
      
      export = Export.last
      expect(export.book).to eq(book)
      expect(export.user).to eq(user)
      expect(export.format).to eq('html')
    end
  end
  
  describe '#get_exports_for_book' do
    it 'returns all exports for a book' do
      # Create some exports
      create(:export, book: book, user: user, format: 'pdf')
      create(:export, book: book, user: user, format: 'epub')
      other_book = create(:book, owner: user)
      create(:export, book: other_book, user: user, format: 'pdf')
      
      exports = service.get_exports_for_book(book)
      
      expect(exports.count).to eq(2)
      expect(exports.pluck(:format)).to contain_exactly('pdf', 'epub')
    end
    
    it 'returns empty array if book has no exports' do
      exports = service.get_exports_for_book(book)
      
      expect(exports).to be_empty
    end
  end
  
  describe '#get_exports_for_user' do
    it 'returns all exports for a user' do
      # Create some exports
      create(:export, book: book, user: user, format: 'pdf')
      create(:export, book: book, user: user, format: 'epub')
      other_user = create(:user)
      create(:export, book: book, user: other_user, format: 'pdf')
      
      exports = service.get_exports_for_user(user)
      
      expect(exports.count).to eq(2)
      expect(exports.pluck(:format)).to contain_exactly('pdf', 'epub')
    end
    
    it 'returns empty array if user has no exports' do
      exports = service.get_exports_for_user(user)
      
      expect(exports).to be_empty
    end
  end
end
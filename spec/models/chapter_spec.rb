# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Chapter, type: :model do
  describe 'validations' do
    it { should validate_presence_of(:title) }
    it { should validate_presence_of(:position) }
    it { should validate_uniqueness_of(:position).scoped_to(:book_id) }
    it { should validate_presence_of(:filename) }
    it { should validate_uniqueness_of(:filename).scoped_to(:book_id) }
  end

  describe 'associations' do
    it { should belong_to(:book) }
  end

  describe 'callbacks' do
    describe 'before_validation' do
      it 'sets default position on create' do
        book = create(:book)
        create(:chapter, book: book, position: 1)
        chapter = build(:chapter, book: book, position: nil)
        
        chapter.valid?
        
        expect(chapter.position).to eq(2)
      end
      
      it 'ensures filename on create' do
        chapter = build(:chapter, filename: nil, title: 'Test Chapter', position: 3)
        
        chapter.valid?
        
        expect(chapter.filename).to eq('03-test-chapter.md')
      end
    end
    
    it 'updates book last_edited_at after save' do
      book = create(:book)
      original_time = 1.day.ago
      book.update_column(:last_edited_at, original_time)
      
      create(:chapter, book: book)
      
      expect(book.reload.last_edited_at).to be > original_time
    end
    
    it 'updates search index after save' do
      chapter = build(:chapter)
      expect(chapter).to receive(:update_search_index)
      chapter.save
    end
    
    describe 'after_destroy' do
      it 'reorders positions of remaining chapters' do
        book = create(:book)
        chapter1 = create(:chapter, book: book, position: 1)
        chapter2 = create(:chapter, book: book, position: 2)
        chapter3 = create(:chapter, book: book, position: 3)
        
        chapter2.destroy
        
        expect(chapter3.reload.position).to eq(2)
        expect(chapter1.reload.position).to eq(1)
      end
      
      it 'removes chapter from search index' do
        chapter = create(:chapter)
        expect(chapter).to receive(:remove_from_search_index)
        chapter.destroy
      end
    end
  end

  describe 'scopes' do
    describe '.ordered' do
      it 'returns chapters ordered by position' do
        book = create(:book)
        chapter3 = create(:chapter, book: book, position: 3)
        chapter1 = create(:chapter, book: book, position: 1)
        chapter2 = create(:chapter, book: book, position: 2)
        
        ordered_chapters = book.chapters.ordered
        
        expect(ordered_chapters).to eq([chapter1, chapter2, chapter3])
      end
    end
  end

  describe '#content' do
    let(:chapter) { create(:chapter) }
    
    it 'returns empty string if file does not exist', :file_storage do
      expect(chapter.content).to eq('')
    end
    
    it 'returns file content if file exists', :file_storage do
      content = "# Test Chapter\n\nThis is test content."
      create_test_chapter_file(chapter.book, chapter, content)
      
      expect(chapter.content).to eq(content)
    end
  end

  describe '#update_content', :file_storage do
    let(:chapter) { create(:chapter) }
    let(:content) { "# Updated Content\n\nThis is updated content." }
    
    it 'creates directory if it does not exist' do
      dir_path = File.dirname(chapter.file_path)
      FileUtils.rm_rf(dir_path) if Dir.exist?(dir_path)
      
      chapter.update_content(content)
      
      expect(Dir.exist?(dir_path)).to be true
    end
    
    it 'writes content to file' do
      chapter.update_content(content)
      
      expect(File.exist?(chapter.file_path)).to be true
      expect(File.read(chapter.file_path)).to eq(content)
    end
    
    it 'updates book last_edited_at' do
      book = chapter.book
      original_time = 1.day.ago
      book.update_column(:last_edited_at, original_time)
      
      chapter.update_content(content)
      
      expect(book.reload.last_edited_at).to be > original_time
    end
    
    it 'schedules search index update' do
      expect(SearchIndexingJob).to receive(:perform_later).with(chapter_id: chapter.id)
      
      chapter.update_content(content)
    end
    
    it 'returns true on success' do
      expect(chapter.update_content(content)).to be true
    end
    
    it 'returns false and logs error on failure' do
      allow(File).to receive(:open).and_raise(StandardError.new("Test error"))
      allow(Rails.logger).to receive(:error)
      
      expect(chapter.update_content(content)).to be false
      expect(Rails.logger).to have_received(:error).with(/Failed to update chapter content: Test error/)
    end
  end

  describe '#file_path' do
    it 'returns the correct path' do
      chapter = create(:chapter)
      expected_path = Rails.root.join('storage', 'books', chapter.book.uuid, 'chapters', chapter.filename)
      
      expect(chapter.file_path).to eq(expected_path)
    end
  end

  describe '#move_up' do
    let(:book) { create(:book) }
    let!(:chapter1) { create(:chapter, book: book, position: 1) }
    let!(:chapter2) { create(:chapter, book: book, position: 2) }
    let!(:chapter3) { create(:chapter, book: book, position: 3) }
    
    it 'swaps position with the previous chapter' do
      chapter2.move_up
      
      expect(chapter1.reload.position).to eq(2)
      expect(chapter2.reload.position).to eq(1)
      expect(chapter3.reload.position).to eq(3)
    end
    
    it 'does nothing if already at the top' do
      chapter1.move_up
      
      expect(chapter1.reload.position).to eq(1)
      expect(chapter2.reload.position).to eq(2)
      expect(chapter3.reload.position).to eq(3)
    end
  end

  describe '#move_down' do
    let(:book) { create(:book) }
    let!(:chapter1) { create(:chapter, book: book, position: 1) }
    let!(:chapter2) { create(:chapter, book: book, position: 2) }
    let!(:chapter3) { create(:chapter, book: book, position: 3) }
    
    it 'swaps position with the next chapter' do
      chapter2.move_down
      
      expect(chapter1.reload.position).to eq(1)
      expect(chapter2.reload.position).to eq(3)
      expect(chapter3.reload.position).to eq(2)
    end
    
    it 'does nothing if already at the bottom' do
      chapter3.move_down
      
      expect(chapter1.reload.position).to eq(1)
      expect(chapter2.reload.position).to eq(2)
      expect(chapter3.reload.position).to eq(3)
    end
  end
end
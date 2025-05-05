# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SearchService, type: :service do
  let(:service) { SearchService.new }
  let(:user) { create(:user) }
  let!(:book1) { create(:book, owner: user, title: "Ruby Programming", description: "A book about Ruby") }
  let!(:book2) { create(:book, owner: user, title: "Python Basics", description: "Learn Python programming") }
  let!(:book3) { create(:book, owner: user, title: "JavaScript Advanced", description: "Advanced JS techniques") }
  let!(:chapter1) { create(:chapter, book: book1, title: "Introduction to Ruby") }
  let!(:chapter2) { create(:chapter, book: book1, title: "Ruby Classes") }
  let!(:chapter3) { create(:chapter, book: book2, title: "Python Functions") }
  
  before do
    # Create chapter content files
    FileUtils.mkdir_p(File.dirname(chapter1.file_path))
    File.write(chapter1.file_path, "Ruby is a dynamic, open source programming language with a focus on simplicity and productivity.")
    
    FileUtils.mkdir_p(File.dirname(chapter2.file_path))
    File.write(chapter2.file_path, "Ruby classes are the blueprint from which individual objects are created.")
    
    FileUtils.mkdir_p(File.dirname(chapter3.file_path))
    File.write(chapter3.file_path, "Python functions are defined using the def keyword.")
    
    # Create search indices
    allow_any_instance_of(ChapterSearchIndex).to receive(:update_index).and_return(true)
    create(:chapter_search_index, chapter: chapter1, content: File.read(chapter1.file_path))
    create(:chapter_search_index, chapter: chapter2, content: File.read(chapter2.file_path))
    create(:chapter_search_index, chapter: chapter3, content: File.read(chapter3.file_path))
  end
  
  describe '#search_books' do
    it 'returns books matching the query in title' do
      results = service.search_books('Ruby', user)
      
      expect(results).to include(book1)
      expect(results).not_to include(book2, book3)
    end
    
    it 'returns books matching the query in description' do
      results = service.search_books('programming', user)
      
      expect(results).to include(book1, book2)
      expect(results).not_to include(book3)
    end
    
    it 'limits results to books accessible by the user' do
      other_user = create(:user)
      private_book = create(:book, owner: other_user, title: "Ruby Secrets", is_public: false)
      
      results = service.search_books('Ruby', user)
      
      expect(results).to include(book1)
      expect(results).not_to include(private_book)
    end
    
    it 'includes public books in search results' do
      other_user = create(:user)
      public_book = create(:book, owner: other_user, title: "Ruby Gems", is_public: true)
      
      results = service.search_books('Ruby', user)
      
      expect(results).to include(book1, public_book)
    end
    
    it 'returns empty array for blank query' do
      results = service.search_books('', user)
      
      expect(results).to be_empty
    end
    
    it 'returns empty array for nil query' do
      results = service.search_books(nil, user)
      
      expect(results).to be_empty
    end
  end
  
  describe '#search_chapters' do
    it 'returns chapters matching the query in title' do
      results = service.search_chapters('Ruby', user)
      
      expect(results).to include(chapter1, chapter2)
      expect(results).not_to include(chapter3)
    end
    
    it 'returns chapters matching the query in content' do
      results = service.search_chapters('dynamic', user)
      
      expect(results).to include(chapter1)
      expect(results).not_to include(chapter2, chapter3)
    end
    
    it 'limits results to chapters in books accessible by the user' do
      other_user = create(:user)
      private_book = create(:book, owner: other_user, title: "Private Book", is_public: false)
      private_chapter = create(:chapter, book: private_book, title: "Ruby Private")
      
      results = service.search_chapters('Ruby', user)
      
      expect(results).to include(chapter1, chapter2)
      expect(results).not_to include(private_chapter)
    end
    
    it 'includes chapters from public books in search results' do
      other_user = create(:user)
      public_book = create(:book, owner: other_user, title: "Public Book", is_public: true)
      public_chapter = create(:chapter, book: public_book, title: "Ruby Public")
      
      # Create search index for the public chapter
      create(:chapter_search_index, chapter: public_chapter, content: "Ruby public content")
      
      results = service.search_chapters('Ruby', user)
      
      expect(results).to include(chapter1, chapter2, public_chapter)
    end
    
    it 'returns empty array for blank query' do
      results = service.search_chapters('', user)
      
      expect(results).to be_empty
    end
    
    it 'returns empty array for nil query' do
      results = service.search_chapters(nil, user)
      
      expect(results).to be_empty
    end
  end
  
  describe '#search_all' do
    it 'returns combined results from books and chapters' do
      results = service.search_all('Ruby', user)
      
      expect(results[:books]).to include(book1)
      expect(results[:chapters]).to include(chapter1, chapter2)
    end
    
    it 'returns empty results for blank query' do
      results = service.search_all('', user)
      
      expect(results[:books]).to be_empty
      expect(results[:chapters]).to be_empty
    end
    
    it 'returns empty results for nil query' do
      results = service.search_all(nil, user)
      
      expect(results[:books]).to be_empty
      expect(results[:chapters]).to be_empty
    end
  end
  
  describe '#highlight_matches' do
    it 'highlights matches in text' do
      text = "Ruby is a programming language"
      highlighted = service.highlight_matches(text, "Ruby")
      
      expect(highlighted).to include('<span class="highlight">Ruby</span>')
    end
    
    it 'handles multiple matches' do
      text = "Ruby is a programming language. Ruby is dynamic."
      highlighted = service.highlight_matches(text, "Ruby")
      
      expect(highlighted.scan('<span class="highlight">Ruby</span>').length).to eq(2)
    end
    
    it 'handles case-insensitive matches' do
      text = "Ruby is a programming language"
      highlighted = service.highlight_matches(text, "ruby")
      
      expect(highlighted).to include('<span class="highlight">Ruby</span>')
    end
    
    it 'returns original text if no matches' do
      text = "Ruby is a programming language"
      highlighted = service.highlight_matches(text, "Python")
      
      expect(highlighted).to eq(text)
    end
    
    it 'returns original text for blank query' do
      text = "Ruby is a programming language"
      highlighted = service.highlight_matches(text, "")
      
      expect(highlighted).to eq(text)
    end
    
    it 'returns original text for nil query' do
      text = "Ruby is a programming language"
      highlighted = service.highlight_matches(text, nil)
      
      expect(highlighted).to eq(text)
    end
  end
end
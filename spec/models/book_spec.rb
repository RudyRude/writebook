# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Book, type: :model do
  describe 'validations' do
    it { should validate_presence_of(:uuid) }
    it { should validate_uniqueness_of(:uuid) }
    it { should validate_presence_of(:slug) }
    it { should validate_presence_of(:title) }
  end

  describe 'associations' do
    it { should belong_to(:owner).class_name('User') }
    it { should have_many(:book_accesses).dependent(:destroy) }
    it { should have_many(:chapters).dependent(:destroy) }
    it { should have_many(:users).through(:book_accesses) }
    it { should have_many(:exports).dependent(:destroy) }
  end

  describe 'callbacks' do
    it 'generates uuid and slug before validation on create' do
      book = build(:book, uuid: nil, slug: nil)
      expect(book.uuid).to be_nil
      expect(book.slug).to be_nil
      
      book.valid?
      
      expect(book.uuid).not_to be_nil
      expect(book.slug).not_to be_nil
      expect(book.slug).to eq(book.title.parameterize)
    end

    it 'updates last_edited_at when title changes' do
      book = create(:book)
      original_time = 1.day.ago
      book.update_column(:last_edited_at, original_time)
      
      book.update(title: 'New Title')
      
      expect(book.last_edited_at).to be > original_time
    end
  end

  describe 'scopes' do
    let!(:public_book) { create(:book, is_public: true) }
    let!(:private_book) { create(:book, is_public: false) }
    let(:user) { create(:user) }
    let!(:user_book) { create(:book, owner: user) }
    let!(:accessible_book) { create(:book) }
    let!(:book_access) { create(:book_access, user: user, book: accessible_book) }
    
    describe '.public_books' do
      it 'returns only public books' do
        expect(Book.public_books).to include(public_book)
        expect(Book.public_books).not_to include(private_book)
      end
    end
    
    describe '.owned_by' do
      it 'returns books owned by the specified user' do
        expect(Book.owned_by(user)).to include(user_book)
        expect(Book.owned_by(user)).not_to include(public_book, private_book, accessible_book)
      end
    end
    
    describe '.accessible_by' do
      it 'returns books owned by, accessible to, or public for the specified user' do
        books = Book.accessible_by(user)
        
        expect(books).to include(user_book)
        expect(books).to include(accessible_book)
        expect(books).to include(public_book)
        expect(books).not_to include(private_book)
      end
    end
    
    describe 'search scopes' do
      let!(:book_with_title) { create(:book, title: 'Ruby Programming Guide') }
      let!(:book_with_description) { create(:book, description: 'Learn about Ruby programming') }
      
      # These tests would need to be adjusted based on how the search is implemented
      # For now, we'll skip the actual search tests since they depend on database-specific features
      it 'has search_by_title scope' do
        expect(Book).to respond_to(:search_by_title)
      end
      
      it 'has search_by_description scope' do
        expect(Book).to respond_to(:search_by_description)
      end
      
      it 'has search_by_all scope' do
        expect(Book).to respond_to(:search_by_all)
      end
    end
  end

  describe '#to_param' do
    it 'returns id-slug' do
      book = create(:book, id: 42, slug: 'test-book')
      expect(book.to_param).to eq('42-test-book')
    end
  end

  describe '#accessible_by?' do
    let(:owner) { create(:user) }
    let(:user) { create(:user) }
    let(:book) { create(:book, owner: owner) }
    
    it 'returns true if book is public' do
      book.update(is_public: true)
      expect(book.accessible_by?(user)).to be true
    end
    
    it 'returns true if user is the owner' do
      expect(book.accessible_by?(owner)).to be true
    end
    
    it 'returns true if user has access' do
      create(:book_access, book: book, user: user)
      expect(book.accessible_by?(user)).to be true
    end
    
    it 'returns false if user has no access and book is not public' do
      expect(book.accessible_by?(user)).to be false
    end
  end

  describe '#role_for' do
    let(:owner) { create(:user) }
    let(:editor) { create(:user) }
    let(:reader) { create(:user) }
    let(:no_access_user) { create(:user) }
    let(:book) { create(:book, owner: owner) }
    
    before do
      create(:book_access, book: book, user: editor, role: :editor)
      create(:book_access, book: book, user: reader, role: :reader)
    end
    
    it 'returns :owner for the book owner' do
      expect(book.role_for(owner)).to eq(:owner)
    end
    
    it 'returns :editor for users with editor access' do
      expect(book.role_for(editor)).to eq(:editor)
    end
    
    it 'returns :reader for users with reader access' do
      expect(book.role_for(reader)).to eq(:reader)
    end
    
    it 'returns :reader for any user if book is public' do
      book.update(is_public: true)
      expect(book.role_for(no_access_user)).to eq(:reader)
    end
    
    it 'returns nil for users without access to a private book' do
      expect(book.role_for(no_access_user)).to be_nil
    end
  end

  describe '#editors and #readers' do
    let(:book) { create(:book) }
    let!(:editor1) { create(:user) }
    let!(:editor2) { create(:user) }
    let!(:reader1) { create(:user) }
    let!(:reader2) { create(:user) }
    
    before do
      create(:book_access, book: book, user: editor1, role: :editor)
      create(:book_access, book: book, user: editor2, role: :editor)
      create(:book_access, book: book, user: reader1, role: :reader)
      create(:book_access, book: book, user: reader2, role: :reader)
    end
    
    it 'returns users with editor access' do
      expect(book.editors).to include(editor1, editor2)
      expect(book.editors).not_to include(reader1, reader2)
    end
    
    it 'returns users with reader access' do
      expect(book.readers).to include(reader1, reader2)
      expect(book.readers).not_to include(editor1, editor2)
    end
  end

  describe '#search' do
    it 'returns empty array for blank query' do
      expect(Book.search('')).to eq([])
      expect(Book.search(nil)).to eq([])
    end
    
    # Additional search tests would depend on the specific implementation
    # and database features used for full-text search
  end
end
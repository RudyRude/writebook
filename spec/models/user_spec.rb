# frozen_string_literal: true

require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'validations' do
    it { should validate_presence_of(:username) }
    it { should validate_uniqueness_of(:username).case_insensitive }
    it { should validate_presence_of(:email) }
    it { should validate_uniqueness_of(:email).case_insensitive }
  end

  describe 'associations' do
    it { should have_many(:books).with_foreign_key(:owner_id).dependent(:destroy) }
    it { should have_many(:book_accesses).dependent(:destroy) }
    it { should have_many(:accessible_books).through(:book_accesses).source(:book) }
    it { should have_many(:exports).dependent(:destroy) }
    it { should have_many(:export_templates).dependent(:destroy) }
  end

  describe 'callbacks' do
    it 'sets default admin status to false' do
      user = build(:user, is_admin: nil)
      user.save
      expect(user.is_admin).to be false
    end
  end

  describe '#admin?' do
    it 'returns true if user is an admin' do
      admin = create(:user, :admin)
      expect(admin.admin?).to be true
    end

    it 'returns false if user is not an admin' do
      user = create(:user, is_admin: false)
      expect(user.admin?).to be false
    end
  end

  describe '#all_books' do
    let(:user) { create(:user) }
    let!(:owned_books) { create_list(:book, 2, owner: user) }
    let!(:accessible_book) { create(:book) }
    let!(:book_access) { create(:book_access, user: user, book: accessible_book) }
    let!(:inaccessible_book) { create(:book) }

    it 'returns books owned by the user and books they have access to' do
      books = user.all_books
      
      expect(books).to include(*owned_books)
      expect(books).to include(accessible_book)
      expect(books).not_to include(inaccessible_book)
    end
    
    it 'returns distinct books' do
      # Create another access to the same book (this shouldn't duplicate the book in results)
      create(:book_access, user: user, book: accessible_book, role: :editor)
      
      books = user.all_books
      expect(books.count).to eq(3) # 2 owned + 1 accessible
    end
  end
end
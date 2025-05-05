# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BookAccess, type: :model do
  describe 'validations' do
    it { should validate_presence_of(:role) }
    
    it 'validates uniqueness of user_id scoped to book_id' do
      book_access = create(:book_access)
      duplicate = build(:book_access, user: book_access.user, book: book_access.book)
      
      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:user_id]).to include("already has access to this book")
    end
    
    describe 'user_cannot_be_owner validation' do
      let(:user) { create(:user) }
      let(:book) { create(:book, owner: user) }
      
      it 'prevents creating access for the book owner' do
        book_access = build(:book_access, user: user, book: book)
        
        expect(book_access).not_to be_valid
        expect(book_access.errors[:user]).to include("is already the owner of this book")
      end
      
      it 'allows creating access for non-owners' do
        other_user = create(:user)
        book_access = build(:book_access, user: other_user, book: book)
        
        expect(book_access).to be_valid
      end
    end
  end

  describe 'associations' do
    it { should belong_to(:book) }
    it { should belong_to(:user) }
  end

  describe 'enums' do
    it { should define_enum_for(:role).with_values(reader: 0, editor: 1) }
  end

  describe 'callbacks' do
    let(:book_access) { build(:book_access) }
    
    it 'calls broadcast_access_granted after create' do
      expect(book_access).to receive(:broadcast_access_granted)
      book_access.save
    end
    
    it 'calls broadcast_access_revoked after destroy' do
      book_access.save
      expect(book_access).to receive(:broadcast_access_revoked)
      book_access.destroy
    end
  end

  describe 'scopes' do
    let!(:editor_access) { create(:book_access, role: :editor) }
    let!(:reader_access) { create(:book_access, role: :reader) }
    
    describe '.editors' do
      it 'returns book accesses with editor role' do
        expect(BookAccess.editors).to include(editor_access)
        expect(BookAccess.editors).not_to include(reader_access)
      end
    end
    
    describe '.readers' do
      it 'returns book accesses with reader role' do
        expect(BookAccess.readers).to include(reader_access)
        expect(BookAccess.readers).not_to include(editor_access)
      end
    end
  end
end
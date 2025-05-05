# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Books", type: :system do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  
  before do
    driven_by(:selenium_chrome_headless)
  end
  
  describe "Book listing" do
    let!(:owned_book) { create(:book, owner: user, title: "My Owned Book") }
    let!(:accessible_book) { create(:book, owner: other_user, title: "Accessible Book") }
    let!(:inaccessible_book) { create(:book, owner: other_user, title: "Inaccessible Book") }
    
    before do
      create(:book_access, book: accessible_book, user: user, role: :reader)
      system_sign_in(user)
      visit books_path
    end
    
    it "displays owned books" do
      within("#owned-books") do
        expect(page).to have_content(owned_book.title)
      end
    end
    
    it "displays accessible books" do
      within("#accessible-books") do
        expect(page).to have_content(accessible_book.title)
      end
    end
    
    it "does not display inaccessible books" do
      expect(page).not_to have_content(inaccessible_book.title)
    end
    
    it "has a link to create a new book" do
      expect(page).to have_link("New Book", href: new_book_path)
    end
  end
  
  describe "Book creation" do
    before do
      system_sign_in(user)
      visit new_book_path
    end
    
    context "with valid inputs" do
      it "creates a new book" do
        fill_in "Title", with: "My New Book"
        fill_in "Description", with: "This is a test book description"
        check "Public"
        
        expect {
          click_button "Create Book"
        }.to change(Book, :count).by(1)
        
        expect(page).to have_content("Book was successfully created")
        expect(page).to have_content("My New Book")
        expect(page).to have_content("This is a test book description")
      end
    end
    
    context "with invalid inputs" do
      it "shows validation errors" do
        fill_in "Title", with: ""
        
        expect {
          click_button "Create Book"
        }.not_to change(Book, :count)
        
        expect(page).to have_content("Title can't be blank")
      end
    end
  end
  
  describe "Book viewing" do
    let!(:book) { create(:book, owner: user, title: "Test Book", description: "Test Description") }
    let!(:chapters) do
      [
        create(:chapter, book: book, title: "Chapter 1", position: 1),
        create(:chapter, book: book, title: "Chapter 2", position: 2)
      ]
    end
    
    before do
      system_sign_in(user)
      visit book_path(book)
    end
    
    it "displays book details" do
      expect(page).to have_content(book.title)
      expect(page).to have_content(book.description)
    end
    
    it "displays chapters" do
      expect(page).to have_content("Chapter 1")
      expect(page).to have_content("Chapter 2")
    end
    
    it "has links to edit the book" do
      expect(page).to have_link("Edit", href: edit_book_path(book))
    end
    
    it "has links to manage access" do
      expect(page).to have_link("Manage Access", href: access_control_book_path(book))
    end
  end
  
  describe "Book editing" do
    let!(:book) { create(:book, owner: user, title: "Original Title", description: "Original Description") }
    
    before do
      system_sign_in(user)
      visit edit_book_path(book)
    end
    
    it "updates book details" do
      fill_in "Title", with: "Updated Title"
      fill_in "Description", with: "Updated Description"
      
      click_button "Update Book"
      
      expect(page).to have_content("Book was successfully updated")
      expect(page).to have_content("Updated Title")
      expect(page).to have_content("Updated Description")
    end
    
    it "shows validation errors for invalid inputs" do
      fill_in "Title", with: ""
      
      click_button "Update Book"
      
      expect(page).to have_content("Title can't be blank")
    end
  end
  
  describe "Book deletion" do
    let!(:book) { create(:book, owner: user) }
    
    before do
      system_sign_in(user)
      visit book_path(book)
    end
    
    it "deletes the book" do
      expect {
        click_link "Delete"
        # Handle confirmation dialog
        page.driver.browser.switch_to.alert.accept
      }.to change(Book, :count).by(-1)
      
      expect(page).to have_content("Book was successfully deleted")
      expect(current_path).to eq(books_path)
    end
  end
  
  describe "Access control" do
    let!(:book) { create(:book, owner: user) }
    let!(:editor_user) { create(:user, username: "editor_user") }
    let!(:reader_user) { create(:user, username: "reader_user") }
    let!(:new_user) { create(:user, username: "new_user") }
    
    before do
      create(:book_access, book: book, user: editor_user, role: :editor)
      create(:book_access, book: book, user: reader_user, role: :reader)
      
      system_sign_in(user)
      visit access_control_book_path(book)
    end
    
    it "displays current access list" do
      expect(page).to have_content(editor_user.username)
      expect(page).to have_content(reader_user.username)
      expect(page).to have_content("Editor")
      expect(page).to have_content("Reader")
    end
    
    it "allows granting access to new users" do
      select new_user.username, from: "user_id"
      select "Reader", from: "role"
      
      expect {
        click_button "Grant Access"
      }.to change(BookAccess, :count).by(1)
      
      expect(page).to have_content("Access granted to #{new_user.username}")
      expect(page).to have_content(new_user.username)
    end
    
    it "allows changing access roles" do
      within("#access-#{reader_user.id}") do
        select "Editor", from: "role"
        click_button "Change"
      end
      
      expect(page).to have_content("Access role changed for #{reader_user.username}")
      
      # Reload the page to see the changes
      visit access_control_book_path(book)
      
      within("#access-#{reader_user.id}") do
        expect(page).to have_select("role", selected: "Editor")
      end
    end
    
    it "allows revoking access" do
      within("#access-#{reader_user.id}") do
        expect {
          click_link "Revoke"
          # Handle confirmation dialog
          page.driver.browser.switch_to.alert.accept
        }.to change(BookAccess, :count).by(-1)
      end
      
      expect(page).to have_content("Access revoked from #{reader_user.username}")
      expect(page).not_to have_css("#access-#{reader_user.id}")
    end
  end
  
  describe "Access restrictions" do
    let!(:owner_book) { create(:book, owner: user, title: "Owner Book") }
    let!(:editor_book) { create(:book, owner: other_user, title: "Editor Book") }
    let!(:reader_book) { create(:book, owner: other_user, title: "Reader Book") }
    let!(:public_book) { create(:book, :public, owner: other_user, title: "Public Book") }
    
    before do
      create(:book_access, book: editor_book, user: user, role: :editor)
      create(:book_access, book: reader_book, user: user, role: :reader)
      system_sign_in(user)
    end
    
    it "allows viewing books with reader access" do
      visit book_path(reader_book)
      expect(page).to have_content(reader_book.title)
    end
    
    it "allows viewing public books" do
      visit book_path(public_book)
      expect(page).to have_content(public_book.title)
    end
    
    it "allows editing books with editor access" do
      visit edit_book_path(editor_book)
      expect(page).to have_content("Editing Book")
      
      fill_in "Title", with: "Updated Editor Book"
      click_button "Update Book"
      
      expect(page).to have_content("Book was successfully updated")
      expect(page).to have_content("Updated Editor Book")
    end
    
    it "prevents editing books with reader access" do
      expect {
        visit edit_book_path(reader_book)
      }.to raise_error(ActionController::RoutingError)
    end
    
    it "prevents access control for non-owners" do
      expect {
        visit access_control_book_path(editor_book)
      }.to raise_error(ActionController::RoutingError)
    end
  end
end
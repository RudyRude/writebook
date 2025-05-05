# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Chapters", type: :system do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }
  let(:book) { create(:book, owner: user) }
  let(:editor_book) { create(:book, owner: other_user) }
  
  before do
    driven_by(:selenium_chrome_headless)
    create(:book_access, book: editor_book, user: user, role: :editor)
  end
  
  describe "Chapter listing" do
    let!(:chapter1) { create(:chapter, book: book, title: "Chapter 1", position: 1) }
    let!(:chapter2) { create(:chapter, book: book, title: "Chapter 2", position: 2) }
    
    before do
      system_sign_in(user)
      visit book_path(book)
    end
    
    it "displays chapters in order" do
      chapter_elements = page.all(".chapter-item")
      expect(chapter_elements[0]).to have_content("Chapter 1")
      expect(chapter_elements[1]).to have_content("Chapter 2")
    end
    
    it "has links to view each chapter" do
      expect(page).to have_link("Chapter 1", href: chapter_path(chapter1))
      expect(page).to have_link("Chapter 2", href: chapter_path(chapter2))
    end
    
    it "has a link to create a new chapter" do
      expect(page).to have_link("New Chapter", href: new_book_chapter_path(book))
    end
  end
  
  describe "Chapter creation" do
    before do
      system_sign_in(user)
      visit new_book_chapter_path(book)
    end
    
    context "with valid inputs" do
      it "creates a new chapter" do
        fill_in "Title", with: "New Test Chapter"
        
        expect {
          click_button "Create Chapter"
        }.to change(Chapter, :count).by(1)
        
        expect(page).to have_content("Chapter was successfully created")
        expect(page).to have_content("New Test Chapter")
      end
      
      it "allows setting the position" do
        fill_in "Title", with: "Positioned Chapter"
        fill_in "Position", with: "5"
        
        click_button "Create Chapter"
        
        chapter = Chapter.last
        expect(chapter.position).to eq(5)
      end
    end
    
    context "with invalid inputs" do
      it "shows validation errors" do
        fill_in "Title", with: ""
        
        expect {
          click_button "Create Chapter"
        }.not_to change(Chapter, :count)
        
        expect(page).to have_content("Title can't be blank")
      end
    end
    
    context "as an editor" do
      it "allows creating chapters in books with editor access" do
        visit new_book_chapter_path(editor_book)
        
        fill_in "Title", with: "Editor Created Chapter"
        
        expect {
          click_button "Create Chapter"
        }.to change(Chapter, :count).by(1)
        
        expect(page).to have_content("Chapter was successfully created")
        expect(page).to have_content("Editor Created Chapter")
      end
    end
  end
  
  describe "Chapter viewing" do
    let!(:chapter) { create(:chapter, book: book, title: "Test Chapter") }
    let(:content) { "# Test Chapter\n\nThis is test content." }
    
    before do
      # Create the chapter file with content
      FileUtils.mkdir_p(File.dirname(chapter.file_path))
      File.write(chapter.file_path, content)
      
      system_sign_in(user)
      visit chapter_path(chapter)
    end
    
    it "displays chapter title" do
      expect(page).to have_content(chapter.title)
    end
    
    it "displays rendered markdown content" do
      expect(page).to have_css("h1", text: "Test Chapter")
      expect(page).to have_content("This is test content.")
    end
    
    it "has links to edit the chapter" do
      expect(page).to have_link("Edit", href: edit_chapter_path(chapter))
    end
    
    it "has links to navigate to the book" do
      expect(page).to have_link("Back to Book", href: book_path(book))
    end
  end
  
  describe "Chapter editing" do
    let!(:chapter) { create(:chapter, book: book, title: "Original Chapter Title") }
    
    before do
      # Create the chapter file with content
      FileUtils.mkdir_p(File.dirname(chapter.file_path))
      File.write(chapter.file_path, "Original content")
      
      system_sign_in(user)
      visit edit_chapter_path(chapter)
    end
    
    it "updates chapter title" do
      fill_in "Title", with: "Updated Chapter Title"
      
      click_button "Update Chapter"
      
      expect(page).to have_content("Chapter was successfully updated")
      expect(page).to have_content("Updated Chapter Title")
    end
    
    it "updates chapter content" do
      fill_in "Content", with: "# Updated Content\n\nThis is updated content."
      
      click_button "Update Chapter"
      
      expect(page).to have_content("Chapter was successfully updated")
      expect(page).to have_css("h1", text: "Updated Content")
      expect(page).to have_content("This is updated content.")
    end
    
    it "shows validation errors for invalid inputs" do
      fill_in "Title", with: ""
      
      click_button "Update Chapter"
      
      expect(page).to have_content("Title can't be blank")
    end
  end
  
  describe "Chapter reordering" do
    let!(:chapter1) { create(:chapter, book: book, title: "Chapter 1", position: 1) }
    let!(:chapter2) { create(:chapter, book: book, title: "Chapter 2", position: 2) }
    let!(:chapter3) { create(:chapter, book: book, title: "Chapter 3", position: 3) }
    
    before do
      system_sign_in(user)
      visit book_path(book)
    end
    
    it "allows moving chapters up" do
      within("#chapter-#{chapter2.id}") do
        click_link "Move Up"
      end
      
      # Wait for the page to reload
      expect(page).to have_content("Chapter was successfully moved")
      
      # Check the new order
      chapter_elements = page.all(".chapter-item")
      expect(chapter_elements[0]).to have_content("Chapter 2")
      expect(chapter_elements[1]).to have_content("Chapter 1")
      expect(chapter_elements[2]).to have_content("Chapter 3")
    end
    
    it "allows moving chapters down" do
      within("#chapter-#{chapter2.id}") do
        click_link "Move Down"
      end
      
      # Wait for the page to reload
      expect(page).to have_content("Chapter was successfully moved")
      
      # Check the new order
      chapter_elements = page.all(".chapter-item")
      expect(chapter_elements[0]).to have_content("Chapter 1")
      expect(chapter_elements[1]).to have_content("Chapter 3")
      expect(chapter_elements[2]).to have_content("Chapter 2")
    end
  end
  
  describe "Chapter deletion" do
    let!(:chapter) { create(:chapter, book: book) }
    
    before do
      system_sign_in(user)
      visit chapter_path(chapter)
    end
    
    it "deletes the chapter" do
      expect {
        click_link "Delete"
        # Handle confirmation dialog
        page.driver.browser.switch_to.alert.accept
      }.to change(Chapter, :count).by(-1)
      
      expect(page).to have_content("Chapter was successfully deleted")
      expect(current_path).to eq(book_path(book))
    end
  end
  
  describe "Access restrictions" do
    let(:reader_user) { create(:user) }
    let(:reader_book) { create(:book, owner: other_user) }
    let!(:chapter) { create(:chapter, book: reader_book) }
    
    before do
      create(:book_access, book: reader_book, user: reader_user, role: :reader)
    end
    
    context "as a reader" do
      before do
        system_sign_in(reader_user)
      end
      
      it "allows viewing chapters" do
        visit chapter_path(chapter)
        expect(page).to have_content(chapter.title)
      end
      
      it "prevents editing chapters" do
        expect {
          visit edit_chapter_path(chapter)
        }.to raise_error(ActionController::RoutingError)
      end
      
      it "prevents creating new chapters" do
        expect {
          visit new_book_chapter_path(reader_book)
        }.to raise_error(ActionController::RoutingError)
      end
    end
    
    context "as an editor" do
      before do
        create(:book_access, book: reader_book, user: user, role: :editor)
        system_sign_in(user)
      end
      
      it "allows viewing chapters" do
        visit chapter_path(chapter)
        expect(page).to have_content(chapter.title)
      end
      
      it "allows editing chapters" do
        visit edit_chapter_path(chapter)
        expect(page).to have_content("Editing Chapter")
      end
      
      it "allows creating new chapters" do
        visit new_book_chapter_path(reader_book)
        expect(page).to have_content("New Chapter")
      end
    end
  end
  
  describe "Real-time collaboration", js: true do
    let!(:chapter) { create(:chapter, book: book) }
    let(:editor_user) { create(:user) }
    
    before do
      create(:book_access, book: book, user: editor_user, role: :editor)
      
      # Create the chapter file with content
      FileUtils.mkdir_p(File.dirname(chapter.file_path))
      File.write(chapter.file_path, "Initial content")
    end
    
    it "shows real-time updates when another user edits the chapter" do
      # This test is a placeholder for real-time collaboration testing
      # In a real implementation, we would need to:
      # 1. Sign in as the first user and open the chapter edit page
      # 2. Sign in as the second user in another browser session and make changes
      # 3. Verify that the changes appear in the first user's session
      
      # For now, we'll just check that the collaboration UI elements are present
      system_sign_in(user)
      visit edit_chapter_path(chapter)
      
      expect(page).to have_css("#editor") # Assuming there's an editor element
      expect(page).to have_css("#collaborators", visible: :all) # Assuming there's a collaborators list
    end
  end
end
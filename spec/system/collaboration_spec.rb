# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Real-time Collaboration", type: :system, js: true do
  let(:owner) { create(:user, username: "book_owner") }
  let(:editor) { create(:user, username: "editor_user") }
  let(:book) { create(:book, owner: owner, title: "Collaborative Book") }
  let!(:chapter) { create(:chapter, book: book, title: "Collaborative Chapter") }
  
  before do
    driven_by(:selenium_chrome_headless)
    
    # Create the chapter file with content
    FileUtils.mkdir_p(File.dirname(chapter.file_path))
    File.write(chapter.file_path, "# Original Content\n\nThis is the original content.")
    
    # Give editor access to the book
    create(:book_access, book: book, user: editor, role: :editor)
  end
  
  describe "Presence Indicators" do
    it "shows when another user is viewing the same chapter" do
      # Open two browser sessions
      Capybara.using_session(:owner) do
        system_sign_in(owner)
        visit chapter_path(chapter)
      end
      
      Capybara.using_session(:editor) do
        system_sign_in(editor)
        visit chapter_path(chapter)
        
        # Wait for presence to be detected
        sleep(2)
      end
      
      # Check that the owner can see the editor is present
      Capybara.using_session(:owner) do
        expect(page).to have_css(".presence-indicator")
        expect(page).to have_content(editor.username)
      end
      
      # Check that the editor can see the owner is present
      Capybara.using_session(:editor) do
        expect(page).to have_css(".presence-indicator")
        expect(page).to have_content(owner.username)
      end
    end
  end
  
  describe "Collaborative Editing" do
    it "shows real-time updates when another user edits the chapter" do
      # Open two browser sessions for editing
      Capybara.using_session(:owner) do
        system_sign_in(owner)
        visit edit_chapter_path(chapter)
        
        # Wait for editor to load
        expect(page).to have_css("#editor")
      end
      
      Capybara.using_session(:editor) do
        system_sign_in(editor)
        visit edit_chapter_path(chapter)
        
        # Wait for editor to load
        expect(page).to have_css("#editor")
        
        # Make changes to the editor
        page.execute_script("document.querySelector('#editor').value = '# Modified by Editor\\n\\nThis content was modified by the editor.'")
        
        # Trigger change event to broadcast changes
        page.execute_script("document.querySelector('#editor').dispatchEvent(new Event('input'))")
        
        # Wait for changes to be broadcast
        sleep(2)
      end
      
      # Check that the owner can see the editor's changes
      Capybara.using_session(:owner) do
        editor_content = page.evaluate_script("document.querySelector('#editor').value")
        expect(editor_content).to include("Modified by Editor")
        expect(editor_content).to include("This content was modified by the editor.")
      end
    end
    
    it "handles concurrent edits without conflicts" do
      # Open two browser sessions for editing
      Capybara.using_session(:owner) do
        system_sign_in(owner)
        visit edit_chapter_path(chapter)
        
        # Wait for editor to load
        expect(page).to have_css("#editor")
      end
      
      Capybara.using_session(:editor) do
        system_sign_in(editor)
        visit edit_chapter_path(chapter)
        
        # Wait for editor to load
        expect(page).to have_css("#editor")
      end
      
      # Make concurrent changes
      Capybara.using_session(:owner) do
        # Change the title
        page.execute_script("document.querySelector('#editor').value = document.querySelector('#editor').value.replace('# Original Content', '# Title Changed by Owner')")
        page.execute_script("document.querySelector('#editor').dispatchEvent(new Event('input'))")
        sleep(1)
      end
      
      Capybara.using_session(:editor) do
        # Change the body text
        page.execute_script("document.querySelector('#editor').value = document.querySelector('#editor').value.replace('This is the original content.', 'This content was modified by the editor.')")
        page.execute_script("document.querySelector('#editor').dispatchEvent(new Event('input'))")
        sleep(1)
      end
      
      # Check that both changes are visible to both users
      Capybara.using_session(:owner) do
        sleep(2) # Wait for changes to sync
        editor_content = page.evaluate_script("document.querySelector('#editor').value")
        expect(editor_content).to include("Title Changed by Owner")
        expect(editor_content).to include("This content was modified by the editor.")
      end
      
      Capybara.using_session(:editor) do
        sleep(2) # Wait for changes to sync
        editor_content = page.evaluate_script("document.querySelector('#editor').value")
        expect(editor_content).to include("Title Changed by Owner")
        expect(editor_content).to include("This content was modified by the editor.")
      end
    end
  end
  
  describe "Cursor and Selection Sharing" do
    it "shows other users' cursors and selections" do
      # Open two browser sessions for editing
      Capybara.using_session(:owner) do
        system_sign_in(owner)
        visit edit_chapter_path(chapter)
        
        # Wait for editor to load
        expect(page).to have_css("#editor")
      end
      
      Capybara.using_session(:editor) do
        system_sign_in(editor)
        visit edit_chapter_path(chapter)
        
        # Wait for editor to load
        expect(page).to have_css("#editor")
        
        # Set cursor position
        page.execute_script("document.querySelector('#editor').setSelectionRange(10, 20)")
        page.execute_script("document.querySelector('#editor').dispatchEvent(new Event('select'))")
        
        # Wait for cursor position to be broadcast
        sleep(2)
      end
      
      # Check that the owner can see the editor's cursor
      Capybara.using_session(:owner) do
        expect(page).to have_css(".remote-cursor")
        expect(page).to have_css(".remote-selection")
      end
    end
  end
  
  describe "Chat Functionality" do
    it "allows users to chat while collaborating" do
      # Open two browser sessions for editing
      Capybara.using_session(:owner) do
        system_sign_in(owner)
        visit edit_chapter_path(chapter)
        
        # Wait for editor and chat to load
        expect(page).to have_css("#editor")
        expect(page).to have_css("#collaboration-chat")
      end
      
      Capybara.using_session(:editor) do
        system_sign_in(editor)
        visit edit_chapter_path(chapter)
        
        # Wait for editor and chat to load
        expect(page).to have_css("#editor")
        expect(page).to have_css("#collaboration-chat")
        
        # Send a chat message
        fill_in "chat-message", with: "Hello, I'm making some edits!"
        click_button "Send"
        
        # Wait for message to be sent
        sleep(1)
      end
      
      # Check that the owner received the chat message
      Capybara.using_session(:owner) do
        expect(page).to have_css(".chat-message")
        expect(page).to have_content("Hello, I'm making some edits!")
        expect(page).to have_content(editor.username)
        
        # Reply to the message
        fill_in "chat-message", with: "Great! I'm reviewing your changes."
        click_button "Send"
        
        # Wait for message to be sent
        sleep(1)
      end
      
      # Check that the editor received the reply
      Capybara.using_session(:editor) do
        expect(page).to have_css(".chat-message", count: 2)
        expect(page).to have_content("Great! I'm reviewing your changes.")
        expect(page).to have_content(owner.username)
      end
    end
  end
  
  describe "Version History" do
    it "records version history during collaborative editing" do
      # Open two browser sessions for editing
      Capybara.using_session(:owner) do
        system_sign_in(owner)
        visit edit_chapter_path(chapter)
        
        # Wait for editor to load
        expect(page).to have_css("#editor")
        
        # Make a change and save
        page.execute_script("document.querySelector('#editor').value = '# First Edit\\n\\nThis is the first edit by the owner.'")
        click_button "Save"
        
        # Wait for save to complete
        expect(page).to have_content("Chapter was successfully updated")
        sleep(2)
      end
      
      Capybara.using_session(:editor) do
        system_sign_in(editor)
        visit edit_chapter_path(chapter)
        
        # Wait for editor to load
        expect(page).to have_css("#editor")
        
        # Make another change and save
        page.execute_script("document.querySelector('#editor').value = '# Second Edit\\n\\nThis is the second edit by the editor.'")
        click_button "Save"
        
        # Wait for save to complete
        expect(page).to have_content("Chapter was successfully updated")
        sleep(2)
      end
      
      # Check version history
      Capybara.using_session(:owner) do
        visit chapter_path(chapter)
        click_link "Version History"
        
        # Check that both versions are listed
        expect(page).to have_content("Version 1")
        expect(page).to have_content("Version 2")
        expect(page).to have_content(owner.username)
        expect(page).to have_content(editor.username)
        
        # View a previous version
        within("#version-1") do
          click_link "View"
        end
        
        # Check that the previous version content is displayed
        expect(page).to have_content("First Edit")
        expect(page).to have_content("This is the first edit by the owner.")
      end
    end
  end
end
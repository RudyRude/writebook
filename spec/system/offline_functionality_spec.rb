# frozen_string_literal: true

require 'rails_helper'

RSpec.describe "Offline Functionality", type: :system, js: true do
  let(:user) { create(:user) }
  let(:book) { create(:book, owner: user) }
  let!(:chapter) { create(:chapter, book: book) }
  
  before do
    driven_by(:selenium_chrome_headless)
    
    # Create the chapter file with content
    FileUtils.mkdir_p(File.dirname(chapter.file_path))
    File.write(chapter.file_path, "# Original Content\n\nThis is the original content.")
    
    system_sign_in(user)
  end
  
  describe "Service Worker" do
    it "registers a service worker" do
      visit root_path
      
      # Wait for service worker to register
      sleep(2)
      
      # Check if service worker is registered
      registered = page.evaluate_script("navigator.serviceWorker.controller !== null")
      expect(registered).to be true
    end
  end
  
  describe "Offline Editing" do
    before do
      # Visit the chapter edit page
      visit edit_chapter_path(chapter)
      
      # Wait for the page to load
      expect(page).to have_content(chapter.title)
      
      # Wait for the editor to load
      expect(page).to have_css("#editor")
    end
    
    it "saves changes locally when offline" do
      # Simulate going offline
      page.execute_script("window.dispatchEvent(new Event('offline'))")
      
      # Make changes to the editor
      page.execute_script("document.querySelector('#editor').value = '# Modified Content\\n\\nThis content was modified while offline.'")
      
      # Save the changes
      click_button "Save"
      
      # Check that the offline indicator is shown
      expect(page).to have_css(".offline-indicator")
      expect(page).to have_content("Changes saved locally")
      
      # Simulate going back online
      page.execute_script("window.dispatchEvent(new Event('online'))")
      
      # Check that the sync indicator is shown
      expect(page).to have_css(".sync-indicator")
      expect(page).to have_content("Syncing changes")
      
      # Wait for sync to complete
      sleep(2)
      
      # Check that the sync completed indicator is shown
      expect(page).to have_content("Changes synced")
      
      # Reload the page to verify changes were saved
      visit edit_chapter_path(chapter)
      
      # Check that the changes were saved
      editor_content = page.evaluate_script("document.querySelector('#editor').value")
      expect(editor_content).to include("Modified Content")
      expect(editor_content).to include("This content was modified while offline.")
    end
    
    it "handles conflicts when syncing" do
      # Simulate another user making changes
      original_content = File.read(chapter.file_path)
      File.write(chapter.file_path, "# Content Changed By Another User\n\nThis content was changed by another user.")
      
      # Simulate going offline
      page.execute_script("window.dispatchEvent(new Event('offline'))")
      
      # Make changes to the editor
      page.execute_script("document.querySelector('#editor').value = '# Modified Content\\n\\nThis content was modified while offline.'")
      
      # Save the changes
      click_button "Save"
      
      # Simulate going back online
      page.execute_script("window.dispatchEvent(new Event('online'))")
      
      # Wait for conflict detection
      sleep(2)
      
      # Check that the conflict resolution dialog is shown
      expect(page).to have_css(".conflict-dialog")
      expect(page).to have_content("Conflict detected")
      
      # Choose to keep local changes
      within(".conflict-dialog") do
        click_button "Keep My Changes"
      end
      
      # Wait for sync to complete
      sleep(2)
      
      # Check that the sync completed indicator is shown
      expect(page).to have_content("Changes synced")
      
      # Reload the page to verify changes were saved
      visit edit_chapter_path(chapter)
      
      # Check that the local changes were saved
      editor_content = page.evaluate_script("document.querySelector('#editor').value")
      expect(editor_content).to include("Modified Content")
      expect(editor_content).to include("This content was modified while offline.")
    end
  end
  
  describe "Offline Reading" do
    it "caches book content for offline reading" do
      # Visit the book page to cache it
      visit book_path(book)
      
      # Wait for caching to complete
      sleep(2)
      
      # Simulate going offline
      page.execute_script("window.dispatchEvent(new Event('offline'))")
      
      # Navigate to the chapter
      click_link chapter.title
      
      # Check that the chapter content is displayed
      expect(page).to have_content("Original Content")
      expect(page).to have_content("This is the original content.")
      
      # Check that the offline indicator is shown
      expect(page).to have_css(".offline-indicator")
    end
  end
  
  describe "Offline First-time Load" do
    it "shows offline page when accessing uncached content offline" do
      # Simulate going offline
      page.execute_script("window.dispatchEvent(new Event('offline'))")
      
      # Try to access a page that hasn't been cached
      uncached_book = create(:book, owner: user, title: "Uncached Book")
      visit book_path(uncached_book)
      
      # Check that the offline page is displayed
      expect(page).to have_content("You are offline")
      expect(page).to have_content("This content is not available offline")
    end
  end
  
  describe "Background Sync" do
    it "syncs changes when coming back online" do
      # Visit the chapter edit page
      visit edit_chapter_path(chapter)
      
      # Wait for the editor to load
      expect(page).to have_css("#editor")
      
      # Simulate going offline
      page.execute_script("window.dispatchEvent(new Event('offline'))")
      
      # Make changes to the editor
      page.execute_script("document.querySelector('#editor').value = '# Background Sync Test\\n\\nThis content will be synced in the background.'")
      
      # Save the changes
      click_button "Save"
      
      # Navigate away from the page
      visit book_path(book)
      
      # Simulate going back online
      page.execute_script("window.dispatchEvent(new Event('online'))")
      
      # Wait for background sync to complete
      sleep(3)
      
      # Check that the changes were saved to the server
      chapter_content = File.read(chapter.file_path)
      expect(chapter_content).to include("Background Sync Test")
      expect(chapter_content).to include("This content will be synced in the background.")
    end
  end
end
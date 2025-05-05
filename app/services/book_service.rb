# frozen_string_literal: true

class BookService
  attr_reader :file_storage_service, :collaboration_service

  def initialize
    @file_storage_service = FileStorageService.new
    @collaboration_service = CollaborationService.new
  end

  # Book operations
  def create_book(params, user)
    book = Book.new(params)
    book.owner = user
    
    Book.transaction do
      if book.save
        # Create the book directory and metadata file
        @file_storage_service.ensure_book_directory(book)
        @file_storage_service.write_book_metadata(book)
        
        # Create an initial chapter
        create_chapter(book, {
          title: 'Introduction',
          position: 1
        }, user)
        
        return book
      end
    end
    
    nil
  rescue => e
    Rails.logger.error("Failed to create book: #{e.message}")
    nil
  end

  def update_book(book, params, user)
    old_title = book.title
    
    Book.transaction do
      if book.update(params)
        # Update the book metadata file
        @file_storage_service.write_book_metadata(book)
        
        # Broadcast the update
        @collaboration_service.broadcast_book_update(book, user)
        
        return book
      end
    end
    
    nil
  rescue => e
    Rails.logger.error("Failed to update book: #{e.message}")
    nil
  end

  def delete_book(book, user)
    Book.transaction do
      # Delete all chapters
      book.chapters.each do |chapter|
        delete_chapter(chapter, user)
      end
      
      # Delete the book
      if book.destroy
        # Delete the book directory
        FileUtils.rm_rf(@file_storage_service.book_directory(book))
        return true
      end
    end
    
    false
  rescue => e
    Rails.logger.error("Failed to delete book: #{e.message}")
    false
  end

  # Chapter operations
  def create_chapter(book, params, user)
    chapter = book.chapters.new(params)
    
    Book.transaction do
      if chapter.save
        # Create the chapter file
        @file_storage_service.write_chapter_content(chapter, "# #{chapter.title}\n\nStart writing here...")
        
        # Broadcast the creation
        @collaboration_service.broadcast_chapter_creation(chapter, user)
        
        return chapter
      end
    end
    
    nil
  rescue => e
    Rails.logger.error("Failed to create chapter: #{e.message}")
    nil
  end

  def update_chapter(chapter, params, user)
    old_position = chapter.position
    position_changed = params[:position] && params[:position].to_i != old_position
    
    Book.transaction do
      if chapter.update(params)
        # Broadcast the update
        if position_changed
          @collaboration_service.broadcast_chapter_move(chapter, user, old_position)
        else
          @collaboration_service.broadcast_chapter_update(chapter, user)
        end
        
        return chapter
      end
    end
    
    nil
  rescue => e
    Rails.logger.error("Failed to update chapter: #{e.message}")
    nil
  end

  def update_chapter_content(chapter, content, user, client_version = nil)
    # Check if we need to increment the version
    should_increment_version = true
    
    # If client version is provided, check if it matches the current version
    if client_version.present?
      current_version = chapter.version || 1
      client_version = client_version.to_i
      
      # Only increment if client version matches or is higher than current version
      should_increment_version = client_version >= current_version
    end
    
    # Update the chapter file
    if @file_storage_service.write_chapter_content(chapter, content)
      # Increment version if needed
      if should_increment_version
        chapter.increment!(:version)
      end
      
      # Broadcast the update
      @collaboration_service.broadcast_chapter_content_update(chapter, user)
      return true
    end
    
    false
  rescue => e
    Rails.logger.error("Failed to update chapter content: #{e.message}")
    false
  end

  def delete_chapter(chapter, user)
    Book.transaction do
      # Delete the chapter file
      @file_storage_service.delete_file(@file_storage_service.chapter_path(chapter))
      
      # Broadcast the deletion
      @collaboration_service.broadcast_chapter_deletion(chapter, user)
      
      # Delete the chapter
      chapter.destroy
      
      return true
    end
    
    false
  rescue => e
    Rails.logger.error("Failed to delete chapter: #{e.message}")
    false
  end

  # Access control operations
  def grant_access(book, user, role, current_user)
    # Check if the user already has access
    existing_access = BookAccess.find_by(book: book, user: user)
    return existing_access if existing_access
    
    # Check if the user is the owner
    return nil if book.owner_id == user.id
    
    # Create the access
    access = BookAccess.new(book: book, user: user, role: role)
    
    if access.save
      # Broadcast the access grant
      @collaboration_service.broadcast_access_granted(access)
      return access
    end
    
    nil
  rescue => e
    Rails.logger.error("Failed to grant access: #{e.message}")
    nil
  end

  def revoke_access(book, user, current_user)
    # Check if the user is the owner
    return false if book.owner_id == user.id
    
    # Find the access
    access = BookAccess.find_by(book: book, user: user)
    return false unless access
    
    # Store the role for broadcasting
    role = access.role
    
    # Delete the access
    if access.destroy
      # Broadcast the access revocation
      @collaboration_service.broadcast_access_revoked(book, user, role)
      return true
    end
    
    false
  rescue => e
    Rails.logger.error("Failed to revoke access: #{e.message}")
    false
  end

  def change_access_role(book, user, role, current_user)
    # Check if the user is the owner
    return false if book.owner_id == user.id
    
    # Find the access
    access = BookAccess.find_by(book: book, user: user)
    return false unless access
    
    # Update the role
    if access.update(role: role)
      # Broadcast the access grant (reusing the same event)
      @collaboration_service.broadcast_access_granted(access)
      return true
    end
    
    false
  rescue => e
    Rails.logger.error("Failed to change access role: #{e.message}")
    false
  end
end
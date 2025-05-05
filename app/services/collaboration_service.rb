# frozen_string_literal: true

class CollaborationService
  # Event types
  CHAPTER_UPDATED = 'chapter_updated'
  CHAPTER_CREATED = 'chapter_created'
  CHAPTER_DELETED = 'chapter_deleted'
  CHAPTER_MOVED = 'chapter_moved'
  BOOK_UPDATED = 'book_updated'
  ACCESS_GRANTED = 'access_granted'
  ACCESS_REVOKED = 'access_revoked'

  # Broadcast a change to all subscribers
  def broadcast_change(book, event_type, data = {})
    payload = {
      event: event_type,
      book_id: book.id,
      timestamp: Time.current.to_i,
      data: data
    }

    # Use ActionCable in development
    if Rails.env.development?
      ActionCable.server.broadcast("book_#{book.id}", payload)
    else
      # Use SSE in production
      broadcast_sse(book, payload)
    end
  end

  # Broadcast chapter update
  def broadcast_chapter_update(chapter, user)
    broadcast_change(
      chapter.book,
      CHAPTER_UPDATED,
      {
        chapter_id: chapter.id,
        title: chapter.title,
        position: chapter.position,
        updated_by: user.username,
        updated_at: Time.current
      }
    )
  end

  # Broadcast chapter content update
  def broadcast_chapter_content_update(chapter, user)
    broadcast_change(
      chapter.book,
      CHAPTER_UPDATED,
      {
        chapter_id: chapter.id,
        title: chapter.title,
        position: chapter.position,
        content_updated: true,
        updated_by: user.username,
        updated_at: Time.current
      }
    )
  end

  # Broadcast chapter creation
  def broadcast_chapter_creation(chapter, user)
    broadcast_change(
      chapter.book,
      CHAPTER_CREATED,
      {
        chapter_id: chapter.id,
        title: chapter.title,
        position: chapter.position,
        created_by: user.username,
        created_at: Time.current
      }
    )
  end

  # Broadcast chapter deletion
  def broadcast_chapter_deletion(chapter, user)
    broadcast_change(
      chapter.book,
      CHAPTER_DELETED,
      {
        chapter_id: chapter.id,
        title: chapter.title,
        position: chapter.position,
        deleted_by: user.username,
        deleted_at: Time.current
      }
    )
  end

  # Broadcast chapter move
  def broadcast_chapter_move(chapter, user, old_position)
    broadcast_change(
      chapter.book,
      CHAPTER_MOVED,
      {
        chapter_id: chapter.id,
        title: chapter.title,
        old_position: old_position,
        new_position: chapter.position,
        moved_by: user.username,
        moved_at: Time.current
      }
    )
  end

  # Broadcast book update
  def broadcast_book_update(book, user)
    broadcast_change(
      book,
      BOOK_UPDATED,
      {
        title: book.title,
        description: book.description,
        is_public: book.is_public,
        updated_by: user.username,
        updated_at: Time.current
      }
    )
  end

  # Broadcast access granted
  def broadcast_access_granted(book_access)
    broadcast_change(
      book_access.book,
      ACCESS_GRANTED,
      {
        user_id: book_access.user_id,
        username: book_access.user.username,
        role: book_access.role,
        granted_at: Time.current
      }
    )
  end

  # Broadcast access revoked
  def broadcast_access_revoked(book, user, role)
    broadcast_change(
      book,
      ACCESS_REVOKED,
      {
        user_id: user.id,
        username: user.username,
        role: role,
        revoked_at: Time.current
      }
    )
  end

  private

  # SSE implementation for production using Redis pub/sub
  def broadcast_sse(book, payload)
    # Get Redis connection from the Rails connection pool
    Redis.current.publish("book_#{book.id}_channel", payload.to_json)
    
    # Log the event for debugging purposes
    Rails.logger.info("SSE broadcast for book #{book.id}: #{payload.to_json}")
  end
end
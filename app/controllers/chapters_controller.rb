# frozen_string_literal: true

class ChaptersController < ApplicationController
  include ActionController::Live
  
  before_action :set_book
  before_action :set_chapter, only: [:show, :edit, :update, :destroy, :move_up, :move_down, :version]
  before_action -> { authorize_book_access!(@book) }, only: [:show, :events, :version]
  before_action -> { authorize_book_access!(@book, :editor) }, only: [:new, :create, :edit, :update, :destroy, :move_up, :move_down, :sync]

  def show
    @markdown_service = MarkdownService.new
    @rendered_content = @markdown_service.render_with_syntax_highlighting(@chapter.content)
    @toc = @markdown_service.generate_toc(@chapter.content)
    @chapters = @book.chapters.ordered
    
    respond_to do |format|
      format.html
      format.json do
        render json: {
          content: @chapter.content,
          version: @chapter.version,
          rendered_html: @rendered_content,
          toc: @toc
        }
      end
    end
  end

  def new
    @chapter = @book.chapters.new
  end

  def create
    @book_service = BookService.new
    @chapter = @book_service.create_chapter(@book, chapter_params, current_user)

    if @chapter
      redirect_to book_chapter_path(@book, @chapter), notice: 'Chapter was successfully created.'
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @content = @chapter.content
  end

  def update
    @book_service = BookService.new
    
    if params[:content].present?
      # Update content
      if @book_service.update_chapter_content(@chapter, params[:content], current_user, params[:version])
        respond_to do |format|
          format.html { redirect_to book_chapter_path(@book, @chapter), notice: 'Chapter content was successfully updated.' }
          format.json { render json: { status: 'success', message: 'Chapter content was successfully updated.', version: @chapter.version } }
        end
      else
        respond_to do |format|
          format.html { render :edit, status: :unprocessable_entity }
          format.json { render json: { status: 'error', message: 'Failed to update chapter content.' }, status: :unprocessable_entity }
        end
      end
    else
      # Update metadata
      if @book_service.update_chapter(@chapter, chapter_params, current_user)
        redirect_to book_chapter_path(@book, @chapter), notice: 'Chapter was successfully updated.'
      else
        render :edit, status: :unprocessable_entity
      end
    end
  end

  def destroy
    @book_service = BookService.new
    
    if @book_service.delete_chapter(@chapter, current_user)
      redirect_to book_path(@book), notice: 'Chapter was successfully deleted.'
    else
      redirect_to book_chapter_path(@book, @chapter), alert: 'Failed to delete chapter.'
    end
  end

  def move_up
    if @chapter.move_up
      redirect_to book_path(@book), notice: 'Chapter was successfully moved up.'
    else
      redirect_to book_path(@book), alert: 'Failed to move chapter up.'
    end
  end

  def move_down
    if @chapter.move_down
      redirect_to book_path(@book), notice: 'Chapter was successfully moved down.'
    else
      redirect_to book_path(@book), alert: 'Failed to move chapter down.'
    end
  end

  # Server-Sent Events endpoint for real-time updates
  def events
    response.headers['Content-Type'] = 'text/event-stream'
    response.headers['Cache-Control'] = 'no-cache'
    response.headers['Connection'] = 'keep-alive'
    
    # Send an initial ping to establish the connection
    response.stream.write("event: ping\ndata: {\"time\": \"#{Time.current.to_i}\"}\n\n")
    
    # Use Redis in production, ActionCable in development
    if Rails.env.production?
      # Create a Redis subscriber for this connection
      redis = Redis.new
      redis.subscribe_with_timeout(1, "book_#{@book.id}_channel") do |on|
        # Handle messages from the Redis channel
        on.message do |_channel, message|
          # Parse the message
          data = JSON.parse(message)
          
          # Format the message as an SSE event
          event_name = data['event']
          response.stream.write("event: #{event_name}\ndata: #{message}\n\n")
        end
        
        # Send a ping every 30 seconds to keep the connection alive
        Thread.new do
          loop do
            response.stream.write("event: ping\ndata: {\"time\": \"#{Time.current.to_i}\"}\n\n")
            sleep 30
          end
        rescue IOError
          # Client disconnected
          redis.unsubscribe
        end
      end
    else
      # Use ActionCable in development
      # This is just a placeholder to keep the connection alive
      begin
        loop do
          response.stream.write("event: ping\ndata: {\"time\": \"#{Time.current.to_i}\"}\n\n")
          sleep 30
        end
      rescue IOError
        # Client disconnected
      ensure
        response.stream.close
      end
    end
  rescue IOError
    # Client disconnected
  ensure
    response.stream.close
  end

  # Autosave endpoint for chapter content
  def autosave
    @chapter = @book.chapters.find(params[:chapter_id])
    authorize_book_access!(@book, :editor)
    
    @book_service = BookService.new
    
    if @book_service.update_chapter_content(@chapter, params[:content], current_user, params[:version])
      render json: {
        status: 'success',
        message: 'Chapter content was successfully saved.',
        version: @chapter.version
      }
    else
      render json: { status: 'error', message: 'Failed to save chapter content.' }, status: :unprocessable_entity
    end
  end
  
  # Get chapter version
  def version
    render json: { version: @chapter.version }
  end
  
  # Sync offline changes
  def sync
    @chapter = @book.chapters.find(params[:chapter_id])
    authorize_book_access!(@book, :editor)
    
    @book_service = BookService.new
    
    # Check for version conflicts
    if params[:version] && params[:version].to_i < @chapter.version
      # Version conflict
      render json: {
        status: 'conflict',
        message: 'Server version is newer than client version.',
        server_version: @chapter.version,
        client_version: params[:version].to_i
      }
    else
      # No conflict, update content
      if @book_service.update_chapter_content(@chapter, params[:content], current_user, params[:version])
        render json: {
          status: 'success',
          message: 'Chapter content was successfully synced.',
          version: @chapter.version
        }
      else
        render json: { status: 'error', message: 'Failed to sync chapter content.' }, status: :unprocessable_entity
      end
    end
  end

  private

  def set_book
    @book = Book.find(params[:book_id])
  end

  def set_chapter
    @chapter = @book.chapters.find(params[:id])
  end

  def chapter_params
    params.require(:chapter).permit(:title, :position)
  end
end
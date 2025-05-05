# frozen_string_literal: true

class AssetsController < ApplicationController
  before_action :set_book
  before_action -> { authorize_book_access!(@book, :editor) }, except: [:show]
  before_action -> { authorize_book_access!(@book) }, only: [:show]

  def index
    @assets = Dir.glob(File.join(@book_service.file_storage_service.asset_directory(@book), '*'))
      .map { |path| File.basename(path) }
      .sort
  end

  def show
    filename = params[:filename]
    
    if filename.blank? || !@book_service.file_storage_service.asset_exists?(@book, filename)
      render file: "#{Rails.root}/public/404.html", status: :not_found
      return
    end
    
    path = @book_service.file_storage_service.asset_path(@book, filename)
    
    # Determine content type based on file extension
    content_type = case File.extname(filename).downcase
                   when '.jpg', '.jpeg'
                     'image/jpeg'
                   when '.png'
                     'image/png'
                   when '.gif'
                     'image/gif'
                   when '.svg'
                     'image/svg+xml'
                   when '.pdf'
                     'application/pdf'
                   else
                     'application/octet-stream'
                   end
    
    send_file path, type: content_type, disposition: 'inline'
  end

  def new
  end

  def create
    @book_service = BookService.new
    
    if params[:file].blank?
      redirect_to book_assets_path(@book), alert: 'No file selected.'
      return
    end
    
    file = params[:file]
    
    # Validate file type
    unless valid_file_type?(file)
      redirect_to book_assets_path(@book), alert: 'Invalid file type. Only images, PDFs, and common document formats are allowed.'
      return
    end
    
    # Validate file size
    if file.size > 10.megabytes
      redirect_to book_assets_path(@book), alert: 'File is too large. Maximum size is 10MB.'
      return
    end
    
    # Store the file
    filename = @book_service.file_storage_service.store_asset(@book, file)
    
    if filename
      redirect_to book_assets_path(@book), notice: 'Asset was successfully uploaded.'
    else
      redirect_to book_assets_path(@book), alert: 'Failed to upload asset.'
    end
  end

  def destroy
    @book_service = BookService.new
    filename = params[:filename]
    
    if filename.blank? || !@book_service.file_storage_service.asset_exists?(@book, filename)
      redirect_to book_assets_path(@book), alert: 'Asset not found.'
      return
    end
    
    if @book_service.file_storage_service.delete_asset(@book, filename)
      redirect_to book_assets_path(@book), notice: 'Asset was successfully deleted.'
    else
      redirect_to book_assets_path(@book), alert: 'Failed to delete asset.'
    end
  end

  private

  def set_book
    @book = Book.find(params[:book_id])
    @book_service = BookService.new
  end

  def valid_file_type?(file)
    # List of allowed MIME types
    allowed_types = [
      'image/jpeg',
      'image/png',
      'image/gif',
      'image/svg+xml',
      'application/pdf',
      'application/msword',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'application/vnd.ms-excel',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'application/vnd.ms-powerpoint',
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'text/plain',
      'text/csv'
    ]
    
    # Check if the file's content type is in the allowed list
    allowed_types.include?(file.content_type)
  end
end
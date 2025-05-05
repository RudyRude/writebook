class ExportsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_book, except: [:index, :show, :download, :destroy]
  before_action :set_export, only: [:show, :download, :destroy]
  before_action :check_book_access, only: [:new, :create]

  # GET /exports
  # List all exports for the current user
  def index
    @exports = current_user.exports.recent.includes(:book)
  end

  # GET /books/:book_id/exports/new
  # Form to create a new export
  def new
    @export = Export.new
    @templates = current_user.export_templates.by_format(params[:format]) if params[:format].present?
    @export_formats = Export.formats.keys
  end

  # POST /books/:book_id/exports
  # Create a new export
  def create
    export_service = ExportService.new
    
    @export = export_service.create_export(
      @book,
      current_user,
      export_params[:format],
      export_params[:export_template_id],
      export_params[:settings]
    )

    if @export
      redirect_to export_path(@export), notice: 'Export was successfully initiated.'
    else
      @templates = current_user.export_templates.by_format(export_params[:format]) if export_params[:format].present?
      @export_formats = Export.formats.keys
      render :new, status: :unprocessable_entity
    end
  end

  # GET /exports/:id
  # Show export status and details
  def show
    # Check if the user has access to this export
    unless @export.user_id == current_user.id
      redirect_to exports_path, alert: 'You do not have access to this export.'
      return
    end
  end

  # GET /exports/:id/download
  # Download the exported file
  def download
    # Check if the user has access to this export
    unless @export.user_id == current_user.id
      redirect_to exports_path, alert: 'You do not have access to this export.'
      return
    end

    # Check if the export is completed and the file exists
    unless @export.completed? && @export.file_exists?
      redirect_to export_path(@export), alert: 'Export is not ready for download.'
      return
    end

    # Set the appropriate content type based on the export format
    content_type = case @export.format
                  when 'html'
                    'text/html'
                  when 'pdf'
                    'application/pdf'
                  when 'epub'
                    'application/epub+zip'
                  else
                    'application/octet-stream'
                  end

    # Send the file
    send_file @export.file_path, 
              type: content_type,
              disposition: 'attachment',
              filename: "#{@export.book.slug}.#{@export.format}"
  end

  # DELETE /exports/:id
  # Delete an export
  def destroy
    # Check if the user has access to this export
    unless @export.user_id == current_user.id
      redirect_to exports_path, alert: 'You do not have access to this export.'
      return
    end

    export_service = ExportService.new
    if export_service.delete_export(@export, current_user)
      redirect_to exports_path, notice: 'Export was successfully deleted.'
    else
      redirect_to export_path(@export), alert: 'Failed to delete export.'
    end
  end

  # GET /books/:book_id/exports/templates
  # List export templates for the current user
  def templates
    @templates = current_user.export_templates.by_format(params[:format]) if params[:format].present?
    @export_formats = Export.formats.keys
  end

  # GET /books/:book_id/exports/templates/new
  # Form to create a new export template
  def new_template
    @template = ExportTemplate.new
    @export_formats = Export.formats.keys
  end

  # POST /books/:book_id/exports/templates
  # Create a new export template
  def create_template
    @template = current_user.export_templates.new(template_params)

    if @template.save
      redirect_to templates_book_exports_path(@book), notice: 'Export template was successfully created.'
    else
      @export_formats = Export.formats.keys
      render :new_template, status: :unprocessable_entity
    end
  end

  # DELETE /books/:book_id/exports/templates/:id
  # Delete an export template
  def destroy_template
    @template = current_user.export_templates.find(params[:template_id])
    
    if @template.destroy
      redirect_to templates_book_exports_path(@book), notice: 'Export template was successfully deleted.'
    else
      redirect_to templates_book_exports_path(@book), alert: 'Failed to delete export template.'
    end
  end

  private

  def set_book
    @book = Book.find(params[:book_id])
  end

  def set_export
    @export = Export.find(params[:id])
  end

  def check_book_access
    unless @book.accessible_by?(current_user)
      redirect_to books_path, alert: 'You do not have access to this book.'
    end
  end

  def export_params
    params.require(:export).permit(:format, :export_template_id, settings: {})
  end

  def template_params
    params.require(:export_template).permit(:name, :format, :description, :is_default, settings: {})
  end
end
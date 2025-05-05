# frozen_string_literal: true

class SearchController < ApplicationController
  before_action :authenticate_user!

  def index
    @query = params[:q]
    @page = (params[:page] || 1).to_i
    @per_page = (params[:per_page] || 10).to_i
    @book_id = params[:book_id]
    @search_type = params[:type] || 'all'
    @fields = parse_fields(params[:fields])
    
    # Calculate offset for pagination
    offset = (@page - 1) * @per_page

    # Set search options
    options = {
      fields: @fields,
      limit: @per_page,
      offset: offset,
      include_content: true,
      highlight: true
    }

    # Initialize search service
    search_service = SearchService.new(current_user, @query, options)

    # Perform search based on type
    if @book_id.present?
      @book = Book.find(@book_id)
      authorize_book_access!(@book)
      @results = search_service.search_in_book(@book)
      @total_count = @results[:total_count]
    else
      @results = search_service.search
      @total_count = @results[:total_count]
    end

    # Calculate pagination info
    @total_pages = (@total_count.to_f / @per_page).ceil
    @has_next = @page < @total_pages
    @has_prev = @page > 1

    respond_to do |format|
      format.html
      format.json { render json: @results }
    end
  end

  def typeahead
    @query = params[:q]
    return render json: [] if @query.blank? || @query.length < 2

    # Limit results for typeahead
    options = {
      limit: 5,
      offset: 0,
      include_content: false,
      highlight: true
    }

    # Initialize search service
    search_service = SearchService.new(current_user, @query, options)
    results = search_service.search

    # Format results for typeahead
    suggestions = []
    
    # Add book suggestions
    results[:books].each do |book|
      suggestions << {
        id: book.id,
        type: 'book',
        title: book.title,
        url: book_path(book)
      }
    end

    # Add chapter suggestions
    results[:chapters].each do |chapter|
      book = Book.find_by(id: chapter[:book_id])
      chapter_obj = Chapter.find_by(id: chapter[:chapter_id])
      
      if book && chapter_obj
        suggestions << {
          id: chapter[:chapter_id],
          type: 'chapter',
          title: "#{book.title} > #{chapter[:title]}",
          url: book_chapter_path(book, chapter_obj)
        }
      end
    end

    render json: suggestions
  end

  private

  def parse_fields(fields_param)
    return [:title, :description] unless fields_param.present?
    
    fields = []
    fields << :title if fields_param.include?('title')
    fields << :description if fields_param.include?('description')
    fields << :content if fields_param.include?('content')
    
    fields.presence || [:title, :description]
  end
end
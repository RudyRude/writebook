# frozen_string_literal: true

class SearchService
  attr_reader :user, :query, :options

  def initialize(user, query, options = {})
    @user = user
    @query = query
    @options = default_options.merge(options)
  end

  def search
    return empty_result if query.blank?

    results = {
      books: search_books,
      chapters: search_chapters,
      total_count: 0
    }

    # Calculate total count
    results[:total_count] = results[:books].count + results[:chapters].count

    # Add relevance scoring and ranking
    rank_results(results)
  end

  def search_books
    return [] if query.blank?

    # Search books with user access check
    Book.search(query, {
      fields: options[:fields],
      limit: options[:limit],
      offset: options[:offset],
      user: user
    })
  end

  def search_chapters
    return [] if query.blank?

    # Get accessible book IDs for the user
    accessible_book_ids = Book.accessible_by(user).pluck(:id)
    return [] if accessible_book_ids.empty?

    # Search chapters in accessible books
    chapter_results = ChapterSearchIndex.search(query, {
      limit: options[:limit],
      offset: options[:offset]
    })

    # Filter results to only include chapters from accessible books
    chapter_results.select { |result| accessible_book_ids.include?(result[:book_id]) }
  end

  def search_in_book(book)
    return empty_book_result if query.blank?
    return empty_book_result unless book.accessible_by?(user)

    results = {
      book_info: {
        id: book.id,
        title: book.title,
        description: book.description
      },
      chapters: book.search_content(query, {
        limit: options[:limit],
        offset: options[:offset]
      }),
      total_count: 0
    }

    # Calculate total count
    results[:total_count] = results[:chapters].count

    # Add relevance scoring and ranking
    rank_book_results(results)
  end

  private

  def default_options
    {
      fields: [:title, :description],
      limit: 20,
      offset: 0,
      include_content: true,
      highlight: true
    }
  end

  def empty_result
    {
      books: [],
      chapters: [],
      total_count: 0
    }
  end

  def empty_book_result
    {
      book_info: nil,
      chapters: [],
      total_count: 0
    }
  end

  def rank_results(results)
    # Normalize relevance scores across different result types
    max_book_relevance = results[:books].map { |b| b.try(:relevance) || 0 }.max || 1
    max_chapter_relevance = results[:chapters].map { |c| c[:relevance] || 0 }.max || 1
    max_relevance = [max_book_relevance, max_chapter_relevance].max

    # Normalize scores to 0-100 range
    results[:books].each do |book|
      book.instance_variable_set(:@normalized_relevance, ((book.try(:relevance) || 0) / max_relevance) * 100)
      book.define_singleton_method(:normalized_relevance) { @normalized_relevance }
    end

    results[:chapters].each do |chapter|
      chapter[:normalized_relevance] = ((chapter[:relevance] || 0) / max_relevance) * 100
    end

    results
  end

  def rank_book_results(results)
    # Normalize relevance scores for chapters within a book
    max_relevance = results[:chapters].map { |c| c[:relevance] || 0 }.max || 1

    # Normalize scores to 0-100 range
    results[:chapters].each do |chapter|
      chapter[:normalized_relevance] = ((chapter[:relevance] || 0) / max_relevance) * 100
    end

    results
  end
end
module SearchHelper
  # Highlight search terms in text
  # @param text [String] The text to highlight
  # @param query [String] The search query
  # @param options [Hash] Options for highlighting
  # @option options [String] :highlight_class CSS class for highlighted text
  # @option options [Integer] :excerpt_length Length of the excerpt
  # @option options [Boolean] :sanitize Whether to sanitize the text
  # @return [String] The highlighted text
  def highlight_search_terms(text, query, options = {})
    return text if text.blank? || query.blank?
    
    # Default options
    options = {
      highlight_class: 'bg-yellow-200',
      excerpt_length: 200,
      sanitize: true
    }.merge(options)
    
    # Sanitize text if requested
    text = sanitize(text) if options[:sanitize]
    
    # Split query into terms
    terms = query.split(/\s+/).reject(&:blank?).map { |term| Regexp.escape(term) }
    return text if terms.empty?
    
    # Create a regex that matches any of the terms
    regex = Regexp.new(terms.join('|'), Regexp::IGNORECASE)
    
    # Find the first match position to center the excerpt
    match_position = text =~ regex
    
    if match_position && options[:excerpt_length] > 0
      # Calculate excerpt start and end positions
      half_length = options[:excerpt_length] / 2
      start_pos = [match_position - half_length, 0].max
      end_pos = start_pos + options[:excerpt_length]
      
      # Extract the excerpt
      excerpt = text[start_pos...end_pos]
      
      # Add ellipsis if needed
      excerpt = "..." + excerpt if start_pos > 0
      excerpt = excerpt + "..." if end_pos < text.length
      
      # Highlight terms in the excerpt
      highlighted = excerpt.gsub(regex) do |match|
        "<mark class=\"#{options[:highlight_class]}\">#{match}</mark>"
      end
      
      return highlighted.html_safe
    else
      # If no match or no excerpt requested, highlight the whole text
      highlighted = text.gsub(regex) do |match|
        "<mark class=\"#{options[:highlight_class]}\">#{match}</mark>"
      end
      
      return highlighted.html_safe
    end
  end
  
  # Create a summary of the search results
  # @param results [Hash] The search results
  # @param query [String] The search query
  # @return [String] A summary of the search results
  def search_results_summary(results, query)
    return "" if results.blank? || query.blank?
    
    total_count = results[:total_count] || 0
    book_count = results[:books]&.count || 0
    chapter_count = results[:chapters]&.count || 0
    
    if total_count == 0
      "No results found for \"#{query}\""
    elsif total_count == 1
      if book_count == 1
        "Found 1 book matching \"#{query}\""
      else
        "Found 1 chapter matching \"#{query}\""
      end
    else
      summary = "Found #{total_count} results for \"#{query}\""
      
      if book_count > 0 && chapter_count > 0
        summary += " (#{book_count} books, #{chapter_count} chapters)"
      end
      
      summary
    end
  end
end
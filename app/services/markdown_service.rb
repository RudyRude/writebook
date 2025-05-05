# frozen_string_literal: true

class MarkdownService
  # Initialize with default options
  def initialize(options = {})
    @options = {
      autolink: true,
      tables: true,
      strikethrough: true,
      fenced_code_blocks: true,
      no_intra_emphasis: true,
      highlight: true,
      space_after_headers: true,
      footnotes: true,
      underline: true
    }.merge(options)
    
    @renderer = Redcarpet::Render::HTML.new(
      filter_html: false,
      no_images: false,
      no_links: false,
      no_styles: false,
      safe_links_only: true,
      with_toc_data: true,
      hard_wrap: true,
      xhtml: false
    )
  end

  # Render Markdown to HTML
  def render(text)
    markdown = Redcarpet::Markdown.new(@renderer, @options)
    html = markdown.render(text || '')
    sanitize(html)
  end

  # Render Markdown to HTML with syntax highlighting
  def render_with_syntax_highlighting(text)
    markdown = Redcarpet::Markdown.new(@renderer, @options)
    html = markdown.render(text || '')
    
    # Apply syntax highlighting to code blocks
    html = apply_syntax_highlighting(html)
    
    sanitize(html)
  end

  # Generate a table of contents from Markdown
  def generate_toc(text)
    toc_renderer = Redcarpet::Render::HTML_TOC.new(nesting_level: 3)
    markdown = Redcarpet::Markdown.new(toc_renderer, @options)
    toc = markdown.render(text || '')
    sanitize(toc)
  end

  # Extract headings from Markdown
  def extract_headings(text)
    headings = []
    text.scan(/^(\#{1,6})\s+(.+?)(?:\s+\#*)?$/) do |hashes, title|
      level = hashes.length
      headings << { level: level, title: title.strip, id: title.strip.parameterize }
    end
    headings
  end

  # Sanitize HTML to prevent XSS
  def sanitize(html)
    Rails::Html::SafeListSanitizer.new.sanitize(
      html,
      tags: allowed_tags,
      attributes: allowed_attributes
    )
  end

  private

  # Apply syntax highlighting to code blocks
  def apply_syntax_highlighting(html)
    # This is a placeholder for syntax highlighting
    # In a real implementation, we would use a library like Rouge or CodeRay
    # to apply syntax highlighting to code blocks
    
    # For now, we'll just wrap code blocks in a div with a class
    html.gsub(/<pre><code( class="([^"]+)")?>(.+?)<\/code><\/pre>/m) do |match|
      language = $2 || 'plaintext'
      code = $3
      
      "<pre><code class=\"highlight #{language}\">#{code}</code></pre>"
    end
  end

  # List of allowed HTML tags
  def allowed_tags
    %w[
      a abbr address article aside audio b bdi bdo blockquote body br
      caption cite code col colgroup data dd del details dfn div dl dt
      em figcaption figure footer h1 h2 h3 h4 h5 h6 header hr i img ins
      kbd li main mark nav ol p pre q rp rt ruby s samp section small
      span strong sub summary sup table tbody td tfoot th thead time tr
      u ul var video wbr
    ]
  end

  # List of allowed HTML attributes
  def allowed_attributes
    {
      'a' => %w[href title target rel],
      'abbr' => %w[title],
      'audio' => %w[controls],
      'blockquote' => %w[cite],
      'col' => %w[span width],
      'colgroup' => %w[span width],
      'data' => %w[value],
      'del' => %w[cite datetime],
      'details' => %w[open],
      'img' => %w[alt height src width],
      'ins' => %w[cite datetime],
      'li' => %w[value],
      'ol' => %w[reversed start type],
      'q' => %w[cite],
      'table' => %w[border cellpadding cellspacing width],
      'td' => %w[colspan headers rowspan],
      'th' => %w[colspan headers rowspan scope],
      'time' => %w[datetime],
      'video' => %w[controls height width],
      :all => %w[class id style]
    }
  end
end
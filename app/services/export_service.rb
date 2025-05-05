# frozen_string_literal: true

class ExportService
  attr_reader :file_storage_service, :markdown_service

  def initialize
    @file_storage_service = FileStorageService.new
    @markdown_service = MarkdownService.new
    ensure_export_directory
  end

  # Create a new export
  def create_export(book, user, format, template_id = nil, custom_settings = {})
    # Check if user has access to the book
    return nil unless book.accessible_by?(user)

    # Find template if provided
    template = nil
    if template_id.present?
      template = ExportTemplate.find_by(id: template_id, user: user)
    end

    # Merge settings from template and custom settings
    settings = if template
                template.apply_settings(custom_settings)
              else
                ExportTemplate.default_settings_for(format).merge(custom_settings)
              end

    # Create the export record
    Export.create(
      book: book,
      user: user,
      export_template: template,
      format: format,
      settings: settings
    )
  end

  # Generate HTML export
  def generate_html_export(export)
    book = export.book
    settings = export.settings || {}
    
    # Update export status
    export.mark_as_processing
    
    begin
      # Create a temporary directory for the export
      temp_dir = Rails.root.join('tmp', 'exports', "export_#{export.id}")
      FileUtils.mkdir_p(temp_dir)
      
      # Generate HTML content
      html_content = generate_html_content(book, settings)
      
      # Write HTML to file
      html_file = temp_dir.join("#{book.slug}.html")
      File.write(html_file, html_content)
      
      # Create a zip file if there are assets
      if settings['include_assets']
        zip_file_path = Rails.root.join('storage', 'exports', "#{export.id}-#{export.filename}.zip")
        create_zip_with_assets(html_file, book, zip_file_path)
        export.update(file_path: zip_file_path.to_s)
      else
        # Copy the HTML file to the exports directory
        final_path = Rails.root.join('storage', 'exports', "#{export.id}-#{export.filename}.html")
        FileUtils.cp(html_file, final_path)
        export.update(file_path: final_path.to_s)
      end
      
      # Mark export as completed
      export.mark_as_completed
      
      return true
    rescue => e
      Rails.logger.error("HTML export failed: #{e.message}")
      export.mark_as_failed(e.message)
      return false
    ensure
      # Clean up temporary files
      FileUtils.rm_rf(temp_dir) if temp_dir && Dir.exist?(temp_dir)
    end
  end

  # Generate PDF export
  def generate_pdf_export(export)
    book = export.book
    settings = export.settings || {}
    
    # Update export status
    export.mark_as_processing
    
    begin
      # Create a temporary directory for the export
      temp_dir = Rails.root.join('tmp', 'exports', "export_#{export.id}")
      FileUtils.mkdir_p(temp_dir)
      
      # Generate PDF content using Prawn
      pdf_path = generate_pdf_content(book, settings, temp_dir)
      
      # Copy the PDF file to the exports directory
      final_path = Rails.root.join('storage', 'exports', "#{export.id}-#{export.filename}.pdf")
      FileUtils.cp(pdf_path, final_path)
      export.update(file_path: final_path.to_s)
      
      # Mark export as completed
      export.mark_as_completed
      
      return true
    rescue => e
      Rails.logger.error("PDF export failed: #{e.message}")
      export.mark_as_failed(e.message)
      return false
    ensure
      # Clean up temporary files
      FileUtils.rm_rf(temp_dir) if temp_dir && Dir.exist?(temp_dir)
    end
  end

  # Generate EPUB export
  def generate_epub_export(export)
    book = export.book
    settings = export.settings || {}
    
    # Update export status
    export.mark_as_processing
    
    begin
      # Create a temporary directory for the export
      temp_dir = Rails.root.join('tmp', 'exports', "export_#{export.id}")
      FileUtils.mkdir_p(temp_dir)
      
      # This is a placeholder for EPUB generation
      # In a real implementation, we would use a library like gepub
      # For now, we'll just create a simple HTML file as a placeholder
      
      html_content = generate_html_content(book, settings)
      html_file = temp_dir.join("#{book.slug}.html")
      File.write(html_file, html_content)
      
      # Create a zip file with .epub extension
      final_path = Rails.root.join('storage', 'exports', "#{export.id}-#{export.filename}.epub")
      create_placeholder_epub(html_file, book, final_path)
      export.update(file_path: final_path.to_s)
      
      # Mark export as completed
      export.mark_as_completed
      
      return true
    rescue => e
      Rails.logger.error("EPUB export failed: #{e.message}")
      export.mark_as_failed(e.message)
      return false
    ensure
      # Clean up temporary files
      FileUtils.rm_rf(temp_dir) if temp_dir && Dir.exist?(temp_dir)
    end
  end

  # Get all exports for a user
  def user_exports(user)
    Export.by_user(user).recent
  end

  # Get exports for a specific book
  def book_exports(book, user)
    # Only return exports if the user has access to the book
    return [] unless book.accessible_by?(user)
    Export.by_book(book).by_user(user).recent
  end

  # Check if an export is available for download
  def export_available?(export, user)
    export.user_id == user.id && export.completed? && export.file_exists?
  end

  # Delete an export
  def delete_export(export, user)
    # Only allow deletion if the user owns the export
    return false unless export.user_id == user.id
    
    # Delete the file if it exists
    File.delete(export.file_path) if export.file_exists?
    
    # Delete the export record
    export.destroy
    true
  end

  private

  # Ensure the exports directory exists
  def ensure_export_directory
    FileUtils.mkdir_p(Rails.root.join('storage', 'exports'))
  end

  # Generate HTML content for a book
  def generate_html_content(book, settings)
    # Start with a basic HTML template
    html = <<~HTML
      <!DOCTYPE html>
      <html>
      <head>
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <title>#{book.title}</title>
        <style>
          #{generate_css_for_theme(settings['theme'] || 'default')}
        </style>
      </head>
      <body class="#{settings['theme'] || 'default'}-theme">
    HTML
    
    # Add cover page if requested
    if settings['include_cover']
      html += <<~HTML
        <div class="cover-page">
          <h1>#{book.title}</h1>
          <p class="author">#{book.owner.username}</p>
          #{book.description ? "<p class=\"description\">#{book.description}</p>" : ""}
        </div>
      HTML
    end
    
    # Add table of contents if requested
    if settings['include_toc']
      html += "<div class=\"table-of-contents\">\n"
      html += "<h2>Table of Contents</h2>\n"
      html += "<ul>\n"
      
      book.chapters.ordered.each_with_index do |chapter, index|
        chapter_number = settings['include_chapter_numbers'] ? "#{index + 1}. " : ""
        html += "<li><a href=\"#chapter-#{chapter.id}\">#{chapter_number}#{chapter.title}</a></li>\n"
      end
      
      html += "</ul>\n"
      html += "</div>\n"
    end
    
    # Add chapters
    book.chapters.ordered.each_with_index do |chapter, index|
      chapter_number = settings['include_chapter_numbers'] ? "#{index + 1}. " : ""
      
      html += "<div class=\"chapter\" id=\"chapter-#{chapter.id}\">\n"
      html += "<h2 class=\"chapter-title\">#{chapter_number}#{chapter.title}</h2>\n"
      
      # Convert chapter content from Markdown to HTML
      chapter_html = if settings['syntax_highlighting']
                      @markdown_service.render_with_syntax_highlighting(chapter.content)
                    else
                      @markdown_service.render(chapter.content)
                    end
      
      html += chapter_html
      html += "</div>\n"
      
      # Add page break after chapter if requested
      if settings['page_break_after_chapter'] && index < book.chapters.count - 1
        html += "<div class=\"page-break\"></div>\n"
      end
    end
    
    # Close HTML tags
    html += "</body>\n</html>"
    
    html
  end

  # Generate CSS for a theme
  def generate_css_for_theme(theme)
    case theme
    when 'default'
      <<~CSS
        body {
          font-family: 'Georgia', serif;
          line-height: 1.6;
          color: #333;
          max-width: 800px;
          margin: 0 auto;
          padding: 2em;
        }
        h1, h2, h3, h4, h5, h6 {
          font-family: 'Arial', sans-serif;
          margin-top: 1.5em;
        }
        .cover-page {
          text-align: center;
          margin-bottom: 3em;
          page-break-after: always;
        }
        .table-of-contents {
          margin-bottom: 3em;
          page-break-after: always;
        }
        .chapter {
          margin-bottom: 2em;
        }
        .chapter-title {
          font-size: 1.8em;
          border-bottom: 1px solid #ddd;
          padding-bottom: 0.3em;
        }
        .page-break {
          page-break-after: always;
        }
        pre {
          background-color: #f5f5f5;
          padding: 1em;
          border-radius: 5px;
          overflow-x: auto;
        }
        code {
          font-family: 'Courier New', monospace;
        }
        blockquote {
          border-left: 4px solid #ddd;
          padding-left: 1em;
          color: #666;
        }
      CSS
    when 'dark'
      <<~CSS
        body {
          font-family: 'Georgia', serif;
          line-height: 1.6;
          color: #eee;
          background-color: #222;
          max-width: 800px;
          margin: 0 auto;
          padding: 2em;
        }
        h1, h2, h3, h4, h5, h6 {
          font-family: 'Arial', sans-serif;
          color: #fff;
          margin-top: 1.5em;
        }
        a {
          color: #6bf;
        }
        .cover-page {
          text-align: center;
          margin-bottom: 3em;
          page-break-after: always;
        }
        .table-of-contents {
          margin-bottom: 3em;
          page-break-after: always;
        }
        .chapter {
          margin-bottom: 2em;
        }
        .chapter-title {
          font-size: 1.8em;
          border-bottom: 1px solid #444;
          padding-bottom: 0.3em;
        }
        .page-break {
          page-break-after: always;
        }
        pre {
          background-color: #333;
          padding: 1em;
          border-radius: 5px;
          overflow-x: auto;
        }
        code {
          font-family: 'Courier New', monospace;
          color: #6bf;
        }
        blockquote {
          border-left: 4px solid #444;
          padding-left: 1em;
          color: #aaa;
        }
      CSS
    when 'sepia'
      <<~CSS
        body {
          font-family: 'Georgia', serif;
          line-height: 1.6;
          color: #704214;
          background-color: #f4ecd8;
          max-width: 800px;
          margin: 0 auto;
          padding: 2em;
        }
        h1, h2, h3, h4, h5, h6 {
          font-family: 'Arial', sans-serif;
          color: #5c3811;
          margin-top: 1.5em;
        }
        a {
          color: #8b4513;
        }
        .cover-page {
          text-align: center;
          margin-bottom: 3em;
          page-break-after: always;
        }
        .table-of-contents {
          margin-bottom: 3em;
          page-break-after: always;
        }
        .chapter {
          margin-bottom: 2em;
        }
        .chapter-title {
          font-size: 1.8em;
          border-bottom: 1px solid #d8c7a9;
          padding-bottom: 0.3em;
        }
        .page-break {
          page-break-after: always;
        }
        pre {
          background-color: #e8dcbf;
          padding: 1em;
          border-radius: 5px;
          overflow-x: auto;
        }
        code {
          font-family: 'Courier New', monospace;
          color: #8b4513;
        }
        blockquote {
          border-left: 4px solid #d8c7a9;
          padding-left: 1em;
          color: #8a7157;
        }
      CSS
    else
      # Default CSS if theme is not recognized
      generate_css_for_theme('default')
    end
  end

  # Generate PDF content using Prawn
  def generate_pdf_content(book, settings, temp_dir)
    require 'prawn'
    
    pdf_path = temp_dir.join("#{book.slug}.pdf")
    
    Prawn::Document.generate(pdf_path, 
                            page_size: settings['page_size'] || 'A4',
                            margin: settings['margin'] || '2cm',
                            info: {
                              Title: book.title,
                              Author: book.owner.username,
                              Creator: 'Writebook',
                              Producer: 'Writebook Export Service'
                            }) do |pdf|
      # Set font
      pdf.font_families.update(
        'CustomFont' => {
          normal: Rails.root.join('app', 'assets', 'fonts', 'times.ttf'),
          bold: Rails.root.join('app', 'assets', 'fonts', 'times_bold.ttf'),
          italic: Rails.root.join('app', 'assets', 'fonts', 'times_italic.ttf'),
          bold_italic: Rails.root.join('app', 'assets', 'fonts', 'times_bold_italic.ttf')
        }
      )
      
      pdf.font(settings['font_family'] || 'Times-Roman')
      pdf.font_size(settings['font_size'] || 12)
      
      # Add cover page
      if settings['include_cover']
        pdf.text book.title, align: :center, size: 24, style: :bold
        pdf.move_down 20
        pdf.text "By #{book.owner.username}", align: :center, size: 16
        pdf.move_down 20
        
        if book.description.present?
          pdf.text book.description, align: :center, size: 12
        end
        
        pdf.start_new_page
      end
      
      # Add table of contents
      if settings['include_toc']
        pdf.text "Table of Contents", align: :center, size: 18, style: :bold
        pdf.move_down 20
        
        book.chapters.ordered.each_with_index do |chapter, index|
          chapter_number = settings['include_chapter_numbers'] ? "#{index + 1}. " : ""
          pdf.text "#{chapter_number}#{chapter.title}", size: 12
          pdf.move_down 5
        end
        
        pdf.start_new_page
      end
      
      # Add chapters
      book.chapters.ordered.each_with_index do |chapter, index|
        chapter_number = settings['include_chapter_numbers'] ? "#{index + 1}. " : ""
        pdf.text "#{chapter_number}#{chapter.title}", align: :center, size: 16, style: :bold
        pdf.move_down 20
        
        # Convert Markdown to plain text for PDF
        # In a real implementation, we would parse the Markdown and apply formatting
        # For simplicity, we'll just use the plain text content
        pdf.text chapter.content
        
        # Add a new page after each chapter except the last one
        if index < book.chapters.count - 1
          pdf.start_new_page
        end
      end
      
      # Add page numbers if requested
      if settings['include_page_numbers']
        pdf.number_pages "Page <page> of <total>", 
                        at: [pdf.bounds.right - 150, 0],
                        width: 150,
                        align: :right,
                        start_count_at: 1
      end
    end
    
    pdf_path
  end

  # Create a zip file with HTML and assets
  def create_zip_with_assets(html_file, book, zip_file_path)
    require 'zip'
    
    Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
      # Add the HTML file
      zipfile.add(File.basename(html_file), html_file)
      
      # Add assets directory if it exists
      assets_dir = @file_storage_service.asset_directory(book)
      if Dir.exist?(assets_dir)
        Dir.glob("#{assets_dir}/**/*").each do |asset_path|
          next if File.directory?(asset_path)
          
          # Get the relative path within the assets directory
          relative_path = asset_path.sub("#{assets_dir}/", '')
          zipfile.add("assets/#{relative_path}", asset_path)
        end
      end
    end
  end

  # Create a placeholder EPUB file
  # In a real implementation, we would use a library like gepub
  def create_placeholder_epub(html_file, book, epub_file_path)
    require 'zip'
    
    Zip::File.open(epub_file_path, Zip::File::CREATE) do |zipfile|
      # Add mimetype file (must be first and uncompressed)
      mimetype_path = Rails.root.join('tmp', 'mimetype')
      File.write(mimetype_path, 'application/epub+zip')
      zipfile.add('mimetype', mimetype_path)
      
      # Add META-INF directory
      container_path = Rails.root.join('tmp', 'container.xml')
      File.write(container_path, <<~XML)
        <?xml version="1.0" encoding="UTF-8"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
      XML
      
      zipfile.mkdir('META-INF')
      zipfile.add('META-INF/container.xml', container_path)
      
      # Add content.opf file
      content_opf_path = Rails.root.join('tmp', 'content.opf')
      File.write(content_opf_path, <<~XML)
        <?xml version="1.0" encoding="UTF-8"?>
        <package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="BookID">
          <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
            <dc:title>#{book.title}</dc:title>
            <dc:creator>#{book.owner.username}</dc:creator>
            <dc:identifier id="BookID">urn:uuid:#{book.uuid}</dc:identifier>
            <dc:language>en</dc:language>
            <meta property="dcterms:modified">#{Time.now.strftime('%Y-%m-%dT%H:%M:%SZ')}</meta>
          </metadata>
          <manifest>
            <item id="content" href="content.html" media-type="application/xhtml+xml"/>
          </manifest>
          <spine>
            <itemref idref="content"/>
          </spine>
        </package>
      XML
      
      zipfile.add('content.opf', content_opf_path)
      
      # Add the HTML content
      zipfile.add('content.html', html_file)
      
      # Clean up temporary files
      File.delete(mimetype_path)
      File.delete(container_path)
      File.delete(content_opf_path)
    end
  end
end
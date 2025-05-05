# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarkdownService, type: :service do
  let(:service) { MarkdownService.new }
  
  describe '#initialize' do
    it 'sets default options' do
      expect(service.instance_variable_get(:@options)).to include(
        autolink: true,
        tables: true,
        strikethrough: true,
        fenced_code_blocks: true
      )
    end
    
    it 'allows overriding default options' do
      custom_service = MarkdownService.new(autolink: false, tables: false)
      options = custom_service.instance_variable_get(:@options)
      
      expect(options[:autolink]).to be false
      expect(options[:tables]).to be false
      expect(options[:strikethrough]).to be true # Default not overridden
    end
    
    it 'initializes a renderer with correct options' do
      renderer = service.instance_variable_get(:@renderer)
      
      expect(renderer).to be_a(Redcarpet::Render::HTML)
      expect(renderer.instance_variable_get(:@options)).to include(
        filter_html: false,
        no_images: false,
        with_toc_data: true
      )
    end
  end
  
  describe '#render' do
    it 'converts markdown to HTML' do
      markdown = "# Heading\n\nParagraph with **bold** text."
      expected_html = "<h1>Heading</h1>\n\n<p>Paragraph with <strong>bold</strong> text.</p>\n"
      
      result = service.render(markdown)
      
      expect(result).to include("<h1>Heading</h1>")
      expect(result).to include("<strong>bold</strong>")
    end
    
    it 'handles nil input' do
      expect(service.render(nil)).not_to be_nil
      expect(service.render(nil)).to be_a(String)
    end
    
    it 'sanitizes HTML output' do
      # Create a spy on the sanitize method to verify it's called
      allow(service).to receive(:sanitize).and_call_original
      
      service.render("# Test")
      
      expect(service).to have_received(:sanitize)
    end
    
    it 'supports autolinks' do
      markdown = "Visit https://example.com"
      result = service.render(markdown)
      
      expect(result).to include('<a href="https://example.com">https://example.com</a>')
    end
    
    it 'supports tables' do
      markdown = "| Header 1 | Header 2 |\n| -------- | -------- |\n| Cell 1   | Cell 2   |"
      result = service.render(markdown)
      
      expect(result).to include('<table>')
      expect(result).to include('<th>Header 1</th>')
      expect(result).to include('<td>Cell 1</td>')
    end
    
    it 'supports strikethrough' do
      markdown = "~~Strikethrough~~"
      result = service.render(markdown)
      
      expect(result).to include('<del>Strikethrough</del>')
    end
    
    it 'supports fenced code blocks' do
      markdown = "```ruby\nputs 'Hello'\n```"
      result = service.render(markdown)
      
      expect(result).to include('<pre><code')
      expect(result).to include('puts \'Hello\'')
    end
  end
  
  describe '#render_with_syntax_highlighting' do
    it 'applies syntax highlighting to code blocks' do
      markdown = "```ruby\nputs 'Hello'\n```"
      
      # Create a spy on the apply_syntax_highlighting method
      allow(service).to receive(:apply_syntax_highlighting).and_call_original
      
      result = service.render_with_syntax_highlighting(markdown)
      
      expect(service).to have_received(:apply_syntax_highlighting)
      expect(result).to include('highlight ruby')
    end
    
    it 'sanitizes HTML output' do
      allow(service).to receive(:sanitize).and_call_original
      
      service.render_with_syntax_highlighting("# Test")
      
      expect(service).to have_received(:sanitize)
    end
  end
  
  describe '#generate_toc' do
    it 'generates a table of contents from headings' do
      markdown = "# Heading 1\n\n## Heading 1.1\n\n# Heading 2\n\n## Heading 2.1"
      result = service.generate_toc(markdown)
      
      expect(result).to include('Heading 1')
      expect(result).to include('Heading 1.1')
      expect(result).to include('Heading 2')
      expect(result).to include('Heading 2.1')
    end
    
    it 'handles nil input' do
      expect(service.generate_toc(nil)).not_to be_nil
      expect(service.generate_toc(nil)).to be_a(String)
    end
    
    it 'sanitizes HTML output' do
      allow(service).to receive(:sanitize).and_call_original
      
      service.generate_toc("# Test")
      
      expect(service).to have_received(:sanitize)
    end
  end
  
  describe '#extract_headings' do
    it 'extracts headings with their levels and IDs' do
      markdown = "# Heading 1\n\n## Heading 1.1\n\n# Heading 2\n\n### Heading with spaces"
      headings = service.extract_headings(markdown)
      
      expect(headings.size).to eq(4)
      
      expect(headings[0][:level]).to eq(1)
      expect(headings[0][:title]).to eq('Heading 1')
      expect(headings[0][:id]).to eq('heading-1')
      
      expect(headings[1][:level]).to eq(2)
      expect(headings[1][:title]).to eq('Heading 1.1')
      expect(headings[1][:id]).to eq('heading-1-1')
      
      expect(headings[3][:level]).to eq(3)
      expect(headings[3][:title]).to eq('Heading with spaces')
      expect(headings[3][:id]).to eq('heading-with-spaces')
    end
    
    it 'handles headings with trailing hashes' do
      markdown = "# Heading 1 #\n\n## Heading 2 ##"
      headings = service.extract_headings(markdown)
      
      expect(headings.size).to eq(2)
      expect(headings[0][:title]).to eq('Heading 1')
      expect(headings[1][:title]).to eq('Heading 2')
    end
    
    it 'returns empty array for text without headings' do
      markdown = "This is a paragraph\n\nAnother paragraph"
      headings = service.extract_headings(markdown)
      
      expect(headings).to be_empty
    end
  end
  
  describe '#sanitize' do
    it 'removes disallowed tags' do
      html = '<script>alert("XSS")</script><p>Safe content</p>'
      result = service.sanitize(html)
      
      expect(result).not_to include('<script>')
      expect(result).to include('<p>Safe content</p>')
    end
    
    it 'allows permitted tags' do
      html = '<h1>Heading</h1><p>Paragraph</p><a href="https://example.com">Link</a>'
      result = service.sanitize(html)
      
      expect(result).to include('<h1>Heading</h1>')
      expect(result).to include('<p>Paragraph</p>')
      expect(result).to include('<a href="https://example.com">Link</a>')
    end
    
    it 'allows permitted attributes' do
      html = '<a href="https://example.com" title="Example" target="_blank">Link</a>'
      result = service.sanitize(html)
      
      expect(result).to include('href="https://example.com"')
      expect(result).to include('title="Example"')
      expect(result).to include('target="_blank"')
    end
    
    it 'removes disallowed attributes' do
      html = '<a href="https://example.com" onclick="alert(\'XSS\')">Link</a>'
      result = service.sanitize(html)
      
      expect(result).to include('href="https://example.com"')
      expect(result).not_to include('onclick')
    end
  end
  
  describe 'private methods' do
    describe '#apply_syntax_highlighting' do
      it 'adds highlight class to code blocks' do
        html = '<pre><code class="ruby">puts "Hello"</code></pre>'
        result = service.send(:apply_syntax_highlighting, html)
        
        expect(result).to include('<pre><code class="highlight ruby">')
      end
      
      it 'adds plaintext class to code blocks without language' do
        html = '<pre><code>puts "Hello"</code></pre>'
        result = service.send(:apply_syntax_highlighting, html)
        
        expect(result).to include('<pre><code class="highlight plaintext">')
      end
    end
    
    describe '#allowed_tags' do
      it 'returns an array of allowed HTML tags' do
        tags = service.send(:allowed_tags)
        
        expect(tags).to be_an(Array)
        expect(tags).to include('p', 'h1', 'h2', 'a', 'img', 'code', 'pre')
      end
    end
    
    describe '#allowed_attributes' do
      it 'returns a hash of allowed HTML attributes' do
        attributes = service.send(:allowed_attributes)
        
        expect(attributes).to be_a(Hash)
        expect(attributes['a']).to include('href', 'title', 'target')
        expect(attributes['img']).to include('src', 'alt')
        expect(attributes[:all]).to include('class', 'id')
      end
    end
  end
end
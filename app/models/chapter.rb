class Chapter < ApplicationRecord
  # Associations
  belongs_to :book

  # Validations
  validates :title, presence: true
  validates :position, presence: true, uniqueness: { scope: :book_id }
  validates :filename, presence: true, uniqueness: { scope: :book_id }

  # Callbacks
  before_validation :set_default_position, on: :create
  before_validation :ensure_filename, on: :create
  after_save :update_book_last_edited_at
  after_save :update_search_index
  after_destroy :reorder_positions
  after_destroy :remove_from_search_index

  # Scopes
  scope :ordered, -> { order(position: :asc) }

  # Methods
  def content
    return "" unless File.exist?(file_path)
    File.read(file_path)
  end

  def update_content(text)
    FileUtils.mkdir_p(File.dirname(file_path))
    
    # Write to a temporary file first, then move it to ensure atomic write
    temp_file = "#{file_path}.tmp"
    File.open(temp_file, 'w') { |f| f.write(text) }
    FileUtils.mv(temp_file, file_path)
    
    update_book_last_edited_at
    
    # Schedule search index update
    SearchIndexingJob.perform_later(chapter_id: id)
    
    true
  rescue => e
    Rails.logger.error("Failed to update chapter content: #{e.message}")
    false
  end

  def file_path
    Rails.root.join('storage', 'books', book.uuid, 'chapters', filename)
  end

  def move_up
    return if position <= 1
    
    previous_chapter = book.chapters.find_by(position: position - 1)
    return unless previous_chapter
    
    Chapter.transaction do
      previous_chapter.update!(position: position)
      update!(position: position - 1)
    end
  end

  def move_down
    next_chapter = book.chapters.find_by(position: position + 1)
    return unless next_chapter
    
    Chapter.transaction do
      next_chapter.update!(position: position)
      update!(position: position + 1)
    end
  end

  private

  def set_default_position
    return if position.present?
    self.position = (book.chapters.maximum(:position) || 0) + 1
  end

  def ensure_filename
    return if filename.present?
    base_filename = title.parameterize
    self.filename = "#{position.to_s.rjust(2, '0')}-#{base_filename}.md"
  end

  def update_book_last_edited_at
    book.update_column(:last_edited_at, Time.current)
  end

  def reorder_positions
    book.chapters.where('position > ?', position).ordered.each do |chapter|
      chapter.update_column(:position, chapter.position - 1)
    end
  end
  
  # Search index methods
  def update_search_index
    # Queue the indexing job instead of doing it synchronously
    SearchIndexingJob.perform_later(chapter_id: id)
  end
  
  def remove_from_search_index
    ChapterSearchIndex.where(chapter_id: id).destroy_all
  end
end

class Export < ApplicationRecord
  # Associations
  belongs_to :book
  belongs_to :user
  belongs_to :export_template, optional: true

  # Enums
  enum status: { pending: 0, processing: 1, completed: 2, failed: 3 }
  enum format: { html: 0, pdf: 1, epub: 2 }

  # Validations
  validates :book_id, presence: true
  validates :user_id, presence: true
  validates :format, presence: true
  validates :status, presence: true

  # Scopes
  scope :recent, -> { order(created_at: :desc) }
  scope :by_user, ->(user) { where(user: user) }
  scope :by_book, ->(book) { where(book: book) }
  scope :completed, -> { where(status: :completed) }
  scope :pending_or_processing, -> { where(status: [:pending, :processing]) }

  # Callbacks
  before_validation :set_default_status, on: :create
  after_create :enqueue_export_job

  # Methods
  def filename
    "#{book.slug}-#{format}-#{created_at.strftime('%Y%m%d%H%M%S')}"
  end

  def file_path
    Rails.root.join('storage', 'exports', "#{id}-#{filename}.#{format}")
  end

  def file_exists?
    File.exist?(file_path)
  end

  def progress_percentage
    progress || 0
  end

  def update_progress(percentage)
    update(progress: percentage)
  end

  def mark_as_processing
    update(status: :processing, started_at: Time.current)
  end

  def mark_as_completed
    update(status: :completed, completed_at: Time.current, progress: 100)
  end

  def mark_as_failed(error_message = nil)
    update(status: :failed, error_message: error_message)
  end

  def duration
    return nil unless started_at
    end_time = completed_at || Time.current
    (end_time - started_at).to_i
  end

  private

  def set_default_status
    self.status ||= :pending
    self.progress ||= 0
  end

  def enqueue_export_job
    case format.to_sym
    when :html
      HtmlExportJob.perform_async(id)
    when :pdf
      PdfExportJob.perform_async(id)
    when :epub
      EpubExportJob.perform_async(id)
    end
  end
end
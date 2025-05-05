class ExportTemplate < ApplicationRecord
  # Associations
  belongs_to :user
  has_many :exports, dependent: :nullify

  # Validations
  validates :name, presence: true
  validates :format, presence: true
  validates :user_id, presence: true

  # Enums
  enum format: { html: 0, pdf: 1, epub: 2 }

  # Scopes
  scope :by_user, ->(user) { where(user: user) }
  scope :by_format, ->(format) { where(format: format) }

  # Serialized attributes
  serialize :settings, JSON

  # Methods
  def apply_settings(export_params = {})
    # Start with the template settings
    applied_settings = settings.dup || {}
    
    # Override with any provided export params
    export_params.each do |key, value|
      applied_settings[key] = value unless value.nil?
    end
    
    applied_settings
  end

  def self.default_settings_for(format)
    case format.to_sym
    when :html
      {
        theme: 'default',
        include_toc: true,
        include_cover: true,
        page_break_after_chapter: true,
        syntax_highlighting: true,
        include_chapter_numbers: true
      }
    when :pdf
      {
        page_size: 'A4',
        orientation: 'portrait',
        margin: '2cm',
        font_size: 12,
        font_family: 'Times-Roman',
        include_toc: true,
        include_cover: true,
        include_page_numbers: true,
        include_chapter_numbers: true
      }
    when :epub
      {
        include_toc: true,
        include_cover: true,
        include_chapter_numbers: true,
        epub_version: '3.0',
        language: 'en'
      }
    else
      {}
    end
  end
end
class Book < ApplicationRecord
  # Associations
  belongs_to :owner, class_name: 'User'
  has_many :book_accesses, dependent: :destroy
  has_many :chapters, dependent: :destroy
  has_many :users, through: :book_accesses
  has_many :exports, dependent: :destroy

  # Validations
  validates :uuid, presence: true, uniqueness: true
  validates :slug, presence: true
  validates :title, presence: true

  # Callbacks
  before_validation :generate_uuid_and_slug, on: :create
  before_save :update_last_edited_at, if: :will_save_change_to_title?

  # Scopes
  scope :public_books, -> { where(is_public: true) }
  scope :owned_by, ->(user) { where(owner: user) }
  scope :accessible_by, ->(user) {
    left_joins(:book_accesses)
      .where('books.owner_id = ? OR book_accesses.user_id = ? OR books.is_public = ?', user.id, user.id, true)
      .distinct
  }
  
  # Search scopes
  scope :search_by_title, ->(query) {
    joins("JOIN books_fts ON books.id = books_fts.id")
    .where("books_fts MATCH ?", "title:#{query}*")
    .order(Arel.sql("bm25(books_fts)"))
  }
  
  scope :search_by_description, ->(query) {
    joins("JOIN books_fts ON books.id = books_fts.id")
    .where("books_fts MATCH ?", "description:#{query}*")
    .order(Arel.sql("bm25(books_fts)"))
  }
  
  scope :search_by_all, ->(query) {
    joins("JOIN books_fts ON books.id = books_fts.id")
    .where("books_fts MATCH ?", "#{query}*")
    .order(Arel.sql("bm25(books_fts)"))
  }

  # Methods
  def to_param
    "#{id}-#{slug}"
  end

  def accessible_by?(user)
    return true if is_public?
    return true if owner_id == user.id
    book_accesses.exists?(user_id: user.id)
  end

  def role_for(user)
    return :owner if owner_id == user.id
    access = book_accesses.find_by(user_id: user.id)
    return access.role.to_sym if access
    return :reader if is_public?
    nil
  end

  def editors
    User.joins(:book_accesses).where(book_accesses: { book_id: id, role: :editor })
  end

  def readers
    User.joins(:book_accesses).where(book_accesses: { book_id: id, role: :reader })
  end

  def update_last_edited_at
    self.last_edited_at = Time.current
  end

  # Search methods
  def self.search(query, options = {})
    return [] if query.blank?
    
    # Default options
    options = {
      fields: [:title, :description],
      limit: 20,
      offset: 0,
      user: nil
    }.merge(options)
    
    # Build the search query
    search_query = if options[:fields].include?(:title) && options[:fields].include?(:description)
                     query
                   elsif options[:fields].include?(:title)
                     "title:#{query}"
                   elsif options[:fields].include?(:description)
                     "description:#{query}"
                   else
                     query
                   end
    
    # Execute the search
    books = joins("JOIN books_fts ON books.id = books_fts.id")
            .where("books_fts MATCH ?", "#{search_query}*")
            .order(Arel.sql("bm25(books_fts)"))
            .limit(options[:limit])
            .offset(options[:offset])
    
    # Filter by user access if a user is provided
    books = books.accessible_by(options[:user]) if options[:user].present?
    
    books
  end
  
  # Search in book content (chapters)
  def search_content(query, options = {})
    ChapterSearchIndex.search(query, { book_id: id }.merge(options))
  end
  
  private

  def generate_uuid_and_slug
    self.uuid ||= SecureRandom.uuid
    self.slug ||= title.parameterize
  end
end

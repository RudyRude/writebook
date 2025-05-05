class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable, :trackable

  # Validations
  validates :username, presence: true, uniqueness: { case_sensitive: false }
  validates :email, presence: true, uniqueness: { case_sensitive: false }

  # Associations
  has_many :books, foreign_key: :owner_id, dependent: :destroy
  has_many :book_accesses, dependent: :destroy
  has_many :accessible_books, through: :book_accesses, source: :book
  has_many :exports, dependent: :destroy
  has_many :export_templates, dependent: :destroy

  # Callbacks
  before_create :set_default_admin_status

  # Methods
  def admin?
    is_admin
  end

  def all_books
    Book.left_joins(:book_accesses)
        .where('books.owner_id = ? OR book_accesses.user_id = ?', id, id)
        .distinct
  end

  private

  def set_default_admin_status
    self.is_admin = false if is_admin.nil?
  end
end

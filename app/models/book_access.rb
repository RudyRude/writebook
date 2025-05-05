class BookAccess < ApplicationRecord
  # Associations
  belongs_to :book
  belongs_to :user

  # Enums
  enum role: { reader: 0, editor: 1 }

  # Validations
  validates :role, presence: true
  validates :user_id, uniqueness: { scope: :book_id, message: "already has access to this book" }
  validate :user_cannot_be_owner

  # Callbacks
  after_create :broadcast_access_granted
  after_destroy :broadcast_access_revoked

  # Scopes
  scope :editors, -> { where(role: :editor) }
  scope :readers, -> { where(role: :reader) }

  private

  def user_cannot_be_owner
    if book.present? && user.present? && book.owner_id == user.id
      errors.add(:user, "is already the owner of this book")
    end
  end

  def broadcast_access_granted
    # This will be implemented later with ActionCable/SSE
  end

  def broadcast_access_revoked
    # This will be implemented later with ActionCable/SSE
  end
end

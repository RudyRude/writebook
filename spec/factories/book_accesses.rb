# frozen_string_literal: true

FactoryBot.define do
  factory :book_access do
    association :book
    association :user
    role { :reader }
    
    trait :editor do
      role { :editor }
    end
    
    trait :reader do
      role { :reader }
    end
    
    # Ensure the user is not the book owner
    after(:build) do |book_access|
      if book_access.book.owner_id == book_access.user_id
        book_access.user = create(:user)
      end
    end
  end
end
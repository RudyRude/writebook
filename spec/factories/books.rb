# frozen_string_literal: true

FactoryBot.define do
  factory :book do
    sequence(:title) { |n| "Book Title #{n}" }
    sequence(:description) { |n| "Description for book #{n}" }
    is_public { false }
    association :owner, factory: :user
    
    trait :public do
      is_public { true }
    end
    
    trait :with_chapters do
      transient do
        chapters_count { 3 }
      end
      
      after(:create) do |book, evaluator|
        create_list(:chapter, evaluator.chapters_count, book: book)
      end
    end
    
    trait :with_access do
      transient do
        access_count { 2 }
        role { :reader }
      end
      
      after(:create) do |book, evaluator|
        create_list(:book_access, evaluator.access_count, 
                    book: book, 
                    role: evaluator.role)
      end
    end
    
    # This callback ensures the UUID and slug are set
    after(:build) do |book|
      book.uuid ||= SecureRandom.uuid
      book.slug ||= book.title.parameterize
    end
  end
end
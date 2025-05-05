# frozen_string_literal: true

FactoryBot.define do
  factory :user do
    sequence(:email) { |n| "user#{n}@example.com" }
    sequence(:username) { |n| "user#{n}" }
    password { "password123" }
    password_confirmation { "password123" }
    
    trait :admin do
      is_admin { true }
    end
    
    trait :with_books do
      transient do
        books_count { 3 }
      end
      
      after(:create) do |user, evaluator|
        create_list(:book, evaluator.books_count, owner: user)
      end
    end
    
    trait :with_accessible_books do
      transient do
        accessible_books_count { 2 }
        role { :reader }
      end
      
      after(:create) do |user, evaluator|
        create_list(:book_access, evaluator.accessible_books_count, 
                    user: user, 
                    role: evaluator.role)
      end
    end
  end
end
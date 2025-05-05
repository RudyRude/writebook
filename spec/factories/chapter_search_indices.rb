# frozen_string_literal: true

FactoryBot.define do
  factory :chapter_search_index do
    association :chapter
    content { "This is sample content for the chapter search index." }
    
    trait :with_ruby_content do
      content { "Ruby is a dynamic, open source programming language with a focus on simplicity and productivity." }
    end
    
    trait :with_python_content do
      content { "Python is a programming language that lets you work quickly and integrate systems more effectively." }
    end
    
    trait :with_javascript_content do
      content { "JavaScript is a lightweight, interpreted, or just-in-time compiled programming language with first-class functions." }
    end
  end
end
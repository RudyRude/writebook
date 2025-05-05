# frozen_string_literal: true

FactoryBot.define do
  factory :chapter do
    sequence(:title) { |n| "Chapter #{n}" }
    sequence(:position) { |n| n }
    association :book
    
    # Generate a filename based on position and title
    sequence(:filename) { |n| "#{position.to_s.rjust(2, '0')}-#{title.parameterize}.md" }
    
    trait :with_content do
      transient do
        content { "# #{title}\n\nThis is the content for #{title}." }
      end
      
      after(:create) do |chapter, evaluator|
        # Ensure the directory exists
        FileUtils.mkdir_p(File.dirname(chapter.file_path))
        
        # Write the content to the file
        File.write(chapter.file_path, evaluator.content)
      end
    end
    
    trait :first do
      position { 1 }
      title { "Introduction" }
      filename { "01-introduction.md" }
    end
    
    trait :middle do
      position { 2 }
      title { "Main Content" }
      filename { "02-main-content.md" }
    end
    
    trait :last do
      position { 3 }
      title { "Conclusion" }
      filename { "03-conclusion.md" }
    end
  end
end